package admin

import (
	"bytes"
	"crypto/tls"
	"encoding/json"
	"fmt"
	"net/http"
	"net/http/httptest"
	"strings"
	"sync"
	"testing"
	"time"

	"github.com/gin-gonic/gin"

	eapierrors "github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/errors"
	"github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/security"
)

func TestAdminAuth_UnconfiguredFailClosed(t *testing.T) {
	a, err := NewAdminAuth(EAdminAuthConfig{})
	if err != nil {
		t.Fatalf("NewAdminAuth: %v", err)
	}
	if a.Configured() {
		t.Fatalf("expected Configured() == false")
	}
	_, _, err = a.Login("admin", "anything", "127.0.0.1")
	ee, ok := eapierrors.As(err)
	if !ok || ee.Code != CodeAdminNotConfigured || ee.HTTPStatus != http.StatusServiceUnavailable {
		t.Fatalf("expected 503 ADMIN_NOT_CONFIGURED, got %v", err)
	}
}

func TestAdminAuth_BcryptAndPlaintextLoginRateLimitAndExpiry(t *testing.T) {
	now := time.Date(2026, 12, 22, 10, 0, 0, 0, time.UTC)
	clock := func() time.Time { return now }

	hash, err := security.HashPassword("BcryptSecret#2026")
	if err != nil {
		t.Fatalf("HashPassword: %v", err)
	}
	a, err := NewAdminAuth(EAdminAuthConfig{
		Username:             "rootadmin",
		PasswordHash:         hash,
		SessionTTL:           2 * time.Hour,
		RateLimitWindow:      5 * time.Minute,
		RateLimitMaxAttempts: 3,
		Now:                  clock,
	})
	if err != nil {
		t.Fatalf("NewAdminAuth bcrypt: %v", err)
	}

	// 连续 3 次错误触发限流，第 4 次即便密码正确也必须返回 429。
	for i := range 3 {
		_, _, err := a.Login("rootadmin", "wrong-pass", "10.1.2.3")
		ee, ok := eapierrors.As(err)
		if !ok || ee.Code != CodeAdminInvalidCredentials {
			t.Fatalf("attempt %d expected ADMIN_INVALID_CREDENTIALS, got %v", i, err)
		}
	}
	_, _, err = a.Login("rootadmin", "BcryptSecret#2026", "10.1.2.3")
	ee, ok := eapierrors.As(err)
	if !ok || ee.Code != CodeAdminRateLimited || ee.HTTPStatus != http.StatusTooManyRequests {
		t.Fatalf("expected 429 ADMIN_RATE_LIMITED, got %v", err)
	}

	// 窗口滑过后可正常登录。
	now = now.Add(6 * time.Minute)
	token, sess, err := a.Login("rootadmin", "BcryptSecret#2026", "10.1.2.3")
	if err != nil {
		t.Fatalf("Login after window: %v", err)
	}
	if sess.Username != "rootadmin" || token == "" {
		t.Fatalf("unexpected session: %+v", sess)
	}
	if _, err := a.VerifySession(token); err != nil {
		t.Fatalf("VerifySession valid: %v", err)
	}

	// 更新明文密码（走 PBKDF2 派生）应立即撤销既有会话。
	if err := a.UpdatePassword("", "NewPlainAdmin#2026"); err != nil {
		t.Fatalf("UpdatePassword: %v", err)
	}
	if _, err := a.VerifySession(token); err == nil {
		t.Fatalf("expected old session revoked after UpdatePassword")
	}

	token2, _, err := a.Login("rootadmin", "NewPlainAdmin#2026", "10.1.2.3")
	if err != nil {
		t.Fatalf("Login with PBKDF2 password: %v", err)
	}
	if _, err := a.VerifySession(token2); err != nil {
		t.Fatalf("VerifySession token2: %v", err)
	}

	// 过期后会话失效。
	now = now.Add(3 * time.Hour)
	if _, err := a.VerifySession(token2); err == nil {
		t.Fatalf("expected expired session to fail")
	}
}

func TestAdminAuth_RoutesCSRFAndConcurrency(t *testing.T) {
	gin.SetMode(gin.TestMode)
	a, err := NewAdminAuth(EAdminAuthConfig{
		Username:       "ops",
		Password:       "OpsSecret#2026",
		CookieSecure:   true,
		CookieSameSite: http.SameSiteStrictMode,
		AllowedOrigins: []string{"https://admin.dwy.example"},
	})
	if err != nil {
		t.Fatalf("NewAdminAuth: %v", err)
	}

	router := gin.New()
	a.InstallRoutes(router.Group("/admin/auth"))
	router.POST("/admin/action", a.RequireAdmin(), func(c *gin.Context) {
		sess, _ := SessionFromContext(c)
		c.JSON(http.StatusOK, gin.H{"actor": sess.Username})
	})

	doReq := func(method, path string, body any, origin string, cookies []*http.Cookie) *httptest.ResponseRecorder {
		var buf bytes.Buffer
		if body != nil {
			_ = json.NewEncoder(&buf).Encode(body)
		}
		req := httptest.NewRequest(method, path, &buf)
		req.Header.Set("Content-Type", "application/json")
		if origin != "" {
			req.Header.Set("Origin", origin)
		}
		for _, ck := range cookies {
			req.AddCookie(ck)
		}
		w := httptest.NewRecorder()
		router.ServeHTTP(w, req)
		return w
	}

	// 跨站 Origin 必须 403。
	w := doReq(http.MethodPost, "/admin/auth/login", map[string]string{
		"username": "ops",
		"password": "OpsSecret#2026",
	}, "https://evil.example", nil)
	if w.Code != http.StatusForbidden || !strings.Contains(w.Body.String(), CodeAdminCSRFRejected) {
		t.Fatalf("expected 403 CSRF, got status=%d body=%s", w.Code, w.Body.String())
	}

	// 合法 Origin 登录，拿到 HttpOnly + Secure Cookie。
	w = doReq(http.MethodPost, "/admin/auth/login", map[string]string{
		"username": "ops",
		"password": "OpsSecret#2026",
	}, "https://admin.dwy.example", nil)
	if w.Code != http.StatusOK || w.Header().Get("Cache-Control") != "no-store" {
		t.Fatalf("login failed: status=%d body=%s", w.Code, w.Body.String())
	}
	cookies := w.Result().Cookies()
	if len(cookies) == 0 || cookies[0].Name != DefaultCookieName || !cookies[0].HttpOnly || !cookies[0].Secure {
		t.Fatalf("expected secure HttpOnly admin cookie, got %+v", cookies)
	}

	// GET /me 通过。
	w = doReq(http.MethodGet, "/admin/auth/me", nil, "", cookies)
	if w.Code != http.StatusOK || !strings.Contains(w.Body.String(), `"username":"ops"`) {
		t.Fatalf("/me failed: status=%d body=%s", w.Code, w.Body.String())
	}

	// 受保护的 POST 缺少 Origin 必须 403，带合法 Origin 返回 200。
	w = doReq(http.MethodPost, "/admin/action", nil, "", cookies)
	if w.Code != http.StatusForbidden {
		t.Fatalf("expected 403 without Origin, got %d", w.Code)
	}
	w = doReq(http.MethodPost, "/admin/action", nil, "https://admin.dwy.example", cookies)
	if w.Code != http.StatusOK {
		t.Fatalf("expected 200 with valid Origin, got %d body=%s", w.Code, w.Body.String())
	}

	// 并发 VerifySession 压力检验（-race）。
	var wg sync.WaitGroup
	for range 16 {
		wg.Add(1)
		go func() {
			defer wg.Done()
			for range 20 {
				if _, err := a.VerifySession(cookies[0].Value); err != nil {
					t.Errorf("concurrent VerifySession failed: %v", err)
				}
			}
		}()
	}
	wg.Wait()

	// 登出后 Cookie 失效。
	w = doReq(http.MethodPost, "/admin/auth/logout", nil, "https://admin.dwy.example", cookies)
	if w.Code != http.StatusOK {
		t.Fatalf("logout failed: status=%d", w.Code)
	}
	w = doReq(http.MethodGet, "/admin/auth/me", nil, "", cookies)
	if w.Code != http.StatusUnauthorized {
		t.Fatalf("expected 401 after logout, got %d", w.Code)
	}
}

func TestAdminAuth_SameOriginCSRFHardening(t *testing.T) {
	// 无白名单 + CookieSecure=true：强制携带合法同源且必须为 https。
	secureAdmin, err := NewAdminAuth(EAdminAuthConfig{
		Username:     "admin",
		Password:     "Secret#2026",
		CookieSecure: true,
	})
	if err != nil {
		t.Fatalf("NewAdminAuth: %v", err)
	}

	makeReq := func(host, origin, referer string, withTLS bool) *http.Request {
		req := httptest.NewRequest(http.MethodPost, "http://"+host+"/admin/auth/login", nil)
		req.Host = host
		if origin != "" {
			req.Header.Set("Origin", origin)
		}
		if referer != "" {
			req.Header.Set("Referer", referer)
		}
		if withTLS {
			req.TLS = &tls.ConnectionState{}
		}
		return req
	}

	assertRejected := func(name string, a *EAdminAuth, req *http.Request) {
		t.Helper()
		err := a.VerifySameOrigin(req)
		ee, ok := eapierrors.As(err)
		if !ok || ee.HTTPStatus != http.StatusForbidden || ee.Code != CodeAdminCSRFRejected {
			t.Fatalf("%s: expected 403 %s, got %v", name, CodeAdminCSRFRejected, err)
		}
	}

	// 1. 缺失 Origin 和 Referer 必须拒绝。
	assertRejected("missing origin and referer", secureAdmin, makeReq("admin.example.com", "", "", true))
	// 2. Origin: null 必须拒绝（即使携带合法 Referer，Origin 优先级更高且无效直接拒绝）。
	assertRejected("origin null", secureAdmin, makeReq("admin.example.com", "null", "https://admin.example.com/panel", true))
	// 3. 无 Origin 但 Referer 非法（含 null / javascript:）必须拒绝。
	assertRejected("invalid referer", secureAdmin, makeReq("admin.example.com", "", "null", true))
	// 4. 跨站 Origin 必须拒绝。
	assertRejected("cross-site origin", secureAdmin, makeReq("admin.example.com", "https://evil.example.com", "", true))
	// 5. CookieSecure=true 时，http Origin 访问必须拒绝。
	assertRejected("http origin on secure admin", secureAdmin, makeReq("admin.example.com", "http://admin.example.com", "", false))
	// 6. 同源 https Origin 放行。
	if err := secureAdmin.VerifySameOrigin(makeReq("admin.example.com", "https://admin.example.com", "", false)); err != nil {
		t.Fatalf("expected https same-origin allowed, got %v", err)
	}
	// 7. 无 Origin 但同源 https Referer 放行。
	if err := secureAdmin.VerifySameOrigin(makeReq("admin.example.com", "", "https://admin.example.com/dashboard", false)); err != nil {
		t.Fatalf("expected https same-origin referer allowed, got %v", err)
	}

	// CookieSecure=false 但 r.TLS != nil 时同样要求 https；非 TLS 允许 http 同源。
	plainAdmin, err := NewAdminAuth(EAdminAuthConfig{
		Username:     "admin",
		Password:     "Secret#2026",
		CookieSecure: false,
	})
	if err != nil {
		t.Fatalf("NewAdminAuth plain: %v", err)
	}
	assertRejected("http origin on TLS request", plainAdmin, makeReq("admin.example.com", "http://admin.example.com", "", true))
	if err := plainAdmin.VerifySameOrigin(makeReq("admin.example.com", "http://admin.example.com", "", false)); err != nil {
		t.Fatalf("expected http same-origin on non-TLS non-secure admin allowed, got %v", err)
	}
}

func TestAdminAuth_UnlockDuringSlowHashAndBoundedRateLimitBuckets(t *testing.T) {
	now := time.Date(2026, 12, 22, 12, 0, 0, 0, time.UTC)
	var mu sync.Mutex
	clock := func() time.Time {
		mu.Lock()
		defer mu.Unlock()
		return now
	}

	a, err := NewAdminAuth(EAdminAuthConfig{
		Username:             "ops",
		Password:             "SlowPBKDF2Secret#2026",
		RateLimitWindow:      10 * time.Minute,
		RateLimitMaxAttempts: 5,
		Now:                  clock,
	})
	if err != nil {
		t.Fatalf("NewAdminAuth: %v", err)
	}

	token, _, err := a.Login("ops", "SlowPBKDF2Secret#2026", "127.0.0.1")
	if err != nil {
		t.Fatalf("initial Login: %v", err)
	}

	// 1. 并发执行慢哈希 Login（错误密码触发 PBKDF2-200k）的同时并发 VerifySession，不得被长时间阻塞且无数据竞争。
	var wg sync.WaitGroup
	verifyDone := make(chan time.Duration, 1)
	for i := range 4 {
		wg.Add(1)
		go func(idx int) {
			defer wg.Done()
			_, _, _ = a.Login("ops", "wrong-password", fmt.Sprintf("192.0.2.%d", idx+1))
		}(i)
	}
	wg.Add(1)
	go func() {
		defer wg.Done()
		start := time.Now()
		for range 100 {
			if _, err := a.VerifySession(token); err != nil {
				t.Errorf("VerifySession during concurrent Login failed: %v", err)
			}
		}
		verifyDone <- time.Since(start)
	}()
	wg.Wait()
	if elapsed := <-verifyDone; elapsed > 2*time.Second {
		t.Fatalf("VerifySession appeared blocked by slow Login hash: took %v", elapsed)
	}

	// 2. 超过 maxRateLimitBuckets (4096) 个不同 IP 的失败桶必须严格保持有界并淘汰最早记录。
	a.mu.Lock()
	clear(a.failures)
	for i := range maxRateLimitBuckets + 50 {
		ts := now.Add(time.Duration(i) * time.Millisecond)
		ip := fmt.Sprintf("10.%d.%d.%d", (i>>16)&0xff, (i>>8)&0xff, i&0xff)
		a.recordFailureLocked(ip, ts)
	}
	bucketCount := len(a.failures)
	_, oldestStillPresent := a.failures["10.0.0.0"]
	newestKey := fmt.Sprintf("10.%d.%d.%d", ((maxRateLimitBuckets+49)>>16)&0xff, ((maxRateLimitBuckets+49)>>8)&0xff, (maxRateLimitBuckets+49)&0xff)
	_, newestPresent := a.failures[newestKey]
	a.mu.Unlock()

	if bucketCount != maxRateLimitBuckets {
		t.Fatalf("expected failure buckets bounded at %d, got %d", maxRateLimitBuckets, bucketCount)
	}
	if oldestStillPresent {
		t.Fatalf("expected oldest bucket 10.0.0.0 to be evicted")
	}
	if !newestPresent {
		t.Fatalf("expected newest bucket %s to be retained", newestKey)
	}
}
