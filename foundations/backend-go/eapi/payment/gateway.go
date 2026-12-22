package payment

import (
	"context"
	"net/http"
	"time"
)

// ECreateNativeOrderRequest 是向支付渠道发起 Native / 当面付下单的标准请求。
type ECreateNativeOrderRequest struct {
	OrderNo     string
	AmountFen   int64
	Description string
	ExpiresAt   time.Time
}

// ECreateNativeOrderResult 是渠道返回的二维码链接与可选渠道交易号。
type ECreateNativeOrderResult struct {
	CodeURL        string
	ChannelTradeNo string
}

// EOrderQueryResult 是向渠道主动查询订单状态的标准结果。
type EOrderQueryResult struct {
	OrderNo        string
	ChannelTradeNo string
	// Status 归一化为 OrderStatusPending / OrderStatusSuccess / OrderStatusClosed / OrderStatusRefund / OrderStatusFailed。
	Status    string
	AmountFen int64
	PaidAt    *time.Time
	RawBody   string
}

// EPaymentNotifyResult 是支付异步通知验签（及解密）后的标准载荷。
type EPaymentNotifyResult struct {
	OrderNo        string
	ChannelTradeNo string
	// Status 归一化为 OrderStatusSuccess / OrderStatusClosed / OrderStatusFailed / OrderStatusPending。
	Status    string
	AmountFen int64
	PaidAt    *time.Time
	RawBody   string
}

// ECreateRefundRequest 是向渠道发起原路退款的标准请求。
type ECreateRefundRequest struct {
	OrderNo         string
	ChannelTradeNo  string
	RefundNo        string
	TotalAmountFen  int64
	RefundAmountFen int64
	Reason          string
}

// ECreateRefundResult 是渠道受理退款后的标准返回。
type ECreateRefundResult struct {
	RefundNo        string
	ChannelRefundNo string
	// Status 归一化为 RefundStatusPending / RefundStatusSuccess / RefundStatusFailed。
	Status  string
	RawBody string
}

// ERefundNotifyResult 是退款异步通知验签（及解密）后的标准载荷。
type ERefundNotifyResult struct {
	OrderNo         string
	RefundNo        string
	ChannelRefundNo string
	RefundAmountFen int64
	// Status 归一化为 RefundStatusSuccess / RefundStatusFailed / RefundStatusPending。
	Status  string
	RawBody string
}

// PaymentGateway 统一抽象微信支付 V3、支付宝当面付等支付渠道协议边界。
type PaymentGateway interface {
	Channel() string
	CreateNativeOrder(ctx context.Context, req ECreateNativeOrderRequest) (*ECreateNativeOrderResult, error)
	QueryOrder(ctx context.Context, orderNo string) (*EOrderQueryResult, error)
	VerifyNotify(ctx context.Context, headers http.Header, body []byte) (*EPaymentNotifyResult, error)
	CreateRefund(ctx context.Context, req ECreateRefundRequest) (*ECreateRefundResult, error)
	VerifyRefundNotify(ctx context.Context, headers http.Header, body []byte) (*ERefundNotifyResult, error)
	CloseOrder(ctx context.Context, orderNo string) error
}

// EUnconfiguredGateway 是默认 fail-closed 占位实现，所有渠道操作均返回 503 PAYMENT_NOT_CONFIGURED。
type EUnconfiguredGateway struct {
	channel string
}

// NewUnconfiguredGateway 创建指定渠道名的未配置占位网关。
func NewUnconfiguredGateway(channel string) *EUnconfiguredGateway {
	return &EUnconfiguredGateway{channel: channel}
}

func (g *EUnconfiguredGateway) Channel() string { return g.channel }

func (g *EUnconfiguredGateway) CreateNativeOrder(_ context.Context, _ ECreateNativeOrderRequest) (*ECreateNativeOrderResult, error) {
	return nil, newNotConfiguredError("支付渠道 " + g.channel + " 未配置")
}

func (g *EUnconfiguredGateway) QueryOrder(_ context.Context, _ string) (*EOrderQueryResult, error) {
	return nil, newNotConfiguredError("支付渠道 " + g.channel + " 未配置")
}

func (g *EUnconfiguredGateway) VerifyNotify(_ context.Context, _ http.Header, _ []byte) (*EPaymentNotifyResult, error) {
	return nil, newNotConfiguredError("支付渠道 " + g.channel + " 未配置")
}

func (g *EUnconfiguredGateway) CreateRefund(_ context.Context, _ ECreateRefundRequest) (*ECreateRefundResult, error) {
	return nil, newNotConfiguredError("支付渠道 " + g.channel + " 未配置")
}

func (g *EUnconfiguredGateway) VerifyRefundNotify(_ context.Context, _ http.Header, _ []byte) (*ERefundNotifyResult, error) {
	return nil, newNotConfiguredError("支付渠道 " + g.channel + " 未配置")
}

func (g *EUnconfiguredGateway) CloseOrder(_ context.Context, _ string) error {
	return newNotConfiguredError("支付渠道 " + g.channel + " 未配置")
}
