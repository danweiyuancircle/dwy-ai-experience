package payment

import (
	"context"
	"errors"
	"fmt"
	"net/http"
	"strings"

	"gorm.io/gorm"
	"gorm.io/gorm/clause"

	eapierrors "github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/errors"
)

// ECreateRefundInput 定义发起订单退款的输入参数。
// RefundNo 可选：为空时自动生成；若由调用方传入则作为幂等键（同 RefundNo 重试直接复用原退款单）。
type ECreateRefundInput struct {
	OrderNo   string
	RefundNo  string
	AmountFen int64
	Reason    string
}

// CreateRefund 发起原路全额或部分退款。
// 仅允许 status 为 success / refund 的订单退款；事务内使用数据库原子 CAS 校验并预占 refunded_fen + amount <= order.amount_fen。
// 仅当渠道返回确定性业务拒绝（如微信非 408/429 的 4xx 或支付宝明确业务 sub_code）时自动回滚预占额度；
// 网络超时/408/429/5xx 等不确定错误保留退款单为 pending 且保留预占额度，交由异步回调或查单对账收敛。
func (s *EPaymentService) CreateRefund(ctx context.Context, input ECreateRefundInput) (*EPaymentRefund, error) {
	orderNo := strings.TrimSpace(input.OrderNo)
	refundNo := strings.TrimSpace(input.RefundNo)
	reason := strings.TrimSpace(input.Reason)

	if orderNo == "" {
		return nil, eapierrors.New(http.StatusUnprocessableEntity, "VALIDATION_ERROR", "order_no 不能为空")
	}
	if input.AmountFen < MinAmountFen || input.AmountFen > MaxAmountFen {
		return nil, eapierrors.New(http.StatusUnprocessableEntity, CodePaymentInvalidAmount,
			fmt.Sprintf("退款金额必须在 %d 至 %d 分之间", MinAmountFen, MaxAmountFen))
	}
	if len(reason) > 256 {
		return nil, eapierrors.New(http.StatusUnprocessableEntity, "VALIDATION_ERROR", "退款原因长度不能超过 256 字符")
	}
	if refundNo == "" {
		refundNo = NewRefundNo("RFD")
	} else if len(refundNo) > 64 {
		return nil, eapierrors.New(http.StatusUnprocessableEntity, "VALIDATION_ERROR", "refund_no 长度不能超过 64 字符")
	}

	var (
		order           EPaymentOrder
		refund          EPaymentRefund
		reused          bool
		channelToInvoke string
	)

	// 第一阶段事务：幂等查重 + 锁单校验可退余额 + 原子 CAS 预占 refunded_fen + 写入 pending 退款单。
	err := s.db.WithContext(ctx).Transaction(func(tx *gorm.DB) error {
		var existing EPaymentRefund
		if err := tx.Where("refund_no = ?", refundNo).First(&existing).Error; err == nil {
			if existing.OrderNo != orderNo || existing.AmountFen != input.AmountFen {
				return eapierrors.New(http.StatusConflict, CodePaymentInvalidState, "退款单号已被不同参数的退款请求占用")
			}
			refund = existing
			reused = true
			return nil
		} else if !errors.Is(err, gorm.ErrRecordNotFound) {
			return err
		}

		if err := tx.Clauses(clause.Locking{Strength: "UPDATE"}).
			Where("order_no = ?", orderNo).First(&order).Error; err != nil {
			if errors.Is(err, gorm.ErrRecordNotFound) {
				return eapierrors.New(http.StatusNotFound, CodePaymentOrderNotFound, "支付订单不存在")
			}
			return err
		}

		if order.Status != OrderStatusSuccess && order.Status != OrderStatusRefund {
			return eapierrors.New(http.StatusConflict, CodePaymentInvalidState, "仅已支付或部分退款订单允许发起退款")
		}
		if order.RefundedFen+input.AmountFen > order.AmountFen {
			return eapierrors.New(http.StatusConflict, CodePaymentRefundExceed,
				fmt.Sprintf("累计退款金额超过订单总额: 已退 %d 分, 本次 %d 分, 订单 %d 分",
					order.RefundedFen, input.AmountFen, order.AmountFen))
		}

		// 使用数据库原子 CAS 预占退款额度，在不支持 FOR UPDATE 的 SQLite 多连接场景同样防止并发超退。
		reserveRes := tx.Model(&EPaymentOrder{}).
			Where("id = ? AND status IN ? AND refunded_fen + ? <= amount_fen",
				order.ID, []string{OrderStatusSuccess, OrderStatusRefund}, input.AmountFen).
			Updates(map[string]any{
				"refunded_fen": gorm.Expr("refunded_fen + ?", input.AmountFen),
				"refund_no":    refundNo,
			})
		if reserveRes.Error != nil {
			return reserveRes.Error
		}
		if reserveRes.RowsAffected != 1 {
			return eapierrors.New(http.StatusConflict, CodePaymentRefundExceed,
				fmt.Sprintf("累计退款金额超过订单总额: 订单 %s 本次 %d 分", order.OrderNo, input.AmountFen))
		}

		refund = EPaymentRefund{
			OrderNo:   order.OrderNo,
			RefundNo:  refundNo,
			AmountFen: input.AmountFen,
			Status:    RefundStatusPending,
			Reason:    reason,
		}
		if err := tx.Create(&refund).Error; err != nil {
			return err
		}

		channelToInvoke = order.Channel
		return nil
	})
	if err != nil {
		return nil, err
	}
	if reused {
		return &refund, nil
	}

	// 第二阶段：事务外调用支付渠道申请退款，避免外部网络阻塞数据库锁。
	gwRes, gwErr := s.gateway(channelToInvoke).CreateRefund(ctx, ECreateRefundRequest{
		OrderNo:         order.OrderNo,
		ChannelTradeNo:  order.ChannelTradeNo,
		RefundNo:        refund.RefundNo,
		TotalAmountFen:  order.AmountFen,
		RefundAmountFen: refund.AmountFen,
		Reason:          refund.Reason,
	})
	if gwErr != nil {
		// 仅确定性渠道业务拒绝时才立即回滚预占额度；网络/超时/408/429/5xx 保持 pending 待回调或查单收敛。
		if IsDefiniteChannelReject(gwErr) {
			_ = s.markRefundFailed(ctx, refund.RefundNo, gwErr.Error())
		}
		return nil, gwErr
	}

	// 第三阶段：根据渠道同步返回更新退款单与订单状态（支付宝同步返回 success；微信通常返回 pending 等待回调）。
	updated, err := s.applyRefundTransition(ctx, refundTransitionParams{
		refundNo:        refund.RefundNo,
		channelRefundNo: gwRes.ChannelRefundNo,
		targetStatus:    gwRes.Status,
		rawPayload:      gwRes.RawBody,
	})
	if err != nil {
		return nil, err
	}
	return updated, nil
}

// HandleRefundNotify 验签渠道退款异步通知并推进退款单状态机（pending -> success / failed）。
// 在事务锁内强制校验通知渠道、订单号与退款金额；退款失败时回滚预占的订单 refunded_fen，并在必要时恢复订单状态。
func (s *EPaymentService) HandleRefundNotify(ctx context.Context, channel string, headers http.Header, body []byte) (*EPaymentRefund, error) {
	gw := s.gateway(channel)
	notify, err := gw.VerifyRefundNotify(ctx, headers, body)
	if err != nil {
		return nil, err
	}
	return s.applyRefundTransition(ctx, refundTransitionParams{
		refundNo:        notify.RefundNo,
		channelRefundNo: notify.ChannelRefundNo,
		targetStatus:    notify.Status,
		rawPayload:      notify.RawBody,
		verifyNotify:    true,
		channel:         channel,
		notifyOrderNo:   strings.TrimSpace(notify.OrderNo),
		refundAmountFen: notify.RefundAmountFen,
	})
}

// ListRefunds 按商户订单号列出全部退款单（按创建时间升序）。
func (s *EPaymentService) ListRefunds(ctx context.Context, orderNo string) ([]EPaymentRefund, error) {
	var refunds []EPaymentRefund
	if err := s.db.WithContext(ctx).
		Where("order_no = ?", orderNo).
		Order("id ASC").
		Find(&refunds).Error; err != nil {
		return nil, err
	}
	return refunds, nil
}

func (s *EPaymentService) markRefundFailed(ctx context.Context, refundNo, detail string) error {
	_, err := s.applyRefundTransition(ctx, refundTransitionParams{
		refundNo:     refundNo,
		targetStatus: RefundStatusFailed,
		rawPayload:   detail,
	})
	return err
}

type refundTransitionParams struct {
	refundNo        string
	channelRefundNo string
	targetStatus    string
	rawPayload      string
	verifyNotify    bool
	channel         string
	notifyOrderNo   string
	refundAmountFen int64
}

func (s *EPaymentService) applyRefundTransition(ctx context.Context, p refundTransitionParams) (*EPaymentRefund, error) {
	var finalRefund EPaymentRefund
	err := s.db.WithContext(ctx).Transaction(func(tx *gorm.DB) error {
		var refund EPaymentRefund
		if err := tx.Clauses(clause.Locking{Strength: "UPDATE"}).
			Where("refund_no = ?", p.refundNo).First(&refund).Error; err != nil {
			if errors.Is(err, gorm.ErrRecordNotFound) {
				return eapierrors.New(http.StatusNotFound, CodePaymentOrderNotFound, "退款单不存在")
			}
			return err
		}

		var order EPaymentOrder
		if err := tx.Clauses(clause.Locking{Strength: "UPDATE"}).
			Where("order_no = ?", refund.OrderNo).First(&order).Error; err != nil {
			return err
		}

		if p.verifyNotify {
			if order.Channel != p.channel {
				return newVerifyFailedError("退款通知渠道与订单所属渠道不匹配", nil)
			}
			if p.notifyOrderNo != "" && p.notifyOrderNo != refund.OrderNo {
				return newVerifyFailedError("退款通知订单号与退款单不匹配", nil)
			}
			if p.refundAmountFen != refund.AmountFen {
				return newVerifyFailedError(
					fmt.Sprintf("退款通知金额不匹配: 退款单 %d 分, 渠道返回 %d 分", refund.AmountFen, p.refundAmountFen),
					nil,
				)
			}
		}

		// 终态幂等返回：已成功或已失败不再重复变更订单额度。
		if refund.Status == RefundStatusSuccess || refund.Status == RefundStatusFailed {
			finalRefund = refund
			return nil
		}

		switch p.targetStatus {
		case RefundStatusSuccess:
			ts := s.now().UTC()
			updates := map[string]any{
				"status":         RefundStatusSuccess,
				"succeeded_at":   &ts,
				"notify_payload": p.rawPayload,
			}
			if p.channelRefundNo != "" {
				updates["channel_refund_no"] = p.channelRefundNo
			}
			res := tx.Model(&EPaymentRefund{}).
				Where("id = ? AND status = ?", refund.ID, RefundStatusPending).
				Updates(updates)
			if res.Error != nil {
				return res.Error
			}
			if res.RowsAffected != 1 {
				if err := tx.Where("id = ?", refund.ID).First(&finalRefund).Error; err != nil {
					return err
				}
				return nil
			}
			if err := tx.Model(&EPaymentOrder{}).Where("id = ?", order.ID).Update("status", OrderStatusRefund).Error; err != nil {
				return err
			}
			refund.Status = RefundStatusSuccess
			if p.channelRefundNo != "" {
				refund.ChannelRefundNo = p.channelRefundNo
			}
			refund.SucceededAt = &ts
			refund.NotifyPayload = p.rawPayload

		case RefundStatusFailed:
			updates := map[string]any{
				"status":         RefundStatusFailed,
				"notify_payload": p.rawPayload,
			}
			if p.channelRefundNo != "" {
				updates["channel_refund_no"] = p.channelRefundNo
			}
			res := tx.Model(&EPaymentRefund{}).
				Where("id = ? AND status = ?", refund.ID, RefundStatusPending).
				Updates(updates)
			if res.Error != nil {
				return res.Error
			}
			if res.RowsAffected != 1 {
				if err := tx.Where("id = ?", refund.ID).First(&finalRefund).Error; err != nil {
					return err
				}
				return nil
			}
			// 原子回滚预占的退款额度，并按回滚后的最新值决定是否恢复订单为 success。
			if err := tx.Model(&EPaymentOrder{}).
				Where("id = ?", order.ID).
				Update("refunded_fen", gorm.Expr("CASE WHEN refunded_fen >= ? THEN refunded_fen - ? ELSE 0 END", refund.AmountFen, refund.AmountFen)).Error; err != nil {
				return err
			}
			var updatedOrder EPaymentOrder
			if err := tx.Where("id = ?", order.ID).First(&updatedOrder).Error; err != nil {
				return err
			}
			if updatedOrder.RefundedFen == 0 && updatedOrder.Status == OrderStatusRefund {
				if err := tx.Model(&EPaymentOrder{}).
					Where("id = ? AND status = ? AND refunded_fen = 0", order.ID, OrderStatusRefund).
					Update("status", OrderStatusSuccess).Error; err != nil {
					return err
				}
			}
			refund.Status = RefundStatusFailed
			if p.channelRefundNo != "" {
				refund.ChannelRefundNo = p.channelRefundNo
			}
			refund.NotifyPayload = p.rawPayload

		default:
			if p.channelRefundNo != "" && refund.ChannelRefundNo == "" {
				if err := tx.Model(&EPaymentRefund{}).Where("id = ?", refund.ID).Updates(map[string]any{
					"channel_refund_no": p.channelRefundNo,
					"notify_payload":    p.rawPayload,
				}).Error; err != nil {
					return err
				}
				refund.ChannelRefundNo = p.channelRefundNo
				refund.NotifyPayload = p.rawPayload
			}
		}

		finalRefund = refund
		return nil
	})
	if err != nil {
		return nil, err
	}
	return &finalRefund, nil
}
