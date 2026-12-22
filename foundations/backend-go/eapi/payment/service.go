package payment

import (
	"context"
	"crypto/rand"
	"encoding/hex"
	"errors"
	"fmt"
	"net/http"
	"strings"
	"sync"
	"time"

	"github.com/google/uuid"
	"gorm.io/gorm"
	"gorm.io/gorm/clause"

	eapierrors "github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/errors"
)

// PaymentPaidHook 在订单首次从 pending 迁移为 success 时在同一数据库事务内被调用。
// 若回调返回 error，整个支付确认事务回滚，渠道重试通知时可再次执行以保证发货最终一致。
type PaymentPaidHook func(ctx context.Context, tx *gorm.DB, order *EPaymentOrder) error

// ECreatePaymentInput 定义创建支付订单的参数。
type ECreatePaymentInput struct {
	UserID         string
	IdempotencyKey string
	AmountFen      int64
	Channel        string
	Description    string
	TTL            time.Duration
}

// NewOrderNo 生成全局唯一的商户订单号（前缀 + YYYYMMDDHHMMSS + 12 位随机十六进制，总长 ≤ 32 满足微信/支付宝要求）。
func NewOrderNo(prefix string) string {
	return generatePaymentNo(prefix, "ORD")
}

// NewRefundNo 生成全局唯一的商户退款单号（前缀 + YYYYMMDDHHMMSS + 12 位随机十六进制）。
func NewRefundNo(prefix string) string {
	return generatePaymentNo(prefix, "RFD")
}

func generatePaymentNo(prefix, fallback string) string {
	p := strings.ToUpper(strings.TrimSpace(prefix))
	if p == "" {
		p = fallback
	}
	if len(p) > 6 {
		p = p[:6]
	}
	buf := make([]byte, 6)
	_, _ = rand.Read(buf)
	return fmt.Sprintf("%s%s%s", p, time.Now().UTC().Format("20060102150405"), strings.ToUpper(hex.EncodeToString(buf)))
}

// EPaymentService 编排订单幂等创建、支付回调验签与状态机迁移、主动查单对账、关单与退款全流程。
type EPaymentService struct {
	db       *gorm.DB
	orderTTL time.Duration
	now      func() time.Time
	paidHook PaymentPaidHook

	mu       sync.RWMutex
	gateways map[string]PaymentGateway
}

// NewPaymentService 基于配置初始化 EPaymentService，未配置的渠道自动绑定 fail-closed 的 EUnconfiguredGateway。
func NewPaymentService(db *gorm.DB, cfg EPaymentConfig, paidHook PaymentPaidHook) (*EPaymentService, error) {
	if db == nil {
		return nil, errors.New("payment: db is nil")
	}
	ttl := cfg.OrderTTL
	if ttl <= 0 {
		ttl = DefaultOrderTTL
	}
	nowFn := cfg.Now
	if nowFn == nil {
		nowFn = time.Now
	}

	gws := map[string]PaymentGateway{
		ChannelWechatPay: NewUnconfiguredGateway(ChannelWechatPay),
		ChannelAlipay:    NewUnconfiguredGateway(ChannelAlipay),
	}
	if cfg.WechatPay != nil {
		gw, err := NewWechatPayGateway(*cfg.WechatPay)
		if err != nil {
			return nil, err
		}
		gws[ChannelWechatPay] = gw
	}
	if cfg.Alipay != nil {
		gw, err := NewAlipayGateway(*cfg.Alipay)
		if err != nil {
			return nil, err
		}
		gws[ChannelAlipay] = gw
	}

	return &EPaymentService{
		db:       db,
		orderTTL: ttl,
		now:      nowFn,
		paidHook: paidHook,
		gateways: gws,
	}, nil
}

// RegisterGateway 注入或替换指定渠道的 PaymentGateway（常用于单元测试或自定义渠道扩展）。
func (s *EPaymentService) RegisterGateway(gw PaymentGateway) {
	if gw == nil || strings.TrimSpace(gw.Channel()) == "" {
		return
	}
	s.mu.Lock()
	s.gateways[gw.Channel()] = gw
	s.mu.Unlock()
}

func (s *EPaymentService) gateway(channel string) PaymentGateway {
	s.mu.RLock()
	gw, ok := s.gateways[channel]
	s.mu.RUnlock()
	if !ok {
		return NewUnconfiguredGateway(channel)
	}
	return gw
}

// CreatePayment 幂等创建支付订单并调用对应渠道获取扫码链接。
// 同一 IdempotencyKey 若已存在未过期 pending 订单则直接复用；并发写入触发唯一键冲突时回查复用，避免重复下单。
func (s *EPaymentService) CreatePayment(ctx context.Context, input ECreatePaymentInput) (*EPaymentOrder, error) {
	userID := strings.TrimSpace(input.UserID)
	idemKey := strings.TrimSpace(input.IdempotencyKey)
	channel := strings.TrimSpace(input.Channel)
	desc := strings.TrimSpace(input.Description)

	if userID == "" || idemKey == "" || len(idemKey) > 128 {
		return nil, eapierrors.New(http.StatusUnprocessableEntity, "VALIDATION_ERROR", "user_id 与 idempotency_key 必填且长度合法")
	}
	if input.AmountFen < MinAmountFen || input.AmountFen > MaxAmountFen {
		return nil, eapierrors.New(http.StatusUnprocessableEntity, CodePaymentInvalidAmount,
			fmt.Sprintf("支付金额必须在 %d 至 %d 分之间", MinAmountFen, MaxAmountFen))
	}
	if desc == "" || len(desc) > 256 {
		return nil, eapierrors.New(http.StatusUnprocessableEntity, "VALIDATION_ERROR", "订单描述必填且不超过 256 字符")
	}
	if channel == "" {
		return nil, eapierrors.New(http.StatusUnprocessableEntity, "VALIDATION_ERROR", "支付渠道不能为空")
	}

	gw := s.gateway(channel)
	now := s.now().UTC()

	// 先查已有幂等记录：未过期 pending 或已支付订单直接复用。
	var existing EPaymentOrder
	err := s.db.WithContext(ctx).Where("idempotency_key = ?", idemKey).First(&existing).Error
	if err == nil {
		return validateIdempotentOrder(&existing, userID, input.AmountFen, channel, now)
	}
	if !errors.Is(err, gorm.ErrRecordNotFound) {
		return nil, err
	}

	ttl := input.TTL
	if ttl <= 0 {
		ttl = s.orderTTL
	}
	expiresAt := now.Add(ttl)

	order := EPaymentOrder{
		UUID:           uuid.NewString(),
		UserID:         userID,
		IdempotencyKey: idemKey,
		OrderNo:        NewOrderNo("ORD"),
		AmountFen:      input.AmountFen,
		Channel:        channel,
		Status:         OrderStatusPending,
		Description:    desc,
		ExpiresAt:      expiresAt,
	}

	// 先占坑持久化再调外部渠道，避免并发请求同时向微信/支付宝下两笔单。
	if err := s.db.WithContext(ctx).Create(&order).Error; err != nil {
		if isPaymentUniqueError(err) {
			var raced EPaymentOrder
			if qErr := s.db.WithContext(ctx).Where("idempotency_key = ?", idemKey).First(&raced).Error; qErr == nil {
				return validateIdempotentOrder(&raced, userID, input.AmountFen, channel, now)
			}
		}
		return nil, err
	}

	res, err := gw.CreateNativeOrder(ctx, ECreateNativeOrderRequest{
		OrderNo:     order.OrderNo,
		AmountFen:   order.AmountFen,
		Description: order.Description,
		ExpiresAt:   order.ExpiresAt,
	})
	if err != nil {
		// 渠道下单失败时标记为 failed，便于调用方排障且不阻断原订单追踪。
		_ = s.db.WithContext(ctx).Model(&EPaymentOrder{}).
			Where("id = ? AND status = ?", order.ID, OrderStatusPending).
			Update("status", OrderStatusFailed).Error
		return nil, err
	}

	updates := map[string]any{"code_url": res.CodeURL}
	if res.ChannelTradeNo != "" {
		updates["channel_trade_no"] = res.ChannelTradeNo
	}
	if err := s.db.WithContext(ctx).Model(&EPaymentOrder{}).Where("id = ?", order.ID).Updates(updates).Error; err != nil {
		return nil, err
	}
	order.CodeURL = res.CodeURL
	order.ChannelTradeNo = res.ChannelTradeNo
	return &order, nil
}

// HandlePaymentNotify 验签渠道支付异步通知，并在事务内执行金额核对、pending->success 状态迁移与幂等 PaidHook 触发。
func (s *EPaymentService) HandlePaymentNotify(ctx context.Context, channel string, headers http.Header, body []byte) (*EPaymentOrder, error) {
	gw := s.gateway(channel)
	notify, err := gw.VerifyNotify(ctx, headers, body)
	if err != nil {
		return nil, err
	}
	return s.applyPaymentTransition(ctx, channel, notify.OrderNo, notify.ChannelTradeNo, notify.Status, notify.AmountFen, notify.PaidAt, notify.RawBody)
}

// SyncOrderStatus 主动向支付渠道查询订单状态并按与回调相同的状态机与金额校验推进本地订单。
func (s *EPaymentService) SyncOrderStatus(ctx context.Context, orderNo string) (*EPaymentOrder, error) {
	var order EPaymentOrder
	if err := s.db.WithContext(ctx).Where("order_no = ?", orderNo).First(&order).Error; err != nil {
		if errors.Is(err, gorm.ErrRecordNotFound) {
			return nil, eapierrors.New(http.StatusNotFound, CodePaymentOrderNotFound, "支付订单不存在")
		}
		return nil, err
	}
	if order.Status == OrderStatusSuccess || order.Status == OrderStatusRefund || order.Status == OrderStatusClosed {
		return &order, nil
	}

	res, err := s.gateway(order.Channel).QueryOrder(ctx, order.OrderNo)
	if err != nil {
		return nil, err
	}
	return s.applyPaymentTransition(ctx, order.Channel, order.OrderNo, res.ChannelTradeNo, res.Status, res.AmountFen, res.PaidAt, res.RawBody)
}

// CloseOrder 关闭仍处于 pending 状态的订单（先通知渠道关单，再将本地订单状态置为 closed）。
func (s *EPaymentService) CloseOrder(ctx context.Context, orderNo string) (*EPaymentOrder, error) {
	var order EPaymentOrder
	if err := s.db.WithContext(ctx).Where("order_no = ?", orderNo).First(&order).Error; err != nil {
		if errors.Is(err, gorm.ErrRecordNotFound) {
			return nil, eapierrors.New(http.StatusNotFound, CodePaymentOrderNotFound, "支付订单不存在")
		}
		return nil, err
	}
	if order.Status == OrderStatusClosed {
		return &order, nil
	}
	if order.Status != OrderStatusPending {
		return nil, eapierrors.New(http.StatusConflict, CodePaymentInvalidState, "仅待支付订单允许关闭")
	}

	if err := s.gateway(order.Channel).CloseOrder(ctx, order.OrderNo); err != nil {
		return nil, err
	}

	err := s.db.WithContext(ctx).Transaction(func(tx *gorm.DB) error {
		var locked EPaymentOrder
		if err := tx.Clauses(clause.Locking{Strength: "UPDATE"}).
			Where("order_no = ?", orderNo).First(&locked).Error; err != nil {
			return err
		}
		if locked.Status != OrderStatusPending {
			order = locked
			return nil
		}
		if err := tx.Model(&EPaymentOrder{}).Where("id = ?", locked.ID).Update("status", OrderStatusClosed).Error; err != nil {
			return err
		}
		locked.Status = OrderStatusClosed
		order = locked
		return nil
	})
	if err != nil {
		return nil, err
	}
	return &order, nil
}

// GetOrder 按商户订单号查询本地订单。
func (s *EPaymentService) GetOrder(ctx context.Context, orderNo string) (*EPaymentOrder, error) {
	var order EPaymentOrder
	if err := s.db.WithContext(ctx).Where("order_no = ?", orderNo).First(&order).Error; err != nil {
		if errors.Is(err, gorm.ErrRecordNotFound) {
			return nil, eapierrors.New(http.StatusNotFound, CodePaymentOrderNotFound, "支付订单不存在")
		}
		return nil, err
	}
	return &order, nil
}

func (s *EPaymentService) applyPaymentTransition(
	ctx context.Context,
	channel, orderNo, channelTradeNo, targetStatus string,
	reportedAmountFen int64,
	paidAt *time.Time,
	rawPayload string,
) (*EPaymentOrder, error) {
	var finalOrder EPaymentOrder
	err := s.db.WithContext(ctx).Transaction(func(tx *gorm.DB) error {
		var order EPaymentOrder
		if err := tx.Clauses(clause.Locking{Strength: "UPDATE"}).
			Where("order_no = ?", orderNo).First(&order).Error; err != nil {
			if errors.Is(err, gorm.ErrRecordNotFound) {
				return eapierrors.New(http.StatusNotFound, CodePaymentOrderNotFound, "支付订单不存在")
			}
			return err
		}
		if order.Channel != channel {
			return newVerifyFailedError("通知渠道与订单所属渠道不匹配", nil)
		}

		// 幂等处理：已成功或已退款的订单直接返回，不重复触发 paidHook。
		if order.Status == OrderStatusSuccess || order.Status == OrderStatusRefund {
			finalOrder = order
			return nil
		}

		switch targetStatus {
		case OrderStatusSuccess:
			// 防金额篡改：通知/查询金额必须与订单应付金额精确一致。
			if reportedAmountFen != order.AmountFen {
				return newVerifyFailedError(
					fmt.Sprintf("支付金额不匹配: 订单 %d 分, 渠道返回 %d 分", order.AmountFen, reportedAmountFen),
					nil,
				)
			}
			if order.Status != OrderStatusPending {
				return eapierrors.New(http.StatusConflict, CodePaymentInvalidState, "订单当前状态不允许迁移为已支付")
			}
			ts := s.now().UTC()
			if paidAt != nil {
				ts = paidAt.UTC()
			}
			res := tx.Model(&EPaymentOrder{}).
				Where("id = ? AND status = ?", order.ID, OrderStatusPending).
				Updates(map[string]any{
					"status":           OrderStatusSuccess,
					"channel_trade_no": channelTradeNo,
					"paid_at":          &ts,
					"notify_payload":   rawPayload,
				})
			if res.Error != nil {
				return res.Error
			}
			if res.RowsAffected == 0 {
				// 并发下已被其他事务推进为 success，回读后幂等返回。
				if err := tx.Where("id = ?", order.ID).First(&finalOrder).Error; err != nil {
					return err
				}
				return nil
			}
			order.Status = OrderStatusSuccess
			order.ChannelTradeNo = channelTradeNo
			order.PaidAt = &ts
			order.NotifyPayload = rawPayload

			if s.paidHook != nil {
				if err := s.paidHook(ctx, tx, &order); err != nil {
					return err
				}
			}
			finalOrder = order
			return nil

		case OrderStatusClosed, OrderStatusFailed:
			if order.Status == OrderStatusPending {
				if err := tx.Model(&EPaymentOrder{}).
					Where("id = ? AND status = ?", order.ID, OrderStatusPending).
					Updates(map[string]any{
						"status":         targetStatus,
						"notify_payload": rawPayload,
					}).Error; err != nil {
					return err
				}
				order.Status = targetStatus
				order.NotifyPayload = rawPayload
			}
			finalOrder = order
			return nil

		default:
			finalOrder = order
			return nil
		}
	})
	if err != nil {
		return nil, err
	}
	return &finalOrder, nil
}

// validateIdempotentOrder 校验已存在的幂等订单是否可安全复用（同时用于常规预查与并发唯一键冲突回查）。
// 仍在创建中的 pending 订单（CodeURL == ""）禁止直接返回空二维码，返回 409 PAYMENT_INVALID_STATE 提示客户端稍后重试。
func validateIdempotentOrder(existing *EPaymentOrder, userID string, amountFen int64, channel string, now time.Time) (*EPaymentOrder, error) {
	if existing.UserID != userID || existing.AmountFen != amountFen || existing.Channel != channel {
		return nil, eapierrors.New(http.StatusConflict, CodePaymentInvalidState, "幂等键已被不同参数的订单占用")
	}
	if existing.Status == OrderStatusSuccess || existing.Status == OrderStatusRefund {
		return existing, nil
	}
	if existing.Status == OrderStatusPending {
		if existing.CodeURL == "" {
			return nil, eapierrors.New(http.StatusConflict, CodePaymentInvalidState, "原幂等订单正在创建中，请稍后重试")
		}
		if existing.ExpiresAt.After(now) {
			return existing, nil
		}
	}
	return nil, eapierrors.New(http.StatusConflict, CodePaymentInvalidState, "原幂等订单已过期或关闭，请更换幂等键重新下单")
}

func isPaymentUniqueError(err error) bool {
	if err == nil {
		return false
	}
	if errors.Is(err, gorm.ErrDuplicatedKey) {
		return true
	}
	msg := strings.ToLower(err.Error())
	return strings.Contains(msg, "unique constraint") ||
		strings.Contains(msg, "duplicate key value") ||
		strings.Contains(msg, "unique failed")
}
