package notify

import (
	"crypto/hmac"
	"crypto/sha256"
	"encoding/base64"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"net/http"
	"strconv"
	"strings"
	"time"

	"github.com/gin-gonic/gin"
)

const (
	resendMaxBodyBytes          = 64 * 1024
	defaultResendToleranceSec   = 300
	defaultResendWebhookPath    = "/webhooks/resend"
	defaultResendWebhookScope   = "resend"
	defaultResendWebhookName    = "Resend"
)

var resendEventLabels = map[string]string{
	"email.received":         "收到新邮件",
	"email.sent":             "邮件已发送",
	"email.delivered":        "邮件已送达",
	"email.failed":           "邮件发送失败",
	"email.bounced":          "邮件退信",
	"email.complained":       "邮件被标记为垃圾邮件",
	"email.delivery_delayed": "邮件投递延迟",
	"email.suppressed":       "邮件被抑制发送",
	"email.opened":           "邮件被打开",
	"email.clicked":          "邮件链接被点击",
}

// EResendWebhookConfig 配置 Resend Webhook 验签密钥、路由路径与事件白名单。
type EResendWebhookConfig struct {
	Secret           string
	Name             string
	Scope            string
	Path             string
	Events           []string
	ToleranceSeconds int64
	Clock            func() time.Time
}

func (c EResendWebhookConfig) validateAndDecode() (EResendWebhookConfig, []byte, map[string]struct{}, error) {
	out := c
	if out.Name == "" {
		out.Name = defaultResendWebhookName
	}
	if out.Scope == "" {
		out.Scope = defaultResendWebhookScope
	}
	if out.Path == "" {
		out.Path = defaultResendWebhookPath
	}
	if out.ToleranceSeconds <= 0 {
		out.ToleranceSeconds = defaultResendToleranceSec
	}
	if out.Clock == nil {
		out.Clock = time.Now
	}

	if !strings.HasPrefix(out.Secret, "whsec_") {
		return out, nil, nil, errors.New("resend webhook requires a whsec_ signing secret")
	}
	secretBytes, err := base64.StdEncoding.DecodeString(strings.TrimPrefix(out.Secret, "whsec_"))
	if err != nil || len(secretBytes) < 16 {
		return out, nil, nil, errors.New("resend webhook requires a valid signing secret")
	}

	var allowed map[string]struct{}
	if out.Events != nil {
		allowed = make(map[string]struct{}, len(out.Events))
		for _, ev := range out.Events {
			allowed[ev] = struct{}{}
		}
	} else {
		allowed = make(map[string]struct{}, len(resendEventLabels))
		for ev := range resendEventLabels {
			allowed[ev] = struct{}{}
		}
	}
	return out, secretBytes, allowed, nil
}

// RegisterResendWebhook 在 router 上注册 Resend Webhook 接收端点。
// 执行 64KiB 请求体上限（413）、Svix HMAC-SHA256 签名与防重放时间窗口校验（401）、
// 事件白名单过滤与 sink 投递（sink 返回错误时回 502 促使上游重试）。
func RegisterResendWebhook(router gin.IRoutes, cfg EResendWebhookConfig, sink EventSink) error {
	if sink == nil {
		return errors.New("notify: resend webhook sink must not be nil")
	}
	norm, secretBytes, allowedEvents, err := cfg.validateAndDecode()
	if err != nil {
		return err
	}

	router.POST(norm.Path, func(c *gin.Context) {
		raw, tooLarge, err := readBoundedBody(c.Request.Body, resendMaxBodyBytes)
		if tooLarge {
			c.JSON(http.StatusRequestEntityTooLarge, gin.H{"detail": "Webhook payload is too large"})
			return
		}
		if err != nil {
			c.JSON(http.StatusBadRequest, gin.H{"detail": "Invalid request body"})
			return
		}

		svixID := c.GetHeader("svix-id")
		svixTS := c.GetHeader("svix-timestamp")
		svixSig := c.GetHeader("svix-signature")
		if err := verifySvixSignature(secretBytes, svixID, svixTS, svixSig, raw, norm.ToleranceSeconds, norm.Clock()); err != nil {
			c.JSON(http.StatusUnauthorized, gin.H{"detail": "Invalid webhook signature"})
			return
		}

		var payload struct {
			Type string         `json:"type"`
			Data map[string]any `json:"data"`
		}
		if err := json.Unmarshal(raw, &payload); err != nil || payload.Type == "" {
			c.JSON(http.StatusBadRequest, gin.H{"detail": "Invalid webhook event"})
			return
		}

		if _, ok := allowedEvents[payload.Type]; !ok {
			c.JSON(http.StatusOK, gin.H{"received": true, "ignored": true})
			return
		}

		emailID, _ := payload.Data["email_id"].(string)
		if emailID == "" {
			c.JSON(http.StatusBadRequest, gin.H{"detail": "Invalid email event"})
			return
		}
		if len(emailID) > 128 {
			emailID = emailID[:128]
		}

		label := resendEventLabels[payload.Type]
		if label == "" {
			label = payload.Type
		}
		content := strings.Join([]string{
			fmt.Sprintf("%s · %s", norm.Name, label),
			"事件：" + payload.Type,
			"邮件编号：" + emailID,
			"通知编号：" + svixID,
		}, "\n")

		event := ENotificationEvent{
			Source:    "resend",
			Scope:     norm.Scope,
			EventID:   svixID,
			EventType: payload.Type,
			Content:   content,
			Data:      map[string]any{"email_id": emailID},
		}
		accepted, err := sink(c.Request.Context(), event)
		if err != nil {
			c.JSON(http.StatusBadGateway, gin.H{"detail": "Notification delivery failed"})
			return
		}
		c.JSON(http.StatusOK, gin.H{"received": true, "duplicate": !accepted})
	})
	return nil
}

func verifySvixSignature(secret []byte, svixID, svixTimestamp, svixSignature string, body []byte, toleranceSec int64, now time.Time) error {
	if svixID == "" || len(svixID) > 256 || svixTimestamp == "" || svixSignature == "" {
		return errors.New("missing svix headers")
	}
	ts, err := strconv.ParseInt(svixTimestamp, 10, 64)
	if err != nil {
		return errors.New("invalid svix timestamp")
	}
	diff := now.Unix() - ts
	if diff < -toleranceSec || diff > toleranceSec {
		return errors.New("svix timestamp outside tolerance")
	}

	mac := hmac.New(sha256.New, secret)
	mac.Write([]byte(svixID))
	mac.Write([]byte("."))
	mac.Write([]byte(svixTimestamp))
	mac.Write([]byte("."))
	mac.Write(body)
	expected := mac.Sum(nil)

	for _, entry := range strings.Fields(svixSignature) {
		version, sigB64, ok := strings.Cut(entry, ",")
		if !ok || version != "v1" || sigB64 == "" {
			continue
		}
		sigBytes, err := base64.StdEncoding.DecodeString(sigB64)
		if err != nil {
			continue
		}
		if hmac.Equal(sigBytes, expected) {
			return nil
		}
	}
	return errors.New("svix signature mismatch")
}

func readBoundedBody(r io.Reader, maxBytes int64) ([]byte, bool, error) {
	if r == nil {
		return nil, false, nil
	}
	raw, err := io.ReadAll(io.LimitReader(r, maxBytes+1))
	if err != nil {
		return nil, false, err
	}
	if int64(len(raw)) > maxBytes {
		return nil, true, nil
	}
	return raw, false, nil
}
