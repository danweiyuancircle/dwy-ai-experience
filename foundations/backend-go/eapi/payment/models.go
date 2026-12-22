package payment

import (
	"time"

	"github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/database"
)

// 订单状态常量。
const (
	OrderStatusPending = "pending"
	OrderStatusSuccess = "success"
	OrderStatusClosed  = "closed"
	OrderStatusRefund  = "refund"
	OrderStatusFailed  = "failed"
)

// 退款单状态常量。
const (
	RefundStatusPending = "pending"
	RefundStatusSuccess = "success"
	RefundStatusFailed  = "failed"
)

// EPaymentOrder 持久化支付订单记录（对应表 payment_orders）。
// AmountFen 与 RefundedFen 均以人民币「分」为整数单位，避免浮点精度误差。
type EPaymentOrder struct {
	ID             uint64     `gorm:"primaryKey;autoIncrement" json:"id"`
	UUID           string     `gorm:"type:varchar(36);not null;uniqueIndex" json:"uuid"`
	UserID         string     `gorm:"type:varchar(64);not null;index" json:"user_id"`
	IdempotencyKey string     `gorm:"type:varchar(128);not null;uniqueIndex" json:"idempotency_key"`
	OrderNo        string     `gorm:"type:varchar(64);not null;uniqueIndex" json:"order_no"`
	AmountFen      int64      `gorm:"not null" json:"amount_fen"`
	Channel        string     `gorm:"type:varchar(32);not null;index" json:"channel"`
	ChannelTradeNo string     `gorm:"type:varchar(128);not null;default:'';index" json:"channel_trade_no"`
	Status         string     `gorm:"type:varchar(24);not null;default:'pending';index" json:"status"`
	Description    string     `gorm:"type:varchar(256);not null" json:"description"`
	CodeURL        string     `gorm:"type:text;not null;default:''" json:"code_url"`
	RefundedFen    int64      `gorm:"not null;default:0" json:"refunded_fen"`
	RefundNo       string     `gorm:"type:varchar(64);not null;default:''" json:"refund_no"`
	ExpiresAt      time.Time  `gorm:"not null;index" json:"expires_at"`
	PaidAt         *time.Time `json:"paid_at,omitempty"`
	NotifyPayload  string     `gorm:"type:text;not null;default:''" json:"-"`
	database.ETimestamps
}

func (EPaymentOrder) TableName() string { return "payment_orders" }

// EPaymentRefund 持久化单笔退款记录（对应表 payment_refunds）。
// RefundNo 全局唯一用于退款创建与回调幂等；状态流转 pending -> success / failed。
type EPaymentRefund struct {
	ID              uint64     `gorm:"primaryKey;autoIncrement" json:"id"`
	OrderNo         string     `gorm:"type:varchar(64);not null;index" json:"order_no"`
	RefundNo        string     `gorm:"type:varchar(64);not null;uniqueIndex" json:"refund_no"`
	ChannelRefundNo string     `gorm:"type:varchar(128);not null;default:'';index" json:"channel_refund_no"`
	AmountFen       int64      `gorm:"not null" json:"amount_fen"`
	Status          string     `gorm:"type:varchar(24);not null;default:'pending';index" json:"status"`
	Reason          string     `gorm:"type:varchar(256);not null;default:''" json:"reason"`
	NotifyPayload   string     `gorm:"type:text;not null;default:''" json:"-"`
	SucceededAt     *time.Time `json:"succeeded_at,omitempty"`
	database.ETimestamps
}

func (EPaymentRefund) TableName() string { return "payment_refunds" }

// AllModels 返回 payment 模块全部 GORM 模型列表，供 AutoMigrate 使用。
func AllModels() []any {
	return []any{
		&EPaymentOrder{},
		&EPaymentRefund{},
	}
}
