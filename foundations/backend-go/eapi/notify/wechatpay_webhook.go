package notify

import (
	"context"
	"errors"
	"fmt"
	"net/http"
	"regexp"
	"strings"
	"time"

	"github.com/gin-gonic/gin"
)

const (
	defaultWechatPayMaxBodyBytes = 64 * 1024
	defaultWechatPayWebhookPath  = "/webhooks/wechatpay"
	wechatPayUTF8Budget          = 1800
)

var (
	wechatMchIDRe = regexp.MustCompile(`^[0-9]{1,32}$`)
	wechatAppIDRe = regexp.MustCompile(`^[A-Za-z0-9_-]{1,64}$`)
	wechatIDRe    = regexp.MustCompile(`^[A-Za-z0-9_*|@-]{1,64}$`)
	wechatOrderRe = regexp.MustCompile(`^[A-Za-z0-9_*|@-]{1,32}$`)
)

// EWechatPayNotifyConfig 定义微信支付 V3 回调路由与商户/应用身份约束。
type EWechatPayNotifyConfig struct {
	MchID        string
	AppID        string
	Scope        string
	Path         string
	MaxBodyBytes int64
}

func (c EWechatPayNotifyConfig) normalized() (EWechatPayNotifyConfig, error) {
	out := c
	if out.Path == "" {
		out.Path = defaultWechatPayWebhookPath
	}
	if out.MaxBodyBytes <= 0 {
		out.MaxBodyBytes = defaultWechatPayMaxBodyBytes
	}
	if !wechatMchIDRe.MatchString(out.MchID) {
		return out, errors.New("invalid wechatpay mchid")
	}
	if !wechatAppIDRe.MatchString(out.AppID) {
		return out, errors.New("invalid wechatpay appid")
	}
	if err := validateNonEmptyBounded(out.Scope, 128, "invalid wechatpay scope"); err != nil {
		return out, err
	}
	return out, nil
}

// EWechatPayVerifiedNotification 是通过 SDK 验签解密及业务约束校验后的微信支付付款或退款通知。
type EWechatPayVerifiedNotification struct {
	EventType       string     `json:"event_type"`
	ProviderEventID string     `json:"provider_event_id,omitempty"`
	OrderNo         string     `json:"order_no"`
	TransactionID   string     `json:"transaction_id"`
	AmountFen       int64      `json:"amount_fen"`
	TradeType       string     `json:"trade_type,omitempty"`
	TradeState      string     `json:"trade_state,omitempty"`
	RefundNo        string     `json:"refund_no,omitempty"`
	RefundID        string     `json:"refund_id,omitempty"`
	RefundFen       int64      `json:"refund_fen,omitempty"`
	RefundStatus    string     `json:"refund_status,omitempty"`
	OccurredAt      *time.Time `json:"occurred_at,omitempty"`
}

// WechatPayDecryptCallback 由宿主注入（如封装微信支付 V3 SDK 的验签与 AEAD_AES_256_GCM 解密），
// 返回已解密且包含 event_type/id/create_time/resource 字段的字典。
type WechatPayDecryptCallback func(ctx context.Context, headers map[string]string, body []byte) (map[string]any, error)

// EWechatPayVerificationError 表示脱敏后的微信支付回调校验失败，不泄露报文、签名或密钥。
type EWechatPayVerificationError struct{}

func (EWechatPayVerificationError) Error() string {
	return "Wechat Pay notification verification failed"
}

// EWechatPayNotificationVerifier 校验请求头、拒绝探测签名、调用宿主解密回调并严格核对商户/应用/币种与金额约束。
type EWechatPayNotificationVerifier struct {
	cfg      EWechatPayNotifyConfig
	callback WechatPayDecryptCallback
}

// NewWechatPayNotificationVerifier 构造微信支付 V3 回调验证器。
func NewWechatPayNotificationVerifier(cfg EWechatPayNotifyConfig, callback WechatPayDecryptCallback) (*EWechatPayNotificationVerifier, error) {
	if callback == nil {
		return nil, errors.New("notify: wechatpay decrypt callback must not be nil")
	}
	norm, err := cfg.normalized()
	if err != nil {
		return nil, err
	}
	return &EWechatPayNotificationVerifier{
		cfg:      norm,
		callback: callback,
	}, nil
}

// Config 返回规范化后的配置，供路由注册一致性核对。
func (v *EWechatPayNotificationVerifier) Config() EWechatPayNotifyConfig {
	return v.cfg
}

// Verify 校验必填请求头与上限、拒绝 WECHATPAY/SIGNTEST/ 探测签名，委托回调解密后校验 mchid/appid/CNY/refund_fen<=amount_fen。
func (v *EWechatPayNotificationVerifier) Verify(ctx context.Context, headers http.Header, body []byte) (*EWechatPayVerifiedNotification, error) {
	if len(body) < 1 || int64(len(body)) > v.cfg.MaxBodyBytes {
		return nil, EWechatPayVerificationError{}
	}

	normalized := make(map[string]string, len(headers))
	for k, vals := range headers {
		if len(vals) > 0 {
			normalized[strings.ToLower(k)] = vals[0]
		}
	}

	headerLimits := []struct {
		name     string
		max      int
		required bool
	}{
		{"wechatpay-signature", 4096, true},
		{"wechatpay-timestamp", 32, true},
		{"wechatpay-nonce", 256, true},
		{"wechatpay-serial", 128, true},
		{"wechatpay-signature-type", 64, false},
	}
	for _, lim := range headerLimits {
		val := strings.TrimSpace(normalized[lim.name])
		if lim.required && val == "" {
			return nil, EWechatPayVerificationError{}
		}
		if len(normalized[lim.name]) > lim.max {
			return nil, EWechatPayVerificationError{}
		}
	}

	if strings.HasPrefix(normalized["wechatpay-signature"], "WECHATPAY/SIGNTEST/") {
		return nil, EWechatPayVerificationError{}
	}

	data, err := v.callback(ctx, normalized, body)
	if err != nil || data == nil {
		return nil, EWechatPayVerificationError{}
	}

	resource, ok := data["resource"].(map[string]any)
	if !ok || resource == nil {
		return nil, EWechatPayVerificationError{}
	}
	if stringField(resource, "mchid") != v.cfg.MchID {
		return nil, EWechatPayVerificationError{}
	}

	eventType := stringField(data, "event_type")
	providerEventID := stringField(data, "id")
	orderNo := stringField(resource, "out_trade_no")
	transactionID := stringField(resource, "transaction_id")
	if providerEventID == "" || !wechatOrderRe.MatchString(orderNo) || !wechatIDRe.MatchString(transactionID) {
		return nil, EWechatPayVerificationError{}
	}

	amount, ok := resource["amount"].(map[string]any)
	if !ok || amount == nil {
		return nil, EWechatPayVerificationError{}
	}
	amountFen, ok := int64Field(amount, "total")
	if !ok || amountFen <= 0 {
		return nil, EWechatPayVerificationError{}
	}

	currency := stringField(amount, "currency")
	if currency == "" && strings.HasPrefix(eventType, "REFUND.") {
		// 直连退款通知不保证提供 currency 字段；付款通知必须显式为 CNY。
		currency = "CNY"
	}
	if currency != "CNY" {
		return nil, EWechatPayVerificationError{}
	}

	var occurredAt *time.Time
	if rawTime := stringField(data, "create_time"); rawTime != "" {
		t, err := time.Parse(time.RFC3339, rawTime)
		if err != nil {
			return nil, EWechatPayVerificationError{}
		}
		occurredAt = &t
	}

	res := &EWechatPayVerifiedNotification{
		EventType:       eventType,
		ProviderEventID: providerEventID,
		OrderNo:         orderNo,
		TransactionID:   transactionID,
		AmountFen:       amountFen,
		OccurredAt:      occurredAt,
	}

	switch eventType {
	case "TRANSACTION.SUCCESS":
		if stringField(resource, "appid") != v.cfg.AppID {
			return nil, EWechatPayVerificationError{}
		}
		tradeType := stringField(resource, "trade_type")
		tradeState := stringField(resource, "trade_state")
		if !isValidWechatTradeType(tradeType) || tradeState != "SUCCESS" {
			return nil, EWechatPayVerificationError{}
		}
		res.TradeType = tradeType
		res.TradeState = tradeState
		return res, nil

	case "REFUND.SUCCESS", "REFUND.ABNORMAL", "REFUND.CLOSED":
		if rawAppID, exists := resource["appid"]; exists && rawAppID != nil {
			if s, ok := rawAppID.(string); !ok || s != v.cfg.AppID {
				return nil, EWechatPayVerificationError{}
			}
		}
		refundNo := stringField(resource, "out_refund_no")
		refundID := stringField(resource, "refund_id")
		refundStatus := stringField(resource, "refund_status")
		refundFen, ok := int64Field(amount, "refund")
		expectedStatus := strings.TrimPrefix(eventType, "REFUND.")
		if !ok || refundFen <= 0 || refundFen > amountFen ||
			!wechatIDRe.MatchString(refundNo) || !wechatIDRe.MatchString(refundID) ||
			refundStatus != expectedStatus {
			return nil, EWechatPayVerificationError{}
		}
		res.RefundNo = refundNo
		res.RefundID = refundID
		res.RefundFen = refundFen
		res.RefundStatus = refundStatus
		return res, nil

	default:
		return nil, EWechatPayVerificationError{}
	}
}

// WechatPayNotificationEvent 将已验证的微信支付付款/退款结果转换为统一通知事件，
// 使用业务去重键 wechat:payment:{order_no}:success / wechat:refund:{refund_no}:{refund_status}。
func WechatPayNotificationEvent(result *EWechatPayVerifiedNotification, scope string) (ENotificationEvent, error) {
	if result == nil {
		return ENotificationEvent{}, errors.New("result must not be nil")
	}
	if err := validateNonEmptyBounded(scope, 128, "invalid wechatpay scope"); err != nil {
		return ENotificationEvent{}, err
	}

	var (
		eventID string
		lines   []string
	)
	data := map[string]any{
		"event_type":     result.EventType,
		"order_no":       result.OrderNo,
		"transaction_id": result.TransactionID,
		"amount_fen":     result.AmountFen,
	}
	if result.ProviderEventID != "" {
		data["provider_event_id"] = result.ProviderEventID
	}

	if result.EventType == "TRANSACTION.SUCCESS" {
		eventID = fmt.Sprintf("wechat:payment:%s:success", result.OrderNo)
		lines = []string{
			"微信支付成功",
			"订单号：" + result.OrderNo,
			"微信交易号：" + result.TransactionID,
			"金额：CNY " + formatFen(result.AmountFen),
		}
		data["trade_type"] = result.TradeType
		data["trade_state"] = result.TradeState
	} else {
		statusLabels := map[string]string{
			"SUCCESS":  "成功",
			"ABNORMAL": "异常",
			"CLOSED":   "关闭",
		}
		label, ok := statusLabels[result.RefundStatus]
		if !ok {
			return ENotificationEvent{}, errors.New("invalid refund status")
		}
		eventID = fmt.Sprintf("wechat:refund:%s:%s", result.RefundNo, result.RefundStatus)
		lines = []string{
			"微信退款" + label,
			"订单号：" + result.OrderNo,
			"微信交易号：" + result.TransactionID,
			"退款单号：" + result.RefundNo,
			"微信退款号：" + result.RefundID,
			"原金额：CNY " + formatFen(result.AmountFen),
			"退款金额：CNY " + formatFen(result.RefundFen),
		}
		data["refund_no"] = result.RefundNo
		data["refund_id"] = result.RefundID
		data["refund_fen"] = result.RefundFen
		data["refund_status"] = result.RefundStatus
	}

	if result.OccurredAt != nil {
		iso := result.OccurredAt.Format(time.RFC3339)
		lines = append(lines, "事件时间："+iso)
		data["occurred_at"] = iso
	}

	content := strings.Join(lines, "\n")
	if len(content) > wechatPayUTF8Budget {
		return ENotificationEvent{}, errors.New("notification content exceeds UTF8 byte budget")
	}

	return ENotificationEvent{
		Source:    "wechatpay",
		Scope:     scope,
		EventID:   eventID,
		EventType: result.EventType,
		Content:   content,
		Data:      data,
	}, nil
}

// RegisterWechatPayWebhook 在 router 上挂载微信支付 V3 通知路由。
// 超过 MaxBodyBytes 返回 413；缺少必填签名头或验签/业务校验失败返回 401；事件构造失败返回 400；sink 失败返回 503；成功返回 204。
func RegisterWechatPayWebhook(router gin.IRoutes, verifier *EWechatPayNotificationVerifier, sink EventSink) error {
	if verifier == nil {
		return errors.New("notify: wechatpay verifier must not be nil")
	}
	if sink == nil {
		return errors.New("notify: wechatpay sink must not be nil")
	}
	cfg := verifier.Config()

	router.POST(cfg.Path, func(c *gin.Context) {
		raw, tooLarge, err := readBoundedBody(c.Request.Body, cfg.MaxBodyBytes)
		if tooLarge {
			c.Status(http.StatusRequestEntityTooLarge)
			return
		}
		if err != nil {
			c.Status(http.StatusBadRequest)
			return
		}

		verified, err := verifier.Verify(c.Request.Context(), c.Request.Header, raw)
		if err != nil {
			c.Status(http.StatusUnauthorized)
			return
		}

		event, err := WechatPayNotificationEvent(verified, cfg.Scope)
		if err != nil {
			c.Status(http.StatusBadRequest)
			return
		}

		if _, err := sink(c.Request.Context(), event); err != nil {
			// sink 失败返回 503 让微信支付侧触发重试，响应体保持空避免泄露内部信息。
			c.Status(http.StatusServiceUnavailable)
			return
		}
		c.Status(http.StatusNoContent)
	})
	return nil
}

func formatFen(fen int64) string {
	return fmt.Sprintf("%d.%02d", fen/100, fen%100)
}

func isValidWechatTradeType(v string) bool {
	switch v {
	case "JSAPI", "NATIVE", "APP", "MWEB", "MICROPAY":
		return true
	default:
		return false
	}
}

func stringField(m map[string]any, key string) string {
	v, ok := m[key]
	if !ok || v == nil {
		return ""
	}
	s, _ := v.(string)
	return s
}

func int64Field(m map[string]any, key string) (int64, bool) {
	v, ok := m[key]
	if !ok || v == nil {
		return 0, false
	}
	switch n := v.(type) {
	case int:
		return int64(n), true
	case int64:
		return n, true
	case float64:
		if n != float64(int64(n)) {
			return 0, false
		}
		return int64(n), true
	default:
		return 0, false
	}
}
