package notify

import (
	"context"
	"errors"
	"fmt"
	"math"
	"net/url"
	"strings"
	"unicode/utf8"
)

// ENotificationAppearance 定义通知发送者展示信息（发送者名称与可选头像）。
// Username 长度 1..80 且禁止控制字符；AvatarURL 若设置必须为无 userinfo 的 HTTPS 地址。
type ENotificationAppearance struct {
	Username  *string `json:"username,omitempty"`
	AvatarURL *string `json:"avatar_url,omitempty"`
}

// Validate 校验展示字段合法性，错误不回显原始输入。
func (a ENotificationAppearance) Validate() error {
	if a.Username != nil {
		u := *a.Username
		if len(u) < 1 || len(u) > 80 || strings.TrimSpace(u) == "" || hasControlChar(u) {
			return errors.New("invalid_username")
		}
	}
	if a.AvatarURL != nil {
		raw := *a.AvatarURL
		if len(raw) < 1 || len(raw) > 2048 || hasControlChar(raw) {
			return errors.New("invalid_avatar_url")
		}
		parsed, err := url.Parse(raw)
		if err != nil || parsed.Scheme != "https" || parsed.Host == "" || parsed.User != nil {
			return errors.New("invalid_avatar_url")
		}
	}
	return nil
}

// StringPtr 辅助构造字符串指针，便于声明可选展示字段。
func StringPtr(v string) *string {
	return &v
}

// ENotificationConfig 定义多目标通知器配置；Target URL 可能包含凭据，禁止写入日志或错误。
type ENotificationConfig struct {
	Targets        map[string]string
	TimeoutSeconds float64
	Appearance     ENotificationAppearance
}

// Validate 校验目标映射、超时区间 (0, 30] 与展示配置。
func (c ENotificationConfig) Validate() error {
	if len(c.Targets) == 0 {
		return errors.New("empty_target")
	}
	for name, rawURL := range c.Targets {
		if strings.TrimSpace(name) == "" || strings.TrimSpace(rawURL) == "" {
			return errors.New("empty_target")
		}
	}
	if c.TimeoutSeconds != 0 {
		if math.IsNaN(c.TimeoutSeconds) || math.IsInf(c.TimeoutSeconds, 0) || c.TimeoutSeconds <= 0 || c.TimeoutSeconds > 30 {
			return errors.New("invalid_timeout")
		}
	}
	return c.Appearance.Validate()
}

// ENotificationDelivery 描述单个命名目标的发送结果；ErrorCode 始终为固定安全码，不携带第三方响应正文或 URL。
type ENotificationDelivery struct {
	Target     string   `json:"target"`
	Success    bool     `json:"success"`
	MessageID  string   `json:"message_id,omitempty"`
	ErrorCode  string   `json:"error_code,omitempty"`
	RetryAfter *float64 `json:"retry_after,omitempty"`
	Permanent  bool     `json:"permanent,omitempty"`
}

// ENotificationResult 汇总一次多目标发送的结果，按请求目标顺序排列。
type ENotificationResult struct {
	Deliveries []ENotificationDelivery
}

// Success 当且仅当存在投递记录且全部成功时返回 true。
func (r ENotificationResult) Success() bool {
	if len(r.Deliveries) == 0 {
		return false
	}
	for _, d := range r.Deliveries {
		if !d.Success {
			return false
		}
	}
	return true
}

// Succeeded 返回发送成功的目标名列表。
func (r ENotificationResult) Succeeded() []string {
	out := make([]string, 0, len(r.Deliveries))
	for _, d := range r.Deliveries {
		if d.Success {
			out = append(out, d.Target)
		}
	}
	return out
}

// Failed 返回发送失败的目标名列表，可直接作为重试目标传入。
func (r ENotificationResult) Failed() []string {
	out := make([]string, 0, len(r.Deliveries))
	for _, d := range r.Deliveries {
		if !d.Success {
			out = append(out, d.Target)
		}
	}
	return out
}

// ENotificationEvent 是跨来源的已验证通知事件，仅包含安全元数据。
type ENotificationEvent struct {
	Source     string
	Scope      string
	EventID    string
	EventType  string
	Content    string
	Data       map[string]any
	Appearance *ENotificationAppearance
}

// EventSink 是事件消费回调：返回 (true, nil) 表示本次新接收，(false, nil) 表示已确认重复；
// 返回非 nil error 将阻止 HTTP 成功确认并触发上游重试。
type EventSink func(ctx context.Context, event ENotificationEvent) (bool, error)

// EDeliveryError 表示发送或投递层的安全错误，只保留固定错误码与限流/永久失败标记。
type EDeliveryError struct {
	Code       string
	RetryAfter *float64
	Permanent  bool
}

func (e *EDeliveryError) Error() string {
	if e.Code == "" {
		return "notification_delivery_error"
	}
	return e.Code
}

// NewDeliveryErrorFromResult 根据失败的 ENotificationDelivery 构造 EDeliveryError。
func NewDeliveryErrorFromResult(d ENotificationDelivery) *EDeliveryError {
	code := d.ErrorCode
	if code == "" {
		code = "notification_delivery_error"
	}
	return &EDeliveryError{
		Code:       code,
		RetryAfter: d.RetryAfter,
		Permanent:  d.Permanent,
	}
}

func hasControlChar(s string) bool {
	if !utf8.ValidString(s) {
		return true
	}
	for _, r := range s {
		if r < 32 || r == 127 {
			return true
		}
	}
	return false
}

func mergeAppearance(layers ...*ENotificationAppearance) ENotificationAppearance {
	var out ENotificationAppearance
	for _, layer := range layers {
		if layer == nil {
			continue
		}
		if layer.Username != nil {
			v := *layer.Username
			out.Username = &v
		}
		if layer.AvatarURL != nil {
			v := *layer.AvatarURL
			out.AvatarURL = &v
		}
	}
	return out
}

func validateNonEmptyBounded(value string, maxLen int, code string) error {
	if len(value) < 1 || len(value) > maxLen || strings.TrimSpace(value) == "" {
		return fmt.Errorf("%s", code)
	}
	return nil
}
