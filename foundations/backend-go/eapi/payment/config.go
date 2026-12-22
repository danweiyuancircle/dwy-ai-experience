package payment

import (
	"errors"
	"fmt"
	"net/http"
	"strings"
	"time"
)

const (
	// ChannelWechatPay 表示微信支付 V3 Native 渠道。
	ChannelWechatPay = "wechatpay"
	// ChannelAlipay 表示支付宝当面付渠道。
	ChannelAlipay = "alipay"

	// MinAmountFen 与 MaxAmountFen 限定单笔交易/退款合法金额范围（1 分 ~ 100 万元，防溢出与误操作）。
	MinAmountFen int64 = 1
	MaxAmountFen int64 = 100_000_000

	// DefaultOrderTTL 是未指定超时时间时的订单默认有效期（30 分钟）。
	DefaultOrderTTL = 30 * time.Minute
	// DefaultHTTPTimeout 是支付网关出站 HTTP 请求默认超时。
	DefaultHTTPTimeout = 10 * time.Second
)

// EWechatPayConfig 配置微信支付 V3（Native 扫码支付与退款）。
// PublicKeyPEM 为微信支付公钥模式 PEM，PublicKeyID 为对应的 PUB_KEY_ID_xxx。
// APIClientKeyPEM 为商户 RSA 私钥 PEM，APIV3Key 必须为精确 32 字节（AES-256-GCM 回调解密）。
type EWechatPayConfig struct {
	AppID           string        `env:"WECHATPAY_APP_ID"`
	MchID           string        `env:"WECHATPAY_MCH_ID"`
	CertSerialNo    string        `env:"WECHATPAY_CERT_SERIAL_NO"`
	APIV3Key        string        `env:"WECHATPAY_API_V3_KEY"`
	APIClientKeyPEM string        `env:"WECHATPAY_PRIVATE_KEY_PEM"`
	PublicKeyID     string        `env:"WECHATPAY_PUBLIC_KEY_ID"`
	PublicKeyPEM    string        `env:"WECHATPAY_PUBLIC_KEY_PEM"`
	NotifyURL       string        `env:"WECHATPAY_NOTIFY_URL"`
	RefundNotifyURL string        `env:"WECHATPAY_REFUND_NOTIFY_URL"`
	BaseURL         string        `env:"WECHATPAY_BASE_URL"`
	HTTPClient      *http.Client  `env:"-"`
	Timeout         time.Duration `env:"-"`
}

// Validate 校验微信支付 V3 必填参数与密钥长度。
func (c EWechatPayConfig) Validate() error {
	if strings.TrimSpace(c.AppID) == "" || strings.TrimSpace(c.MchID) == "" {
		return errors.New("payment: wechatpay app_id and mch_id are required")
	}
	if strings.TrimSpace(c.CertSerialNo) == "" {
		return errors.New("payment: wechatpay cert_serial_no is required")
	}
	if len(c.APIV3Key) != 32 {
		return fmt.Errorf("payment: wechatpay api_v3_key must be exactly 32 bytes, got %d", len(c.APIV3Key))
	}
	if strings.TrimSpace(c.APIClientKeyPEM) == "" {
		return errors.New("payment: wechatpay private key PEM is required")
	}
	if strings.TrimSpace(c.PublicKeyID) == "" || strings.TrimSpace(c.PublicKeyPEM) == "" {
		return errors.New("payment: wechatpay public_key_id and public_key_pem are required")
	}
	if strings.TrimSpace(c.NotifyURL) == "" {
		return errors.New("payment: wechatpay notify_url is required")
	}
	return nil
}

// EAlipayConfig 配置支付宝当面付（alipay.trade.precreate / query / close / refund）。
// PrivateKeyPEM 为应用 RSA2（PKCS1/PKCS8）私钥，AlipayPublicKeyPEM 为支付宝平台公钥（用于验签）。
type EAlipayConfig struct {
	AppID              string        `env:"ALIPAY_APP_ID"`
	PrivateKeyPEM      string        `env:"ALIPAY_PRIVATE_KEY_PEM"`
	AlipayPublicKeyPEM string        `env:"ALIPAY_PUBLIC_KEY_PEM"`
	NotifyURL          string        `env:"ALIPAY_NOTIFY_URL"`
	GatewayURL         string        `env:"ALIPAY_GATEWAY_URL"`
	IsProd             bool          `env:"ALIPAY_IS_PROD"`
	HTTPClient         *http.Client  `env:"-"`
	Timeout            time.Duration `env:"-"`
}

// Validate 校验支付宝配置必填字段。
func (c EAlipayConfig) Validate() error {
	if strings.TrimSpace(c.AppID) == "" {
		return errors.New("payment: alipay app_id is required")
	}
	if strings.TrimSpace(c.PrivateKeyPEM) == "" {
		return errors.New("payment: alipay private_key_pem is required")
	}
	if strings.TrimSpace(c.AlipayPublicKeyPEM) == "" {
		return errors.New("payment: alipay public_key_pem is required")
	}
	if strings.TrimSpace(c.NotifyURL) == "" {
		return errors.New("payment: alipay notify_url is required")
	}
	return nil
}

// EPaymentConfig 聚合支付服务级参数与各渠道配置。
type EPaymentConfig struct {
	OrderTTL  time.Duration
	WechatPay *EWechatPayConfig
	Alipay    *EAlipayConfig
	Now       func() time.Time
}
