package emailprovider_test

import (
	"context"
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"net/mail"
	"strings"
	"sync"
	"sync/atomic"
	"testing"

	"github.com/alicebob/miniredis/v2"
	"github.com/redis/go-redis/v9"

	"github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/email"
	"github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/emailprovider"
	eapierrors "github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/errors"
)

type capturedResendPayload struct {
	From    string   `json:"from"`
	To      []string `json:"to"`
	Subject string   `json:"subject"`
	HTML    string   `json:"html"`
	Text    string   `json:"text"`
}

func startFakeResendServer(t *testing.T, statusCode int) (*httptest.Server, *[]capturedResendPayload, *sync.Mutex) {
	t.Helper()
	var mu sync.Mutex
	var captured []capturedResendPayload
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.URL.Path != "/emails" || r.Method != http.MethodPost {
			w.WriteHeader(http.StatusNotFound)
			return
		}
		var payload capturedResendPayload
		_ = json.NewDecoder(r.Body).Decode(&payload)
		mu.Lock()
		captured = append(captured, payload)
		mu.Unlock()

		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(statusCode)
		if statusCode >= 200 && statusCode < 300 {
			_, _ = w.Write([]byte(`{"id":"msg_test_123"}`))
		} else {
			_, _ = w.Write([]byte(`{"statusCode":500,"message":"upstream failed"}`))
		}
	}))
	t.Cleanup(srv.Close)
	return srv, &captured, &mu
}

func TestResendSendVerifyLockAndUnlock(t *testing.T) {
	ctx := context.Background()
	mr := miniredis.RunT(t)
	rdb := redis.NewClient(&redis.Options{Addr: mr.Addr()})
	t.Cleanup(func() { _ = rdb.Close() })

	srv, captured, mu := startFakeResendServer(t, http.StatusOK)

	settings := emailprovider.DefaultEmailSettings()
	settings.BrandName = `Acme <script>"&`
	settings.BrandTagline = "中文副标题<b>"
	settings.BrandTaglineEN = "English Tagline"
	settings.BrandSlogan = "中文页脚"
	settings.BrandSloganEN = "English Slogan"
	settings.BrandURL = "https://example.com"
	settings.SupportEmail = "support@example.com"
	settings.Redis = rdb
	settings.Resend = emailprovider.EResendConfig{
		APIKey:     "re_test_key",
		FromEmail:  "no-reply@example.com",
		BaseURL:    srv.URL,
		HTTPClient: srv.Client(),
	}

	p, err := emailprovider.NewEmailProvider(settings)
	if err != nil {
		t.Fatalf("new email provider: %v", err)
	}

	// SendCode with Gmail alias -> canonicalized key
	ok, err := p.SendCode(ctx, "Alice.Smith+tag@googlemail.com", "zh")
	if err != nil || !ok {
		t.Fatalf("send code failed: ok=%v err=%v", ok, err)
	}

	codeKey := "dwyeapi:email:code:alicesmith@gmail.com"
	code, err := mr.Get(codeKey)
	if err != nil || len(code) != 6 {
		t.Fatalf("expected 6-digit code in redis under %s, got %q err=%v", codeKey, code, err)
	}

	// Check HTML escaping and Chinese template
	mu.Lock()
	if len(*captured) != 1 {
		mu.Unlock()
		t.Fatalf("expected 1 sent email, got %d", len(*captured))
	}
	sent := (*captured)[0]
	mu.Unlock()
	if sent.Subject != emailprovider.DefaultSubjectZH {
		t.Fatalf("expected zh subject, got %q", sent.Subject)
	}
	if strings.Contains(sent.HTML, "<script>") || !strings.Contains(sent.HTML, "&lt;script&gt;") {
		t.Fatalf("expected HTML escaping for brand name")
	}
	if !strings.Contains(sent.HTML, code) || !strings.Contains(sent.Text, code) {
		t.Fatalf("expected code in both html and text")
	}

	// Wrong attempts up to maxAttempts=2 -> locks code and deletes code key while keeping :attempts
	matched, err := p.VerifyCode(ctx, "alicesmith@gmail.com", "000000", 2)
	if err != nil || matched {
		t.Fatalf("attempt 1 expected false/nil, got %v/%v", matched, err)
	}
	matched, err = p.VerifyCode(ctx, "alicesmith@gmail.com", "000001", 2)
	if err != nil || matched {
		t.Fatalf("attempt 2 expected false/nil, got %v/%v", matched, err)
	}
	if mr.Exists(codeKey) {
		t.Fatal("expected code key deleted after reaching maxAttempts")
	}
	if !mr.Exists(codeKey + ":attempts") {
		t.Fatal("expected attempts key kept until original TTL")
	}

	// Next attempt returns 422 CODE_LOCKED
	_, err = p.VerifyCode(ctx, "alicesmith@gmail.com", code, 2)
	e, isE := eapierrors.As(err)
	if !isE || e.HTTPStatus != http.StatusUnprocessableEntity || e.Code != emailprovider.CodeCodeLocked {
		t.Fatalf("expected 422 CODE_LOCKED, got %v", err)
	}

	// Resend unlocks (:attempts deleted) and verifies once
	ok, err = p.SendCode(ctx, "alicesmith@gmail.com", "en")
	if err != nil || !ok {
		t.Fatalf("resend failed: ok=%v err=%v", ok, err)
	}
	if mr.Exists(codeKey + ":attempts") {
		t.Fatal("expected attempts key cleared on resend")
	}
	newCode, _ := mr.Get(codeKey)
	matched, err = p.VerifyCode(ctx, "ALICE.SMITH@gmail.com", newCode, 2)
	if err != nil || !matched {
		t.Fatalf("expected verify success, got %v/%v", matched, err)
	}
	// One-time consumption
	matched, err = p.VerifyCode(ctx, "alicesmith@gmail.com", newCode, 2)
	if err != nil || matched {
		t.Fatalf("expected second verify to return false/nil, got %v/%v", matched, err)
	}

	// Check SendNotice & SendVerificationCode
	rp := p.(*emailprovider.EResendEmailProvider)
	ok, err = rp.SendNotice(ctx, "alicesmith@gmail.com", "Notice", "Hello")
	if err != nil || !ok {
		t.Fatalf("send notice failed: ok=%v err=%v", ok, err)
	}
	ok, err = rp.SendVerificationCode(ctx, "alicesmith@gmail.com", "654321", "")
	if err != nil || !ok {
		t.Fatalf("send verification code failed: ok=%v err=%v", ok, err)
	}
}

func TestVerifyCodeConcurrencyOnlyOneSucceeds(t *testing.T) {
	ctx := context.Background()
	mr := miniredis.RunT(t)
	rdb := redis.NewClient(&redis.Options{Addr: mr.Addr()})
	t.Cleanup(func() { _ = rdb.Close() })

	srv, _, _ := startFakeResendServer(t, http.StatusOK)
	settings := emailprovider.DefaultEmailSettings()
	settings.Redis = rdb
	settings.Resend = emailprovider.EResendConfig{
		APIKey:     "re_test",
		FromEmail:  "no-reply@example.com",
		BaseURL:    srv.URL,
		HTTPClient: srv.Client(),
	}
	p, err := emailprovider.NewResendEmailProvider(settings)
	if err != nil {
		t.Fatalf("new provider: %v", err)
	}

	if ok, err := p.SendCode(ctx, "user@qq.com", "en"); err != nil || !ok {
		t.Fatalf("send code: %v %v", ok, err)
	}
	code, _ := mr.Get("dwyeapi:email:code:user@qq.com")

	var wins atomic.Int32
	var wg sync.WaitGroup
	for range 10 {
		wg.Add(1)
		go func() {
			defer wg.Done()
			ok, err := p.VerifyCode(ctx, "user@qq.com", code, 5)
			if err == nil && ok {
				wins.Add(1)
			}
		}()
	}
	wg.Wait()
	if wins.Load() != 1 {
		t.Fatalf("expected exactly 1 concurrent verification win, got %d", wins.Load())
	}
}

func TestDomainRejectionAndUpstreamFailureNoRedisWrite(t *testing.T) {
	ctx := context.Background()
	mr := miniredis.RunT(t)
	rdb := redis.NewClient(&redis.Options{Addr: mr.Addr()})
	t.Cleanup(func() { _ = rdb.Close() })

	srv, _, _ := startFakeResendServer(t, http.StatusInternalServerError)
	settings := emailprovider.DefaultEmailSettings()
	settings.Redis = rdb
	settings.Resend = emailprovider.EResendConfig{
		APIKey:     "re_test",
		FromEmail:  "no-reply@example.com",
		BaseURL:    srv.URL,
		HTTPClient: srv.Client(),
	}
	p, err := emailprovider.NewResendEmailProvider(settings)
	if err != nil {
		t.Fatalf("new provider: %v", err)
	}

	// Disallowed domain -> 422 EMAIL_DOMAIN_NOT_ALLOWED
	_, err = p.SendCode(ctx, "user@disposable-temp-mail.xyz", "en")
	e, ok := eapierrors.As(err)
	if !ok || e.HTTPStatus != http.StatusUnprocessableEntity || e.Code != email.CodeEmailDomainNotAllowed {
		t.Fatalf("expected 422 EMAIL_DOMAIN_NOT_ALLOWED, got %v", err)
	}

	// Allowed domain but upstream fails -> returns false, nil and does NOT write Redis
	sent, err := p.SendCode(ctx, "user@163.com", "zh")
	if err != nil || sent {
		t.Fatalf("expected false/nil on upstream failure, got %v/%v", sent, err)
	}
	if mr.Exists("dwyeapi:email:code:user@163.com") {
		t.Fatal("expected no redis key written when email delivery fails")
	}
}

func TestProviderRegistry(t *testing.T) {
	if err := emailprovider.RegisterProvider("resend", func(emailprovider.EEmailSettings) (emailprovider.EmailProvider, error) {
		return nil, nil
	}); err == nil {
		t.Fatal("expected error when overwriting builtin resend provider")
	}

	if err := emailprovider.RegisterProvider("custom_noop", func(s emailprovider.EEmailSettings) (emailprovider.EmailProvider, error) {
		return emailprovider.NewEmailProviderBase(s, func(context.Context, string, string, string) (bool, error) {
			return true, nil
		})
	}); err != nil {
		t.Fatalf("register custom provider: %v", err)
	}

	cfg := emailprovider.DefaultEmailSettings()
	cfg.Provider = "custom_noop"
	p, err := emailprovider.NewEmailProvider(cfg)
	if err != nil || p == nil {
		t.Fatalf("expected custom provider instance, got %v %v", p, err)
	}
}

func TestVerifyCodeExpiredKeyAttemptsThreshold(t *testing.T) {
	ctx := context.Background()
	mr := miniredis.RunT(t)
	rdb := redis.NewClient(&redis.Options{Addr: mr.Addr()})
	t.Cleanup(func() { _ = rdb.Close() })

	cfg := emailprovider.DefaultEmailSettings()
	cfg.Redis = rdb
	base, err := emailprovider.NewEmailProviderBase(cfg, func(context.Context, string, string, string) (bool, error) {
		return true, nil
	})
	if err != nil {
		t.Fatalf("NewEmailProviderBase: %v", err)
	}

	attemptsKey := "dwyeapi:email:code:user@qq.com:attempts"

	// 1. 验证码 key 已过期（不存在），但 attempts=1 (<5) -> 返回 (false, nil)，不误锁
	_ = mr.Set(attemptsKey, "1")
	matched, err := base.VerifyCode(ctx, "user@qq.com", "123456", 5)
	if err != nil || matched {
		t.Fatalf("expected (false, nil) when attempts < maxAttempts, got (%v, %v)", matched, err)
	}

	// 2. 验证码 key 不存在且 attempts=5 (>=5) -> 返回 422 CODE_LOCKED
	_ = mr.Set(attemptsKey, "5")
	_, err = base.VerifyCode(ctx, "user@qq.com", "123456", 5)
	e, ok := eapierrors.As(err)
	if !ok || e.HTTPStatus != http.StatusUnprocessableEntity || e.Code != emailprovider.CodeCodeLocked {
		t.Fatalf("expected 422 CODE_LOCKED when attempts >= maxAttempts, got %v", err)
	}
}

func TestRenderCodeHTMLRejectsUnsafeBrandURL(t *testing.T) {
	for _, badURL := range []string{
		"javascript:alert(1)",
		"JavaScript:alert(1)",
		"data:text/html,<script>alert(1)</script>",
		"https://",
		"/relative/path",
	} {
		cfg := emailprovider.DefaultEmailSettings()
		cfg.BrandURL = badURL
		base, err := emailprovider.NewEmailProviderBase(cfg, func(context.Context, string, string, string) (bool, error) {
			return true, nil
		})
		if err != nil {
			t.Fatalf("NewEmailProviderBase(%q): %v", badURL, err)
		}
		rendered := base.RenderCodeHTML("123456", "en")
		if strings.Contains(rendered, "<a href=") {
			t.Fatalf("unsafe BrandURL %q should not render <a> tag, got:\n%s", badURL, rendered)
		}
	}

	cfg := emailprovider.DefaultEmailSettings()
	cfg.BrandURL = "https://example.com/app"
	base, err := emailprovider.NewEmailProviderBase(cfg, func(context.Context, string, string, string) (bool, error) {
		return true, nil
	})
	if err != nil {
		t.Fatalf("NewEmailProviderBase valid url: %v", err)
	}
	rendered := base.RenderCodeHTML("123456", "en")
	if !strings.Contains(rendered, `<a href="https://example.com/app"`) {
		t.Fatalf("valid https BrandURL should render <a> tag")
	}
}

func TestResendFromHeaderEncodingAndHeaderInjectionRejection(t *testing.T) {
	ctx := context.Background()
	srv, captured, mu := startFakeResendServer(t, http.StatusOK)

	// 1. 含特殊字符的 BrandName 生成合法 RFC 5322 From 头
	cfg := emailprovider.DefaultEmailSettings()
	cfg.BrandName = `Acme, "Dev" <team>`
	cfg.Resend = emailprovider.EResendConfig{
		APIKey:     "re_test",
		FromEmail:  "no-reply@example.com",
		BaseURL:    srv.URL,
		HTTPClient: srv.Client(),
	}
	p, err := emailprovider.NewResendEmailProvider(cfg)
	if err != nil {
		t.Fatalf("NewResendEmailProvider: %v", err)
	}
	ok, err := p.SendNotice(ctx, "user@qq.com", "Hi", "Body")
	if err != nil || !ok {
		t.Fatalf("SendNotice failed: ok=%v err=%v", ok, err)
	}
	mu.Lock()
	sentFrom := (*captured)[0].From
	mu.Unlock()

	addr, err := mail.ParseAddress(sentFrom)
	if err != nil {
		t.Fatalf("From header %q is not valid RFC 5322: %v", sentFrom, err)
	}
	if addr.Address != "no-reply@example.com" || addr.Name != `Acme, "Dev" <team>` {
		t.Fatalf("unexpected parsed From address: %+v (raw=%q)", addr, sentFrom)
	}

	// 2. 含 CR/LF 的 BrandName 或 FromEmail 构造时被拒绝
	for _, tc := range []struct {
		name      string
		brandName string
		fromEmail string
	}{
		{"brandName LF", "Acme\nBcc: evil@example.com", "no-reply@example.com"},
		{"brandName CR", "Acme\rBcc: evil@example.com", "no-reply@example.com"},
		{"fromEmail LF", "Acme", "no-reply@example.com\nBcc: evil@example.com"},
		{"fromEmail CR", "Acme", "no-reply@example.com\r"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			bad := emailprovider.DefaultEmailSettings()
			bad.BrandName = tc.brandName
			bad.Resend = emailprovider.EResendConfig{
				APIKey:    "re_test",
				FromEmail: tc.fromEmail,
			}
			if _, err := emailprovider.NewResendEmailProvider(bad); err == nil {
				t.Fatalf("expected error for %s", tc.name)
			}
			if _, err := emailprovider.NewEmailProviderBase(bad, func(context.Context, string, string, string) (bool, error) {
				return true, nil
			}); err == nil {
				t.Fatalf("expected base error for %s", tc.name)
			}
		})
	}
}
