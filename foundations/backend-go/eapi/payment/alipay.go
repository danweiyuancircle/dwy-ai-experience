package payment

import (
	"context"
	"crypto"
	"crypto/rand"
	"crypto/rsa"
	"crypto/sha256"
	"encoding/base64"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"net/http"
	"net/url"
	"regexp"
	"sort"
	"strconv"
	"strings"
	"time"
)

const (
	alipayProdGateway    = "https://openapi.alipay.com/gateway.do"
	alipaySandboxGateway = "https://openapi-sandbox.dl.alipaydev.com/gateway.do"
	alipayMaxRespBytes   = 1 << 20
)

var (
	shanghaiLoc    = time.FixedZone("Asia/Shanghai", 8*3600)
	yuanAmountExpr = regexp.MustCompile(`^[0-9]+(?:\.[0-9]{1,2})?$`)
)

// EAlipayGateway 实现支付宝 OpenAPI RSA2（SHA256WithRSA）当面付协议：
// alipay.trade.precreate / alipay.trade.query / alipay.trade.close / alipay.trade.refund 与异步通知验签。
type EAlipayGateway struct {
	cfg        EAlipayConfig
	gatewayURL string
	httpClient *http.Client
	appPrivKey *rsa.PrivateKey
	aliPubKey  *rsa.PublicKey
	now        func() time.Time
}

// NewAlipayGateway 校验配置与 RSA2 密钥，创建支付宝当面付网关。
func NewAlipayGateway(cfg EAlipayConfig) (*EAlipayGateway, error) {
	if err := cfg.Validate(); err != nil {
		return nil, err
	}
	privKey, err := parseRSAPrivateKeyPEM(cfg.PrivateKeyPEM)
	if err != nil {
		return nil, fmt.Errorf("payment: invalid alipay private key: %w", err)
	}
	pubKey, err := parseRSAPublicKeyPEM(cfg.AlipayPublicKeyPEM)
	if err != nil {
		return nil, fmt.Errorf("payment: invalid alipay public key: %w", err)
	}
	gatewayURL := strings.TrimSpace(cfg.GatewayURL)
	if gatewayURL == "" {
		if cfg.IsProd {
			gatewayURL = alipayProdGateway
		} else {
			gatewayURL = alipaySandboxGateway
		}
	}
	httpClient := cfg.HTTPClient
	if httpClient == nil {
		timeout := cfg.Timeout
		if timeout <= 0 {
			timeout = DefaultHTTPTimeout
		}
		httpClient = &http.Client{Timeout: timeout}
	}
	return &EAlipayGateway{
		cfg:        cfg,
		gatewayURL: gatewayURL,
		httpClient: httpClient,
		appPrivKey: privKey,
		aliPubKey:  pubKey,
		now:        time.Now,
	}, nil
}

func (g *EAlipayGateway) Channel() string { return ChannelAlipay }

// CreateNativeOrder 调用 alipay.trade.precreate 获取扫码支付二维码链接。
func (g *EAlipayGateway) CreateNativeOrder(ctx context.Context, req ECreateNativeOrderRequest) (*ECreateNativeOrderResult, error) {
	biz := map[string]any{
		"out_trade_no": req.OrderNo,
		"total_amount": formatFenToYuan(req.AmountFen),
		"subject":      req.Description,
	}
	if !req.ExpiresAt.IsZero() {
		biz["time_expire"] = req.ExpiresAt.In(shanghaiLoc).Format("2006-01-02 15:04:05")
	}

	raw, err := g.execute(ctx, "alipay.trade.precreate", biz, g.cfg.NotifyURL)
	if err != nil {
		return nil, err
	}
	var res struct {
		Code       string `json:"code"`
		Msg        string `json:"msg"`
		SubCode    string `json:"sub_code"`
		SubMsg     string `json:"sub_msg"`
		OutTradeNo string `json:"out_trade_no"`
		QrCode     string `json:"qr_code"`
	}
	if err := json.Unmarshal(raw, &res); err != nil {
		return nil, newChannelError("解析支付宝预下单响应失败", err)
	}
	if res.Code != "10000" || strings.TrimSpace(res.QrCode) == "" {
		return nil, newChannelError(fmt.Sprintf("支付宝预下单失败: %s %s", res.SubCode, res.SubMsg), nil)
	}
	return &ECreateNativeOrderResult{CodeURL: res.QrCode}, nil
}

// QueryOrder 调用 alipay.trade.query 查询订单当前状态。
func (g *EAlipayGateway) QueryOrder(ctx context.Context, orderNo string) (*EOrderQueryResult, error) {
	raw, err := g.execute(ctx, "alipay.trade.query", map[string]any{
		"out_trade_no": orderNo,
	}, "")
	if err != nil {
		return nil, err
	}
	var res struct {
		Code        string `json:"code"`
		SubCode     string `json:"sub_code"`
		SubMsg      string `json:"sub_msg"`
		OutTradeNo  string `json:"out_trade_no"`
		TradeNo     string `json:"trade_no"`
		TradeStatus string `json:"trade_status"`
		TotalAmount string `json:"total_amount"`
		SendPayDate string `json:"send_pay_date"`
	}
	if err := json.Unmarshal(raw, &res); err != nil {
		return nil, newChannelError("解析支付宝查单响应失败", err)
	}
	if res.Code != "10000" {
		// ACQ.TRADE_NOT_EXIST 代表用户尚未扫码创建交易，映射为 pending。
		if res.SubCode == "ACQ.TRADE_NOT_EXIST" {
			return &EOrderQueryResult{
				OrderNo: orderNo,
				Status:  OrderStatusPending,
				RawBody: string(raw),
			}, nil
		}
		return nil, newChannelError(fmt.Sprintf("支付宝查单失败: %s %s", res.SubCode, res.SubMsg), nil)
	}
	amountFen, err := parseYuanToFen(res.TotalAmount)
	if err != nil {
		return nil, newChannelError("支付宝查单金额格式无效", err)
	}
	return &EOrderQueryResult{
		OrderNo:        res.OutTradeNo,
		ChannelTradeNo: res.TradeNo,
		Status:         mapAlipayTradeStatus(res.TradeStatus),
		AmountFen:      amountFen,
		PaidAt:         parseAlipayTimePtr(res.SendPayDate),
		RawBody:        string(raw),
	}, nil
}

// CloseOrder 调用 alipay.trade.close 关闭未支付订单。
func (g *EAlipayGateway) CloseOrder(ctx context.Context, orderNo string) error {
	raw, err := g.execute(ctx, "alipay.trade.close", map[string]any{
		"out_trade_no": orderNo,
	}, "")
	if err != nil {
		return err
	}
	var res struct {
		Code    string `json:"code"`
		SubCode string `json:"sub_code"`
		SubMsg  string `json:"sub_msg"`
	}
	if err := json.Unmarshal(raw, &res); err != nil {
		return newChannelError("解析支付宝关单响应失败", err)
	}
	if res.Code != "10000" && res.SubCode != "ACQ.TRADE_NOT_EXIST" {
		return newChannelError(fmt.Sprintf("支付宝关单失败: %s %s", res.SubCode, res.SubMsg), nil)
	}
	return nil
}

// VerifyNotify 校验支付宝 form-urlencoded 异步通知的 RSA2 签名与 app_id，并提取标准回调结果。
func (g *EAlipayGateway) VerifyNotify(_ context.Context, _ http.Header, body []byte) (*EPaymentNotifyResult, error) {
	values, err := url.ParseQuery(string(body))
	if err != nil {
		return nil, newVerifyFailedError("解析支付宝通知表单失败", err)
	}
	if err := g.verifyFormSignature(values); err != nil {
		return nil, err
	}
	if appID := values.Get("app_id"); appID != g.cfg.AppID {
		return nil, newVerifyFailedError("支付宝通知 app_id 不匹配", nil)
	}
	outTradeNo := strings.TrimSpace(values.Get("out_trade_no"))
	if outTradeNo == "" {
		return nil, newVerifyFailedError("支付宝通知缺少 out_trade_no", nil)
	}
	amountFen, err := parseYuanToFen(values.Get("total_amount"))
	if err != nil {
		return nil, newVerifyFailedError("支付宝通知金额无效", err)
	}
	return &EPaymentNotifyResult{
		OrderNo:        outTradeNo,
		ChannelTradeNo: values.Get("trade_no"),
		Status:         mapAlipayTradeStatus(values.Get("trade_status")),
		AmountFen:      amountFen,
		PaidAt:         parseAlipayTimePtr(values.Get("gmt_payment")),
		RawBody:        string(body),
	}, nil
}

// CreateRefund 调用 alipay.trade.refund 发起同步退款（支付宝当面付退款通常同步返回 fund_change="Y"）。
func (g *EAlipayGateway) CreateRefund(ctx context.Context, req ECreateRefundRequest) (*ECreateRefundResult, error) {
	biz := map[string]any{
		"out_trade_no":   req.OrderNo,
		"out_request_no": req.RefundNo,
		"refund_amount":  formatFenToYuan(req.RefundAmountFen),
	}
	if req.Reason != "" {
		biz["refund_reason"] = req.Reason
	}
	raw, err := g.execute(ctx, "alipay.trade.refund", biz, "")
	if err != nil {
		return nil, err
	}
	var res struct {
		Code       string `json:"code"`
		SubCode    string `json:"sub_code"`
		SubMsg     string `json:"sub_msg"`
		TradeNo    string `json:"trade_no"`
		FundChange string `json:"fund_change"`
	}
	if err := json.Unmarshal(raw, &res); err != nil {
		return nil, newChannelError("解析支付宝退款响应失败", err)
	}
	if res.Code != "10000" {
		detail := fmt.Sprintf("支付宝退款失败: %s %s", res.SubCode, res.SubMsg)
		if isAlipayDefiniteBusinessReject(res.Code, res.SubCode) {
			return nil, newDefiniteChannelRejectError(detail, nil)
		}
		return nil, newChannelError(detail, nil)
	}
	status := RefundStatusPending
	if strings.EqualFold(res.FundChange, "Y") {
		status = RefundStatusSuccess
	}
	return &ECreateRefundResult{
		RefundNo:        req.RefundNo,
		ChannelRefundNo: res.TradeNo,
		Status:          status,
		RawBody:         string(raw),
	}, nil
}

// VerifyRefundNotify 校验支付宝退款相关异步通知（若商户开启退款异步通知）并提取 out_biz_no 与 refund_fee。
func (g *EAlipayGateway) VerifyRefundNotify(_ context.Context, _ http.Header, body []byte) (*ERefundNotifyResult, error) {
	values, err := url.ParseQuery(string(body))
	if err != nil {
		return nil, newVerifyFailedError("解析支付宝退款通知失败", err)
	}
	if err := g.verifyFormSignature(values); err != nil {
		return nil, err
	}
	if appID := values.Get("app_id"); appID != g.cfg.AppID {
		return nil, newVerifyFailedError("支付宝退款通知 app_id 不匹配", nil)
	}
	refundNo := strings.TrimSpace(values.Get("out_biz_no"))
	if refundNo == "" {
		return nil, newVerifyFailedError("支付宝退款通知缺少 out_biz_no", nil)
	}
	refundFen, err := parseYuanToFen(values.Get("refund_fee"))
	if err != nil {
		return nil, newVerifyFailedError("支付宝退款通知金额无效", err)
	}
	status := RefundStatusPending
	if values.Get("gmt_refund") != "" || values.Get("trade_status") == "TRADE_CLOSED" || refundFen > 0 {
		status = RefundStatusSuccess
	}
	return &ERefundNotifyResult{
		OrderNo:         values.Get("out_trade_no"),
		RefundNo:        refundNo,
		ChannelRefundNo: values.Get("trade_no"),
		RefundAmountFen: refundFen,
		Status:          status,
		RawBody:         string(body),
	}, nil
}

func (g *EAlipayGateway) execute(ctx context.Context, method string, bizContent map[string]any, notifyURL string) (json.RawMessage, error) {
	bizJSON, err := json.Marshal(bizContent)
	if err != nil {
		return nil, newChannelError("序列化支付宝请求失败", err)
	}
	params := url.Values{
		"app_id":      {g.cfg.AppID},
		"method":      {method},
		"format":      {"JSON"},
		"charset":     {"utf-8"},
		"sign_type":   {"RSA2"},
		"timestamp":   {g.now().In(shanghaiLoc).Format("2006-01-02 15:04:05")},
		"version":     {"1.0"},
		"biz_content": {string(bizJSON)},
	}
	if notifyURL != "" {
		params.Set("notify_url", notifyURL)
	}

	signContent := buildAlipaySignContent(params, false)
	digest := sha256.Sum256([]byte(signContent))
	sig, err := rsa.SignPKCS1v15(rand.Reader, g.appPrivKey, crypto.SHA256, digest[:])
	if err != nil {
		return nil, newChannelError("支付宝请求签名失败", err)
	}
	params.Set("sign", base64.StdEncoding.EncodeToString(sig))

	req, err := http.NewRequestWithContext(ctx, http.MethodPost, g.gatewayURL, strings.NewReader(params.Encode()))
	if err != nil {
		return nil, newChannelError("构造支付宝 HTTP 请求失败", err)
	}
	req.Header.Set("Content-Type", "application/x-www-form-urlencoded;charset=utf-8")

	resp, err := g.httpClient.Do(req)
	if err != nil {
		return nil, newChannelError("请求支付宝网关失败", err)
	}
	defer resp.Body.Close()

	body, err := io.ReadAll(io.LimitReader(resp.Body, alipayMaxRespBytes))
	if err != nil {
		return nil, newChannelError("读取支付宝响应失败", err)
	}
	if resp.StatusCode < 200 || resp.StatusCode >= 300 {
		detail := fmt.Sprintf("支付宝网关返回错误状态 %d", resp.StatusCode)
		if resp.StatusCode >= 400 && resp.StatusCode < 500 &&
			resp.StatusCode != http.StatusRequestTimeout &&
			resp.StatusCode != http.StatusTooManyRequests {
			return nil, newDefiniteChannelRejectError(detail, errors.New(string(body)))
		}
		return nil, newChannelError(detail, errors.New(string(body)))
	}

	respKey := strings.ReplaceAll(method, ".", "_") + "_response"
	var envelope map[string]json.RawMessage
	if err := json.Unmarshal(body, &envelope); err != nil {
		return nil, newChannelError("解析支付宝响应 JSON 失败", err)
	}
	node, ok := envelope[respKey]
	if !ok {
		return nil, newChannelError("支付宝响应缺少节点 "+respKey, nil)
	}
	if rawSign, hasSign := envelope["sign"]; hasSign && len(rawSign) > 0 {
		var sigStr string
		if err := json.Unmarshal(rawSign, &sigStr); err != nil || sigStr == "" {
			return nil, newVerifyFailedError("支付宝同步响应签名格式无效", err)
		}
		if err := verifyAlipayRSASignature(g.aliPubKey, string(node), sigStr); err != nil {
			return nil, newVerifyFailedError("支付宝同步响应验签失败", err)
		}
	}
	return node, nil
}

func (g *EAlipayGateway) verifyFormSignature(values url.Values) error {
	sig := strings.TrimSpace(values.Get("sign"))
	signType := strings.ToUpper(strings.TrimSpace(values.Get("sign_type")))
	if sig == "" || (signType != "" && signType != "RSA2") {
		return newVerifyFailedError("支付宝异步通知缺少有效 RSA2 签名", nil)
	}
	signContent := buildAlipaySignContent(values, true)
	if err := verifyAlipayRSASignature(g.aliPubKey, signContent, sig); err != nil {
		return newVerifyFailedError("支付宝异步通知 RSA2 验签失败", err)
	}
	return nil
}

// buildAlipaySignContent 按支付宝规范将非空参数按 ASCII 升序以 k=v& 拼接。
// excludeSignType 为 true 时同时排除 sign 与 sign_type（用于异步通知验签）；
// 为 false 时仅排除 sign（用于出站请求签名）。
func buildAlipaySignContent(values url.Values, excludeSignType bool) string {
	keys := make([]string, 0, len(values))
	for k := range values {
		if k == "sign" || (excludeSignType && k == "sign_type") {
			continue
		}
		if v := values.Get(k); v != "" {
			keys = append(keys, k)
		}
	}
	sort.Strings(keys)
	var b strings.Builder
	for i, k := range keys {
		if i > 0 {
			b.WriteByte('&')
		}
		b.WriteString(k)
		b.WriteByte('=')
		b.WriteString(values.Get(k))
	}
	return b.String()
}

func verifyAlipayRSASignature(pubKey *rsa.PublicKey, content, sigB64 string) error {
	sigBytes, err := base64.StdEncoding.DecodeString(sigB64)
	if err != nil {
		return err
	}
	digest := sha256.Sum256([]byte(content))
	return rsa.VerifyPKCS1v15(pubKey, crypto.SHA256, digest[:], sigBytes)
}

func mapAlipayTradeStatus(status string) string {
	switch strings.ToUpper(strings.TrimSpace(status)) {
	case "TRADE_SUCCESS", "TRADE_FINISHED":
		return OrderStatusSuccess
	case "TRADE_CLOSED":
		return OrderStatusClosed
	default:
		return OrderStatusPending
	}
}

// isAlipayDefiniteBusinessReject 判断支付宝同步响应是否属于确定性业务拒绝。
// code=="20000"（系统服务不可用）以及 ACQ.SYSTEM_ERROR / ISP.* / AOP.UNKNOW* 属于不确定错误，
// 不应直接回滚退款预占额度；其余明确携带业务 sub_code 的拒绝才可安全回滚。
func isAlipayDefiniteBusinessReject(code, subCode string) bool {
	c := strings.TrimSpace(code)
	sc := strings.ToUpper(strings.TrimSpace(subCode))
	if c == "20000" || sc == "" {
		return false
	}
	if sc == "ACQ.SYSTEM_ERROR" || strings.HasPrefix(sc, "ISP.") || strings.HasPrefix(sc, "AOP.UNKNOW") {
		return false
	}
	return true
}

func formatFenToYuan(fen int64) string {
	return fmt.Sprintf("%d.%02d", fen/100, fen%100)
}

func parseYuanToFen(raw string) (int64, error) {
	trimmed := strings.TrimSpace(raw)
	if !yuanAmountExpr.MatchString(trimmed) {
		return 0, fmt.Errorf("invalid yuan amount %q", raw)
	}
	yuanStr, fracStr, hasDot := strings.Cut(trimmed, ".")
	yuan, err := strconv.ParseInt(yuanStr, 10, 64)
	if err != nil {
		return 0, fmt.Errorf("yuan amount overflow %q: %w", raw, err)
	}
	var cents int64
	if hasDot {
		if len(fracStr) == 1 {
			fracStr += "0"
		}
		cents, err = strconv.ParseInt(fracStr, 10, 64)
		if err != nil {
			return 0, fmt.Errorf("invalid fractional amount %q: %w", raw, err)
		}
	}
	if yuan > MaxAmountFen/100 {
		return 0, fmt.Errorf("yuan amount exceeds max %d fen: %q", MaxAmountFen, raw)
	}
	total := yuan*100 + cents
	if total > MaxAmountFen {
		return 0, fmt.Errorf("yuan amount exceeds max %d fen: %q", MaxAmountFen, raw)
	}
	return total, nil
}

func parseAlipayTimePtr(raw string) *time.Time {
	trimmed := strings.TrimSpace(raw)
	if trimmed == "" {
		return nil
	}
	t, err := time.ParseInLocation("2006-01-02 15:04:05", trimmed, shanghaiLoc)
	if err != nil {
		return nil
	}
	utc := t.UTC()
	return &utc
}
