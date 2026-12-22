package notify

import (
	"bytes"
	"context"
	"crypto/sha256"
	"encoding/hex"
	"encoding/json"
	"errors"
	"io"
	"math"
	"net"
	"net/http"
	"sort"
	"strconv"
	"strings"
	"sync"
	"time"
)

const (
	defaultNotifyTimeout    = 10 * time.Second
	maxNotifyResponseBytes  = 64 * 1024
	defaultNotifyUserAgent  = "dwy-eapi-notify/1.0"
)

var errRedirectRejected = errors.New("redirect_rejected")

type targetSender interface {
	send(ctx context.Context, client *http.Client, body, title string, appearance ENotificationAppearance) ENotificationDelivery
	defaultAppearance() ENotificationAppearance
}

// ENotifierOptions 为 ENotifier 提供可选扩展参数（如自定义 HTTPClient 用于测试）。
type ENotifierOptions struct {
	// HTTPClient 可选；无论是否提供，都会拷贝并强制挂载拒绝重定向的 CheckRedirect 策略。
	HTTPClient *http.Client
	// AllowInsecureHTTPForTest 仅用于本地 httptest.Server 单元测试，生产必须保持 false。
	AllowInsecureHTTPForTest bool
}

// ENotifier 并发向多个已配置通知目标投递消息；不读环境变量、不隐式重试、不在错误中泄露 URL 或响应体。
type ENotifier struct {
	targetOrder  []string
	senders      map[string]targetSender
	fingerprints map[string]string
	locks        map[string]*sync.Mutex
	appearance   ENotificationAppearance
	httpClient   *http.Client
}

// NewNotifier 根据显式配置构造 ENotifier，初始化阶段校验全部目标 URL 与展示字段。
func NewNotifier(cfg ENotificationConfig, opts ...ENotifierOptions) (*ENotifier, error) {
	if err := cfg.Validate(); err != nil {
		return nil, err
	}
	var opt ENotifierOptions
	if len(opts) > 0 {
		opt = opts[0]
	}

	timeout := defaultNotifyTimeout
	if cfg.TimeoutSeconds > 0 {
		timeout = time.Duration(cfg.TimeoutSeconds * float64(time.Second))
	}
	client := buildSafeHTTPClient(opt.HTTPClient, timeout)

	names := make([]string, 0, len(cfg.Targets))
	for name := range cfg.Targets {
		names = append(names, name)
	}
	sort.Strings(names)

	senders := make(map[string]targetSender, len(names))
	fingerprints := make(map[string]string, len(names))
	locks := make(map[string]*sync.Mutex, len(names))

	for _, name := range names {
		rawURL := strings.TrimSpace(cfg.Targets[name])
		sender, err := parseTargetSender(rawURL, opt.AllowInsecureHTTPForTest)
		if err != nil {
			return nil, err
		}
		sum := sha256.Sum256([]byte(rawURL))
		senders[name] = sender
		fingerprints[name] = hex.EncodeToString(sum[:])
		locks[name] = &sync.Mutex{}
	}

	return &ENotifier{
		targetOrder:  names,
		senders:      senders,
		fingerprints: fingerprints,
		locks:        locks,
		appearance:   cfg.Appearance,
		httpClient:   client,
	}, nil
}

// Targets 返回已配置目标名称的只读副本。
func (n *ENotifier) Targets() []string {
	out := make([]string, len(n.targetOrder))
	copy(out, n.targetOrder)
	return out
}

// HasTarget 判断目标名是否存在。
func (n *ENotifier) HasTarget(name string) bool {
	_, ok := n.senders[name]
	return ok
}

// TargetFingerprint 返回指定目标 URL 的 SHA-256 hex 指纹，用于队列检测配置变更防错群。
func (n *ENotifier) TargetFingerprint(name string) (string, bool) {
	fp, ok := n.fingerprints[name]
	return fp, ok
}

// ESendOptions 控制单次发送的目标子集、标题及展示信息覆盖。
type ESendOptions struct {
	Title             string
	Targets           []string
	Appearance        *ENotificationAppearance
	DefaultAppearance *ENotificationAppearance
}

// Send 并发向目标发送通知，按请求目标顺序返回投递结果；每个目标由独立互斥锁串行化发送。
func (n *ENotifier) Send(ctx context.Context, body string, opts ...ESendOptions) (ENotificationResult, error) {
	if strings.TrimSpace(body) == "" {
		return ENotificationResult{}, errors.New("invalid_body")
	}
	var opt ESendOptions
	if len(opts) > 0 {
		opt = opts[0]
	}
	if opt.Appearance != nil {
		if err := opt.Appearance.Validate(); err != nil {
			return ENotificationResult{}, err
		}
	}
	if opt.DefaultAppearance != nil {
		if err := opt.DefaultAppearance.Validate(); err != nil {
			return ENotificationResult{}, err
		}
	}

	selected := n.targetOrder
	if opt.Targets != nil {
		if len(opt.Targets) == 0 {
			return ENotificationResult{}, errors.New("invalid_targets")
		}
		seen := make(map[string]struct{}, len(opt.Targets))
		for _, name := range opt.Targets {
			if _, ok := n.senders[name]; !ok {
				return ENotificationResult{}, errors.New("unknown_target")
			}
			if _, dup := seen[name]; dup {
				return ENotificationResult{}, errors.New("duplicate_target")
			}
			seen[name] = struct{}{}
		}
		selected = opt.Targets
	}

	appearances := make(map[string]ENotificationAppearance, len(selected))
	for _, name := range selected {
		urlDef := n.senders[name].defaultAppearance()
		merged := mergeAppearance(opt.DefaultAppearance, &urlDef, &n.appearance, opt.Appearance)
		if _, isDiscord := n.senders[name].(*discordSender); isDiscord {
			if merged.Username == nil {
				return ENotificationResult{}, errors.New("missing_username")
			}
		}
		if err := merged.Validate(); err != nil {
			return ENotificationResult{}, err
		}
		appearances[name] = merged
	}

	deliveries := make([]ENotificationDelivery, len(selected))
	var wg sync.WaitGroup
	for i, name := range selected {
		wg.Add(1)
		go func(idx int, targetName string) {
			defer wg.Done()
			mu := n.locks[targetName]
			mu.Lock()
			defer mu.Unlock()
			d := n.senders[targetName].send(ctx, n.httpClient, body, opt.Title, appearances[targetName])
			d.Target = targetName
			deliveries[idx] = d
		}(i, name)
	}
	wg.Wait()
	return ENotificationResult{Deliveries: deliveries}, nil
}

func buildSafeHTTPClient(base *http.Client, timeout time.Duration) *http.Client {
	var client http.Client
	if base != nil {
		client = *base
	}
	if client.Timeout <= 0 {
		client.Timeout = timeout
	}
	// 禁止任何 HTTP 重定向，防止 webhook 凭据随跳转泄露或被 SSRF 引导至内网地址。
	client.CheckRedirect = func(*http.Request, []*http.Request) error {
		return errRedirectRejected
	}
	return &client
}

func parseTargetSender(rawURL string, allowInsecureHTTP bool) (targetSender, error) {
	if sender, ok, err := tryParseDiscordSender(rawURL, allowInsecureHTTP); ok || err != nil {
		return sender, err
	}
	if sender, ok, err := tryParseWeComSender(rawURL, allowInsecureHTTP); ok || err != nil {
		return sender, err
	}
	return nil, errors.New("invalid_target")
}

func postJSONSafe(ctx context.Context, client *http.Client, endpoint string, payload any) ([]byte, *ENotificationDelivery) {
	raw, err := json.Marshal(payload)
	if err != nil {
		return nil, &ENotificationDelivery{Success: false, ErrorCode: "provider_error", Permanent: true}
	}
	req, err := http.NewRequestWithContext(ctx, http.MethodPost, endpoint, bytes.NewReader(raw))
	if err != nil {
		return nil, &ENotificationDelivery{Success: false, ErrorCode: "provider_error", Permanent: true}
	}
	req.Header.Set("Content-Type", "application/json")
	req.Header.Set("User-Agent", defaultNotifyUserAgent)

	resp, err := client.Do(req)
	if err != nil {
		if errors.Is(err, errRedirectRejected) {
			return nil, &ENotificationDelivery{Success: false, ErrorCode: "redirect_rejected", Permanent: true}
		}
		if errors.Is(err, context.DeadlineExceeded) {
			return nil, &ENotificationDelivery{Success: false, ErrorCode: "timeout"}
		}
		var netErr net.Error
		if errors.As(err, &netErr) && netErr.Timeout() {
			return nil, &ENotificationDelivery{Success: false, ErrorCode: "timeout"}
		}
		return nil, &ENotificationDelivery{Success: false, ErrorCode: "network_error"}
	}
	defer func() { _ = resp.Body.Close() }()

	respBody, _ := io.ReadAll(io.LimitReader(resp.Body, maxNotifyResponseBytes))

	if resp.StatusCode == http.StatusTooManyRequests {
		ra := parseRetryAfter(resp.Header.Get("Retry-After"), respBody)
		return nil, &ENotificationDelivery{Success: false, ErrorCode: "rate_limited", RetryAfter: ra}
	}
	if resp.StatusCode >= 300 && resp.StatusCode < 400 {
		return nil, &ENotificationDelivery{Success: false, ErrorCode: "redirect_rejected", Permanent: true}
	}
	if resp.StatusCode < 200 || resp.StatusCode >= 300 {
		permanent := resp.StatusCode >= 400 && resp.StatusCode < 500 && resp.StatusCode != http.StatusRequestTimeout
		return nil, &ENotificationDelivery{Success: false, ErrorCode: "http_error", Permanent: permanent}
	}
	return respBody, nil
}

func parseRetryAfter(headerVal string, body []byte) *float64 {
	var parsed map[string]any
	if len(body) > 0 && json.Unmarshal(body, &parsed) == nil {
		if v, ok := parsed["retry_after"]; ok {
			if sec, ok := toFiniteNonNegativeFloat(v); ok {
				return &sec
			}
		}
	}
	if headerVal != "" {
		if sec, err := strconv.ParseFloat(strings.TrimSpace(headerVal), 64); err == nil && !math.IsNaN(sec) && !math.IsInf(sec, 0) && sec >= 0 {
			return &sec
		}
	}
	return nil
}

func toFiniteNonNegativeFloat(v any) (float64, bool) {
	switch n := v.(type) {
	case float64:
		if !math.IsNaN(n) && !math.IsInf(n, 0) && n >= 0 {
			return n, true
		}
	case string:
		if sec, err := strconv.ParseFloat(strings.TrimSpace(n), 64); err == nil && !math.IsNaN(sec) && !math.IsInf(sec, 0) && sec >= 0 {
			return sec, true
		}
	}
	return 0, false
}
