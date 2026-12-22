package payment

import (
	"bytes"
	"context"
	"crypto"
	"crypto/aes"
	"crypto/cipher"
	"crypto/rand"
	"crypto/rsa"
	"crypto/sha256"
	"crypto/x509"
	"encoding/base64"
	"encoding/hex"
	"encoding/json"
	"encoding/pem"
	"errors"
	"fmt"
	"io"
	"math"
	"net/http"
	"net/url"
	"strconv"
	"strings"
	"time"
)

const (
	defaultWechatPayBaseURL = "https://api.mch.weixin.qq.com"
	wechatSignTestPrefix    = "WECHATPAY/SIGNTEST/"
	wechatTimestampSkewSec  = 300
	wechatMaxRespBytes      = 1 << 20
)

// EWechatPayGateway 实现微信支付 V3 官方协议（Native 下单、查单、关单、回调验签+AES-256-GCM 解密、退款与退款回调）。
// 强制校验 Wechatpay-Signature / Serial / Timestamp / Nonce，拒绝 SIGNTEST 探针并校验 5 分钟时间窗口防重放。
type EWechatPayGateway struct {
	cfg        EWechatPayConfig
	baseURL    string
	httpClient *http.Client
	mchPrivKey *rsa.PrivateKey
	wxPubKey   *rsa.PublicKey
	now        func() time.Time
}

// NewWechatPayGateway 校验配置与 RSA 密钥对，构造微信支付 V3 网关。
func NewWechatPayGateway(cfg EWechatPayConfig) (*EWechatPayGateway, error) {
	if err := cfg.Validate(); err != nil {
		return nil, err
	}
	privKey, err := parseRSAPrivateKeyPEM(cfg.APIClientKeyPEM)
	if err != nil {
		return nil, fmt.Errorf("payment: invalid wechatpay private key: %w", err)
	}
	pubKey, err := parseRSAPublicKeyPEM(cfg.PublicKeyPEM)
	if err != nil {
		return nil, fmt.Errorf("payment: invalid wechatpay public key: %w", err)
	}
	baseURL := strings.TrimRight(strings.TrimSpace(cfg.BaseURL), "/")
	if baseURL == "" {
		baseURL = defaultWechatPayBaseURL
	}
	httpClient := cfg.HTTPClient
	if httpClient == nil {
		timeout := cfg.Timeout
		if timeout <= 0 {
			timeout = DefaultHTTPTimeout
		}
		httpClient = &http.Client{Timeout: timeout}
	}
	return &EWechatPayGateway{
		cfg:        cfg,
		baseURL:    baseURL,
		httpClient: httpClient,
		mchPrivKey: privKey,
		wxPubKey:   pubKey,
		now:        time.Now,
	}, nil
}

func (g *EWechatPayGateway) Channel() string { return ChannelWechatPay }

// CreateNativeOrder 调用微信支付 V3 Native 下单接口（POST /v3/pay/transactions/native）。
func (g *EWechatPayGateway) CreateNativeOrder(ctx context.Context, req ECreateNativeOrderRequest) (*ECreateNativeOrderResult, error) {
	payload := map[string]any{
		"appid":        g.cfg.AppID,
		"mchid":        g.cfg.MchID,
		"description":  req.Description,
		"out_trade_no": req.OrderNo,
		"notify_url":   g.cfg.NotifyURL,
		"amount": map[string]any{
			"total":    req.AmountFen,
			"currency": "CNY",
		},
	}
	if !req.ExpiresAt.IsZero() {
		payload["time_expire"] = req.ExpiresAt.Format(time.RFC3339)
	}

	respBody, err := g.doRequest(ctx, http.MethodPost, "/v3/pay/transactions/native", payload)
	if err != nil {
		return nil, err
	}
	var res struct {
		CodeURL string `json:"code_url"`
	}
	if err := json.Unmarshal(respBody, &res); err != nil || strings.TrimSpace(res.CodeURL) == "" {
		return nil, newChannelError("微信支付下单响应缺少 code_url", err)
	}
	return &ECreateNativeOrderResult{CodeURL: res.CodeURL}, nil
}

// QueryOrder 按商户订单号查询微信支付 V3 交易状态（GET /v3/pay/transactions/out-trade-no/{out_trade_no}）。
func (g *EWechatPayGateway) QueryOrder(ctx context.Context, orderNo string) (*EOrderQueryResult, error) {
	path := fmt.Sprintf("/v3/pay/transactions/out-trade-no/%s?mchid=%s",
		url.PathEscape(orderNo),
		url.QueryEscape(g.cfg.MchID),
	)
	respBody, err := g.doRequest(ctx, http.MethodGet, path, nil)
	if err != nil {
		return nil, err
	}
	var res wechatTransactionPayload
	if err := json.Unmarshal(respBody, &res); err != nil {
		return nil, newChannelError("解析微信支付查单响应失败", err)
	}
	return &EOrderQueryResult{
		OrderNo:        res.OutTradeNo,
		ChannelTradeNo: res.TransactionID,
		Status:         mapWechatTradeState(res.TradeState),
		AmountFen:      res.Amount.Total,
		PaidAt:         parseRFC3339Ptr(res.SuccessTime),
		RawBody:        string(respBody),
	}, nil
}

// CloseOrder 关闭微信支付未支付订单（POST /v3/pay/transactions/out-trade-no/{out_trade_no}/close）。
func (g *EWechatPayGateway) CloseOrder(ctx context.Context, orderNo string) error {
	path := fmt.Sprintf("/v3/pay/transactions/out-trade-no/%s/close", url.PathEscape(orderNo))
	_, err := g.doRequest(ctx, http.MethodPost, path, map[string]any{
		"mchid": g.cfg.MchID,
	})
	return err
}

// VerifyNotify 校验微信支付 V3 回调头签名（含 SIGNTEST 防护与时间窗口检查）并解密 AES-256-GCM 业务报文。
func (g *EWechatPayGateway) VerifyNotify(_ context.Context, headers http.Header, body []byte) (*EPaymentNotifyResult, error) {
	plain, err := g.verifyAndDecryptNotify(headers, body)
	if err != nil {
		return nil, err
	}
	var res wechatTransactionPayload
	if err := json.Unmarshal(plain, &res); err != nil {
		return nil, newVerifyFailedError("解析微信支付回调报文失败", err)
	}
	if res.AppID != g.cfg.AppID {
		return nil, newVerifyFailedError("微信支付回调 appid 不匹配", nil)
	}
	if res.MchID != g.cfg.MchID {
		return nil, newVerifyFailedError("微信支付回调 mchid 不匹配", nil)
	}
	if res.Amount.Currency != "CNY" {
		return nil, newVerifyFailedError("微信支付回调币种非 CNY", nil)
	}
	if strings.TrimSpace(res.OutTradeNo) == "" {
		return nil, newVerifyFailedError("微信支付回调缺少 out_trade_no", nil)
	}
	return &EPaymentNotifyResult{
		OrderNo:        res.OutTradeNo,
		ChannelTradeNo: res.TransactionID,
		Status:         mapWechatTradeState(res.TradeState),
		AmountFen:      res.Amount.Total,
		PaidAt:         parseRFC3339Ptr(res.SuccessTime),
		RawBody:        string(plain),
	}, nil
}

// CreateRefund 调用微信支付 V3 申请退款接口（POST /v3/refund/domestic/refunds）。
func (g *EWechatPayGateway) CreateRefund(ctx context.Context, req ECreateRefundRequest) (*ECreateRefundResult, error) {
	payload := map[string]any{
		"out_trade_no":  req.OrderNo,
		"out_refund_no": req.RefundNo,
		"amount": map[string]any{
			"refund":   req.RefundAmountFen,
			"total":    req.TotalAmountFen,
			"currency": "CNY",
		},
	}
	if req.Reason != "" {
		payload["reason"] = req.Reason
	}
	if g.cfg.RefundNotifyURL != "" {
		payload["notify_url"] = g.cfg.RefundNotifyURL
	}
	respBody, err := g.doRequest(ctx, http.MethodPost, "/v3/refund/domestic/refunds", payload)
	if err != nil {
		return nil, err
	}
	var res struct {
		RefundID    string `json:"refund_id"`
		OutRefundNo string `json:"out_refund_no"`
		Status      string `json:"status"`
	}
	if err := json.Unmarshal(respBody, &res); err != nil {
		return nil, newChannelError("解析微信支付退款响应失败", err)
	}
	return &ECreateRefundResult{
		RefundNo:        res.OutRefundNo,
		ChannelRefundNo: res.RefundID,
		Status:          mapWechatRefundStatus(res.Status),
		RawBody:         string(respBody),
	}, nil
}

// VerifyRefundNotify 验签并解密微信支付 V3 退款异步通知。
func (g *EWechatPayGateway) VerifyRefundNotify(_ context.Context, headers http.Header, body []byte) (*ERefundNotifyResult, error) {
	plain, err := g.verifyAndDecryptNotify(headers, body)
	if err != nil {
		return nil, err
	}
	var res struct {
		MchID       string `json:"mchid"`
		OutTradeNo  string `json:"out_trade_no"`
		OutRefundNo string `json:"out_refund_no"`
		RefundID    string `json:"refund_id"`
		RefundState string `json:"refund_status"`
		Amount      struct {
			Refund   int64  `json:"refund"`
			Currency string `json:"currency"`
		} `json:"amount"`
	}
	if err := json.Unmarshal(plain, &res); err != nil {
		return nil, newVerifyFailedError("解析微信退款回调报文失败", err)
	}
	if res.MchID != g.cfg.MchID {
		return nil, newVerifyFailedError("微信退款回调 mchid 不匹配", nil)
	}
	if res.Amount.Currency != "" && res.Amount.Currency != "CNY" {
		return nil, newVerifyFailedError("微信退款回调币种非 CNY", nil)
	}
	if strings.TrimSpace(res.OutRefundNo) == "" {
		return nil, newVerifyFailedError("微信退款回调缺少 out_refund_no", nil)
	}
	return &ERefundNotifyResult{
		OrderNo:         res.OutTradeNo,
		RefundNo:        res.OutRefundNo,
		ChannelRefundNo: res.RefundID,
		RefundAmountFen: res.Amount.Refund,
		Status:          mapWechatRefundStatus(res.RefundState),
		RawBody:         string(plain),
	}, nil
}

func (g *EWechatPayGateway) verifyAndDecryptNotify(headers http.Header, body []byte) ([]byte, error) {
	sig := strings.TrimSpace(headers.Get("Wechatpay-Signature"))
	serial := strings.TrimSpace(headers.Get("Wechatpay-Serial"))
	timestamp := strings.TrimSpace(headers.Get("Wechatpay-Timestamp"))
	nonce := strings.TrimSpace(headers.Get("Wechatpay-Nonce"))

	if sig == "" || serial == "" || timestamp == "" || nonce == "" {
		return nil, newVerifyFailedError("缺少微信支付回调签名头", nil)
	}
	// 微信支付定期推送以 WECHATPAY/SIGNTEST/ 开头的验签探针，必须无条件拒绝。
	if strings.HasPrefix(sig, wechatSignTestPrefix) {
		return nil, newVerifyFailedError("拒绝微信支付签名探针请求", nil)
	}
	if serial != g.cfg.PublicKeyID {
		return nil, newVerifyFailedError("微信支付回调证书/公钥序列号不匹配", nil)
	}
	ts, err := strconv.ParseInt(timestamp, 10, 64)
	if err != nil || math.Abs(float64(g.now().Unix()-ts)) > wechatTimestampSkewSec {
		return nil, newVerifyFailedError("微信支付回调时间戳无效或已过期", err)
	}

	sigBytes, err := base64.StdEncoding.DecodeString(sig)
	if err != nil {
		return nil, newVerifyFailedError("微信支付回调签名 Base64 无效", err)
	}
	msg := timestamp + "\n" + nonce + "\n" + string(body) + "\n"
	digest := sha256.Sum256([]byte(msg))
	if err := rsa.VerifyPKCS1v15(g.wxPubKey, crypto.SHA256, digest[:], sigBytes); err != nil {
		return nil, newVerifyFailedError("微信支付回调 RSA 验签失败", err)
	}

	var envelope struct {
		Resource struct {
			Algorithm      string `json:"algorithm"`
			Ciphertext     string `json:"ciphertext"`
			AssociatedData string `json:"associated_data"`
			Nonce          string `json:"nonce"`
		} `json:"resource"`
	}
	if err := json.Unmarshal(body, &envelope); err != nil {
		return nil, newVerifyFailedError("解析微信支付回调外层 JSON 失败", err)
	}
	if envelope.Resource.Algorithm != "AEAD_AES_256_GCM" {
		return nil, newVerifyFailedError("不支持的微信回调加密算法", nil)
	}
	plain, err := decryptWechatResource(
		[]byte(g.cfg.APIV3Key),
		envelope.Resource.Ciphertext,
		envelope.Resource.Nonce,
		envelope.Resource.AssociatedData,
	)
	if err != nil {
		return nil, newVerifyFailedError("解密微信支付回调密文失败", err)
	}
	return plain, nil
}

func (g *EWechatPayGateway) doRequest(ctx context.Context, method, pathWithQuery string, bodyObj any) ([]byte, error) {
	var bodyBytes []byte
	if bodyObj != nil {
		b, err := json.Marshal(bodyObj)
		if err != nil {
			return nil, newChannelError("序列化微信支付请求失败", err)
		}
		bodyBytes = b
	}

	authHeader, err := g.buildAuthHeader(method, pathWithQuery, string(bodyBytes))
	if err != nil {
		return nil, newChannelError("构造微信支付请求签名失败", err)
	}

	var bodyReader io.Reader
	if len(bodyBytes) > 0 {
		bodyReader = bytes.NewReader(bodyBytes)
	}
	req, err := http.NewRequestWithContext(ctx, method, g.baseURL+pathWithQuery, bodyReader)
	if err != nil {
		return nil, newChannelError("构造微信支付 HTTP 请求失败", err)
	}
	req.Header.Set("Authorization", authHeader)
	req.Header.Set("Accept", "application/json")
	req.Header.Set("Wechatpay-Serial", g.cfg.PublicKeyID)
	if len(bodyBytes) > 0 {
		req.Header.Set("Content-Type", "application/json")
	}

	resp, err := g.httpClient.Do(req)
	if err != nil {
		return nil, newChannelError("请求微信支付接口失败", err)
	}
	defer resp.Body.Close()

	respBody, err := io.ReadAll(io.LimitReader(resp.Body, wechatMaxRespBytes))
	if err != nil {
		return nil, newChannelError("读取微信支付响应失败", err)
	}
	if resp.StatusCode < 200 || resp.StatusCode >= 300 {
		detail := fmt.Sprintf("微信支付返回错误状态 %d", resp.StatusCode)
		// HTTP 4xx（除 408 请求超时与 429 限流外）代表微信支付明确拒绝本次请求，可安全回滚预占状态；
		// 408/429/5xx 均属于结果不确定错误，禁止立即回滚退款额度。
		if resp.StatusCode >= 400 && resp.StatusCode < 500 &&
			resp.StatusCode != http.StatusRequestTimeout &&
			resp.StatusCode != http.StatusTooManyRequests {
			return nil, newDefiniteChannelRejectError(detail, errors.New(string(respBody)))
		}
		return nil, newChannelError(detail, errors.New(string(respBody)))
	}
	return respBody, nil
}

func (g *EWechatPayGateway) buildAuthHeader(method, canonicalURL, body string) (string, error) {
	ts := strconv.FormatInt(g.now().Unix(), 10)
	nonceBytes := make([]byte, 16)
	if _, err := rand.Read(nonceBytes); err != nil {
		return "", err
	}
	nonce := hex.EncodeToString(nonceBytes)
	msg := method + "\n" + canonicalURL + "\n" + ts + "\n" + nonce + "\n" + body + "\n"
	digest := sha256.Sum256([]byte(msg))
	sig, err := rsa.SignPKCS1v15(rand.Reader, g.mchPrivKey, crypto.SHA256, digest[:])
	if err != nil {
		return "", err
	}
	return fmt.Sprintf(
		`WECHATPAY2-SHA256-RSA2048 mchid="%s",nonce_str="%s",signature="%s",timestamp="%s",serial_no="%s"`,
		g.cfg.MchID, nonce, base64.StdEncoding.EncodeToString(sig), ts, g.cfg.CertSerialNo,
	), nil
}

type wechatTransactionPayload struct {
	AppID         string `json:"appid"`
	MchID         string `json:"mchid"`
	OutTradeNo    string `json:"out_trade_no"`
	TransactionID string `json:"transaction_id"`
	TradeState    string `json:"trade_state"`
	SuccessTime   string `json:"success_time"`
	Amount        struct {
		Total    int64  `json:"total"`
		Currency string `json:"currency"`
	} `json:"amount"`
}

func mapWechatTradeState(state string) string {
	switch strings.ToUpper(strings.TrimSpace(state)) {
	case "SUCCESS":
		return OrderStatusSuccess
	case "REFUND":
		return OrderStatusRefund
	case "CLOSED", "REVOKED":
		return OrderStatusClosed
	case "PAYERROR":
		return OrderStatusFailed
	default:
		return OrderStatusPending
	}
}

func mapWechatRefundStatus(status string) string {
	switch strings.ToUpper(strings.TrimSpace(status)) {
	case "SUCCESS":
		return RefundStatusSuccess
	case "CLOSED", "ABNORMAL":
		return RefundStatusFailed
	default:
		return RefundStatusPending
	}
}

func decryptWechatResource(apiV3Key []byte, ciphertextB64, nonce, associatedData string) ([]byte, error) {
	ct, err := base64.StdEncoding.DecodeString(ciphertextB64)
	if err != nil {
		return nil, err
	}
	block, err := aes.NewCipher(apiV3Key)
	if err != nil {
		return nil, err
	}
	gcm, err := cipher.NewGCM(block)
	if err != nil {
		return nil, err
	}
	nonceBytes := []byte(nonce)
	if len(nonceBytes) != gcm.NonceSize() {
		return nil, fmt.Errorf("invalid GCM nonce length %d, want %d", len(nonceBytes), gcm.NonceSize())
	}
	return gcm.Open(nil, nonceBytes, ct, []byte(associatedData))
}

func parseRFC3339Ptr(raw string) *time.Time {
	if strings.TrimSpace(raw) == "" {
		return nil
	}
	t, err := time.Parse(time.RFC3339, raw)
	if err != nil {
		return nil
	}
	return &t
}

func parseRSAPrivateKeyPEM(pemStr string) (*rsa.PrivateKey, error) {
	block, _ := pem.Decode([]byte(strings.TrimSpace(pemStr)))
	if block == nil {
		return nil, errors.New("invalid PEM block")
	}
	if key, err := x509.ParsePKCS8PrivateKey(block.Bytes); err == nil {
		rsaKey, ok := key.(*rsa.PrivateKey)
		if !ok {
			return nil, errors.New("not an RSA private key")
		}
		return rsaKey, nil
	}
	return x509.ParsePKCS1PrivateKey(block.Bytes)
}

func parseRSAPublicKeyPEM(pemStr string) (*rsa.PublicKey, error) {
	trimmed := strings.TrimSpace(pemStr)
	block, _ := pem.Decode([]byte(trimmed))
	if block == nil {
		// 兼容支付宝常见的裸 Base64 公钥字符串（无 BEGIN/END 头）。
		raw, err := base64.StdEncoding.DecodeString(strings.NewReplacer("\n", "", "\r", "", " ", "").Replace(trimmed))
		if err != nil {
			return nil, errors.New("invalid PEM or base64 public key")
		}
		block = &pem.Block{Type: "PUBLIC KEY", Bytes: raw}
	}
	if block.Type == "CERTIFICATE" {
		cert, err := x509.ParseCertificate(block.Bytes)
		if err != nil {
			return nil, err
		}
		rsaPub, ok := cert.PublicKey.(*rsa.PublicKey)
		if !ok {
			return nil, errors.New("certificate does not contain RSA public key")
		}
		return rsaPub, nil
	}
	if pub, err := x509.ParsePKIXPublicKey(block.Bytes); err == nil {
		rsaPub, ok := pub.(*rsa.PublicKey)
		if !ok {
			return nil, errors.New("not an RSA public key")
		}
		return rsaPub, nil
	}
	return x509.ParsePKCS1PublicKey(block.Bytes)
}
