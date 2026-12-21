package main

import (
	"bytes"
	"context"
	"encoding/json"
	"fmt"
	"io"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"
	"time"

	"github.com/alicebob/miniredis/v2"

	"github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/config"
	eapierrors "github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/errors"
	"github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/response"
)

const testJWTSecret = "example-test-jwt-secret-key-at-least-32-bytes"

type apiEnvelope struct {
	Code      string          `json:"code"`
	Message   string          `json:"message"`
	Data      json.RawMessage `json:"data"`
	Timestamp int64           `json:"timestamp"`
}

func loadTestConfig(t *testing.T, redisURL string) exampleConfig {
	t.Helper()
	cfg, err := config.Load[exampleConfig](config.WithEnvMap(map[string]string{
		"ENVIRONMENT":  config.EnvTest,
		"APP_NAME":     "dwy-example-test",
		"HOST":         "127.0.0.1",
		"PORT":         "8080",
		"LOG_LEVEL":    "error",
		"LOG_FILE":     "",
		"DATABASE_URL": "",
		"REDIS_URL":    redisURL,
		"JWT_SECRET":   testJWTSecret,
	}))
	if err != nil {
		t.Fatalf("config.Load failed: %v", err)
	}
	return cfg
}

func doJSONRequest(t *testing.T, handler http.Handler, method, path string, body any, bearerToken string) (*httptest.ResponseRecorder, apiEnvelope) {
	t.Helper()

	var reader io.Reader
	if body != nil {
		raw, err := json.Marshal(body)
		if err != nil {
			t.Fatalf("marshal request body: %v", err)
		}
		reader = bytes.NewReader(raw)
	}

	req := httptest.NewRequest(method, path, reader)
	if body != nil {
		req.Header.Set("Content-Type", "application/json")
	}
	if bearerToken != "" {
		req.Header.Set("Authorization", "Bearer "+bearerToken)
	}

	rec := httptest.NewRecorder()
	handler.ServeHTTP(rec, req)

	var env apiEnvelope
	if err := json.Unmarshal(rec.Body.Bytes(), &env); err != nil {
		t.Fatalf("%s %s: decode envelope failed (status=%d, body=%q): %v", method, path, rec.Code, rec.Body.String(), err)
	}
	if env.Timestamp <= 0 {
		t.Fatalf("%s %s: expected positive timestamp, got %d", method, path, env.Timestamp)
	}
	return rec, env
}

func TestConfigValidation_JWTSecretRequired(t *testing.T) {
	cases := []struct {
		name      string
		env       string
		jwtSecret string
	}{
		{name: "missing secret in dev", env: config.EnvDev, jwtSecret: ""},
		{name: "short secret in test", env: config.EnvTest, jwtSecret: "too-short-secret"},
		{name: "missing secret in prod", env: config.EnvProd, jwtSecret: ""},
	}

	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			_, err := config.Load[exampleConfig](config.WithEnvMap(map[string]string{
				"ENVIRONMENT": tc.env,
				"PORT":        "8080",
				"JWT_SECRET":  tc.jwtSecret,
			}))
			if err == nil {
				t.Fatalf("expected error for invalid JWT_SECRET %q, got nil", tc.jwtSecret)
			}
			if !strings.Contains(err.Error(), "JWT_SECRET") {
				t.Fatalf("expected error to mention JWT_SECRET, got: %v", err)
			}
		})
	}
}

func TestEndToEndFlowWithRedisCache(t *testing.T) {
	mr := miniredis.RunT(t)
	cfg := loadTestConfig(t, "redis://"+mr.Addr()+"/0")

	a, err := newApp(cfg)
	if err != nil {
		t.Fatalf("newApp failed: %v", err)
	}
	t.Cleanup(func() {
		if err := a.Close(); err != nil {
			t.Errorf("app.Close failed: %v", err)
		}
	})

	handler := a.srv.Engine()

	// 1. 健康检查
	t.Run("healthz returns 200 envelope", func(t *testing.T) {
		rec, env := doJSONRequest(t, handler, http.MethodGet, "/healthz", nil, "")
		if rec.Code != http.StatusOK {
			t.Fatalf("status = %d, want 200", rec.Code)
		}
		if env.Code != response.CodeSuccess {
			t.Fatalf("code = %q, want %q", env.Code, response.CodeSuccess)
		}
		var data map[string]string
		if err := json.Unmarshal(env.Data, &data); err != nil {
			t.Fatalf("unmarshal healthz data: %v", err)
		}
		if data["status"] != "ok" {
			t.Fatalf("healthz status = %q, want ok", data["status"])
		}
	})

	// 2. 注册、重复注册、登录、刷新令牌
	var aliceAccess, aliceRefresh string
	t.Run("auth register login refresh flow", func(t *testing.T) {
		// 注册用户 alice
		rec, env := doJSONRequest(t, handler, http.MethodPost, "/api/v1/auth/register", map[string]string{
			"username": "alice",
			"password": "password123",
		}, "")
		if rec.Code != http.StatusCreated {
			t.Fatalf("register status = %d, want 201 (body: %s)", rec.Code, rec.Body.String())
		}
		if env.Code != response.CodeSuccess {
			t.Fatalf("register code = %q, want %q", env.Code, response.CodeSuccess)
		}
		if strings.Contains(rec.Body.String(), "password") || strings.Contains(rec.Body.String(), "$2a$") {
			t.Fatalf("register response leaked password hash: %s", rec.Body.String())
		}
		var registered struct {
			ID       uint   `json:"id"`
			Username string `json:"username"`
		}
		if err := json.Unmarshal(env.Data, &registered); err != nil {
			t.Fatalf("unmarshal register data: %v", err)
		}
		if registered.ID == 0 || registered.Username != "alice" {
			t.Fatalf("unexpected registered user: %+v", registered)
		}

		// 重复注册返回 422 USERNAME_EXISTS
		rec, env = doJSONRequest(t, handler, http.MethodPost, "/api/v1/auth/register", map[string]string{
			"username": "alice",
			"password": "password123",
		}, "")
		if rec.Code != http.StatusUnprocessableEntity {
			t.Fatalf("duplicate register status = %d, want 422 (body: %s)", rec.Code, rec.Body.String())
		}
		if env.Code != "USERNAME_EXISTS" {
			t.Fatalf("duplicate register code = %q, want USERNAME_EXISTS", env.Code)
		}

		// 错误密码登录返回 401
		rec, env = doJSONRequest(t, handler, http.MethodPost, "/api/v1/auth/login", map[string]string{
			"username": "alice",
			"password": "wrong-password",
		}, "")
		if rec.Code != http.StatusUnauthorized {
			t.Fatalf("wrong password status = %d, want 401", rec.Code)
		}
		if env.Code != eapierrors.CodeAuthFailed {
			t.Fatalf("wrong password code = %q, want %q", env.Code, eapierrors.CodeAuthFailed)
		}

		// 正常登录获取双令牌
		rec, env = doJSONRequest(t, handler, http.MethodPost, "/api/v1/auth/login", map[string]string{
			"username": "alice",
			"password": "password123",
		}, "")
		if rec.Code != http.StatusOK {
			t.Fatalf("login status = %d, want 200 (body: %s)", rec.Code, rec.Body.String())
		}
		var tokens struct {
			AccessToken  string `json:"access_token"`
			RefreshToken string `json:"refresh_token"`
		}
		if err := json.Unmarshal(env.Data, &tokens); err != nil {
			t.Fatalf("unmarshal login data: %v", err)
		}
		if tokens.AccessToken == "" || tokens.RefreshToken == "" {
			t.Fatalf("expected non-empty access and refresh tokens, got %+v", tokens)
		}
		aliceAccess = tokens.AccessToken
		aliceRefresh = tokens.RefreshToken

		// 用 access token 调用 refresh 应被拒绝（类型不匹配）
		rec, env = doJSONRequest(t, handler, http.MethodPost, "/api/v1/auth/refresh", map[string]string{
			"refresh_token": aliceAccess,
		}, "")
		if rec.Code != http.StatusUnauthorized {
			t.Fatalf("refresh with access token status = %d, want 401", rec.Code)
		}
		if env.Code != eapierrors.CodeAuthFailed {
			t.Fatalf("refresh with access token code = %q, want %q", env.Code, eapierrors.CodeAuthFailed)
		}

		// 正常使用 refresh token 刷新拿到新 access token
		rec, env = doJSONRequest(t, handler, http.MethodPost, "/api/v1/auth/refresh", map[string]string{
			"refresh_token": aliceRefresh,
		}, "")
		if rec.Code != http.StatusOK {
			t.Fatalf("refresh status = %d, want 200 (body: %s)", rec.Code, rec.Body.String())
		}
		var refreshed struct {
			AccessToken string `json:"access_token"`
		}
		if err := json.Unmarshal(env.Data, &refreshed); err != nil {
			t.Fatalf("unmarshal refresh data: %v", err)
		}
		if refreshed.AccessToken == "" {
			t.Fatal("expected non-empty refreshed access token")
		}
		aliceAccess = refreshed.AccessToken
	})

	// 注册并登录第二个用户 bob，用于跨用户权限隔离测试
	var bobAccess string
	{
		rec, _ := doJSONRequest(t, handler, http.MethodPost, "/api/v1/auth/register", map[string]string{
			"username": "bob",
			"password": "password456",
		}, "")
		if rec.Code != http.StatusCreated {
			t.Fatalf("register bob status = %d, want 201", rec.Code)
		}
		rec, env := doJSONRequest(t, handler, http.MethodPost, "/api/v1/auth/login", map[string]string{
			"username": "bob",
			"password": "password456",
		}, "")
		if rec.Code != http.StatusOK {
			t.Fatalf("login bob status = %d, want 200", rec.Code)
		}
		var tokens struct {
			AccessToken string `json:"access_token"`
		}
		if err := json.Unmarshal(env.Data, &tokens); err != nil {
			t.Fatalf("unmarshal bob tokens: %v", err)
		}
		bobAccess = tokens.AccessToken
	}

	// 3. 鉴权拦截测试
	t.Run("items endpoints enforce access token auth", func(t *testing.T) {
		// 无 token 返回 401
		rec, env := doJSONRequest(t, handler, http.MethodGet, "/api/v1/items", nil, "")
		if rec.Code != http.StatusUnauthorized || env.Code != eapierrors.CodeAuthFailed {
			t.Fatalf("no token: status=%d code=%q, want 401 %q", rec.Code, env.Code, eapierrors.CodeAuthFailed)
		}

		// 持 refresh token 访问业务接口返回 401
		rec, env = doJSONRequest(t, handler, http.MethodGet, "/api/v1/items", nil, aliceRefresh)
		if rec.Code != http.StatusUnauthorized || env.Code != eapierrors.CodeAuthFailed {
			t.Fatalf("refresh token on items: status=%d code=%q, want 401 %q", rec.Code, env.Code, eapierrors.CodeAuthFailed)
		}
	})

	// 4. Items CRUD + 分页 + Redis 缓存命中与失效 + 跨用户 403
	t.Run("items CRUD pagination cache and ownership", func(t *testing.T) {
		// 创建两条属于 alice 的 item，以及一条属于 bob 的 item
		var item1ID uint
		for i, title := range []string{"First Item", "Second Item"} {
			rec, env := doJSONRequest(t, handler, http.MethodPost, "/api/v1/items", map[string]string{
				"title":       title,
				"description": fmt.Sprintf("desc-%d", i+1),
			}, aliceAccess)
			if rec.Code != http.StatusCreated {
				t.Fatalf("create item %d status = %d, want 201 (body: %s)", i+1, rec.Code, rec.Body.String())
			}
			var created Item
			if err := json.Unmarshal(env.Data, &created); err != nil {
				t.Fatalf("unmarshal created item: %v", err)
			}
			if created.ID == 0 || created.Title != title {
				t.Fatalf("unexpected created item: %+v", created)
			}
			if i == 0 {
				item1ID = created.ID
			}
		}

		// bob 创建一条 item，验证 alice 分页列表不会看到 bob 的条目
		rec, _ := doJSONRequest(t, handler, http.MethodPost, "/api/v1/items", map[string]string{
			"title":       "Bob Private Item",
			"description": "bob-only",
		}, bobAccess)
		if rec.Code != http.StatusCreated {
			t.Fatalf("bob create item status = %d, want 201", rec.Code)
		}

		// 分页查询（page=1&page_size=1）
		rec, env := doJSONRequest(t, handler, http.MethodGet, "/api/v1/items?page=1&page_size=1", nil, aliceAccess)
		if rec.Code != http.StatusOK {
			t.Fatalf("list items status = %d, want 200 (body: %s)", rec.Code, rec.Body.String())
		}
		var pageData response.EPageData[Item]
		if err := json.Unmarshal(env.Data, &pageData); err != nil {
			t.Fatalf("unmarshal page data: %v", err)
		}
		if pageData.Total != 2 || len(pageData.Items) != 1 || pageData.Page != 1 || pageData.PageSize != 1 {
			t.Fatalf("unexpected page data: %+v", pageData)
		}

		// 首次单条查询触发回源 DB 并写入 miniredis 缓存
		cacheKey := itemCacheKey(item1ID)
		if mr.Exists(cacheKey) {
			t.Fatalf("expected cache key %q not to exist before first GET", cacheKey)
		}

		rec, env = doJSONRequest(t, handler, http.MethodGet, fmt.Sprintf("/api/v1/items/%d", item1ID), nil, aliceAccess)
		if rec.Code != http.StatusOK {
			t.Fatalf("get item status = %d, want 200 (body: %s)", rec.Code, rec.Body.String())
		}
		if !mr.Exists(cacheKey) {
			t.Fatalf("expected cache key %q to be written in miniredis after GET", cacheKey)
		}

		// 绕过接口直接修改数据库中的标题，验证下一次 GET 确实命中 Redis 缓存（返回旧标题）
		if err := a.db.DB().Model(&Item{}).Where("id = ?", item1ID).Update("title", "Updated In DB Only").Error; err != nil {
			t.Fatalf("direct db update failed: %v", err)
		}
		rec, env = doJSONRequest(t, handler, http.MethodGet, fmt.Sprintf("/api/v1/items/%d", item1ID), nil, aliceAccess)
		if rec.Code != http.StatusOK {
			t.Fatalf("cached get item status = %d, want 200", rec.Code)
		}
		var cachedItem Item
		if err := json.Unmarshal(env.Data, &cachedItem); err != nil {
			t.Fatalf("unmarshal cached item: %v", err)
		}
		if cachedItem.Title != "First Item" {
			t.Fatalf("expected cache hit returning %q, got %q", "First Item", cachedItem.Title)
		}

		// bob 访问与删除 alice 的条目均返回 403
		rec, env = doJSONRequest(t, handler, http.MethodGet, fmt.Sprintf("/api/v1/items/%d", item1ID), nil, bobAccess)
		if rec.Code != http.StatusForbidden || env.Code != eapierrors.CodePermission {
			t.Fatalf("bob get alice item: status=%d code=%q, want 403 %q", rec.Code, env.Code, eapierrors.CodePermission)
		}
		rec, env = doJSONRequest(t, handler, http.MethodDelete, fmt.Sprintf("/api/v1/items/%d", item1ID), nil, bobAccess)
		if rec.Code != http.StatusForbidden || env.Code != eapierrors.CodePermission {
			t.Fatalf("bob delete alice item: status=%d code=%q, want 403 %q", rec.Code, env.Code, eapierrors.CodePermission)
		}

		// alice 软删除自己的条目，并验证 miniredis 缓存失效
		rec, env = doJSONRequest(t, handler, http.MethodDelete, fmt.Sprintf("/api/v1/items/%d", item1ID), nil, aliceAccess)
		if rec.Code != http.StatusOK || env.Code != response.CodeSuccess {
			t.Fatalf("delete item: status=%d code=%q, want 200 %q", rec.Code, env.Code, response.CodeSuccess)
		}
		if mr.Exists(cacheKey) {
			t.Fatalf("expected cache key %q to be evicted after DELETE", cacheKey)
		}

		// 删除后再次查询返回 404
		rec, env = doJSONRequest(t, handler, http.MethodGet, fmt.Sprintf("/api/v1/items/%d", item1ID), nil, aliceAccess)
		if rec.Code != http.StatusNotFound || env.Code != eapierrors.CodeNotFound {
			t.Fatalf("get deleted item: status=%d code=%q, want 404 %q", rec.Code, env.Code, eapierrors.CodeNotFound)
		}

		// 确认数据库执行的是软删除而非硬删除
		var unscoped Item
		if err := a.db.DB().Unscoped().First(&unscoped, item1ID).Error; err != nil {
			t.Fatalf("expected soft-deleted item to remain in DB (Unscoped): %v", err)
		}
		if !unscoped.DeletedAt.Valid {
			t.Fatalf("expected DeletedAt.Valid to be true after soft delete")
		}
	})

	// 5. 参数校验失败 422 VALIDATION_ERROR 与未知路由 404 NOT_FOUND
	t.Run("validation error 422 and unknown route 404", func(t *testing.T) {
		// 注册缺少必填 password
		rec, env := doJSONRequest(t, handler, http.MethodPost, "/api/v1/auth/register", map[string]string{
			"username": "ab",
		}, "")
		if rec.Code != http.StatusUnprocessableEntity || env.Code != eapierrors.CodeValidation {
			t.Fatalf("register validation: status=%d code=%q, want 422 %q", rec.Code, env.Code, eapierrors.CodeValidation)
		}

		// 创建 item 缺少 title
		rec, env = doJSONRequest(t, handler, http.MethodPost, "/api/v1/items", map[string]string{
			"description": "missing title",
		}, aliceAccess)
		if rec.Code != http.StatusUnprocessableEntity || env.Code != eapierrors.CodeValidation {
			t.Fatalf("create item validation: status=%d code=%q, want 422 %q", rec.Code, env.Code, eapierrors.CodeValidation)
		}

		// 未知路由返回 404 NOT_FOUND
		rec, env = doJSONRequest(t, handler, http.MethodGet, "/api/v1/unknown-endpoint", nil, "")
		if rec.Code != http.StatusNotFound || env.Code != eapierrors.CodeNotFound {
			t.Fatalf("unknown route: status=%d code=%q, want 404 %q", rec.Code, env.Code, eapierrors.CodeNotFound)
		}
	})
}

func TestAppWithoutRedisWorks(t *testing.T) {
	cfg := loadTestConfig(t, "")
	a, err := newApp(cfg)
	if err != nil {
		t.Fatalf("newApp without redis failed: %v", err)
	}
	t.Cleanup(func() { _ = a.Close() })

	if a.cache != nil {
		t.Fatal("expected cache to be nil when REDIS_URL is empty")
	}

	handler := a.srv.Engine()
	rec, _ := doJSONRequest(t, handler, http.MethodPost, "/api/v1/auth/register", map[string]string{
		"username": "charlie",
		"password": "password789",
	}, "")
	if rec.Code != http.StatusCreated {
		t.Fatalf("register status = %d, want 201", rec.Code)
	}
	rec, env := doJSONRequest(t, handler, http.MethodPost, "/api/v1/auth/login", map[string]string{
		"username": "charlie",
		"password": "password789",
	}, "")
	if rec.Code != http.StatusOK {
		t.Fatalf("login status = %d, want 200", rec.Code)
	}
	var tokens struct {
		AccessToken string `json:"access_token"`
	}
	if err := json.Unmarshal(env.Data, &tokens); err != nil {
		t.Fatalf("unmarshal tokens: %v", err)
	}

	rec, env = doJSONRequest(t, handler, http.MethodPost, "/api/v1/items", map[string]string{
		"title": "No Redis Item",
	}, tokens.AccessToken)
	if rec.Code != http.StatusCreated {
		t.Fatalf("create item status = %d, want 201", rec.Code)
	}
	var item Item
	if err := json.Unmarshal(env.Data, &item); err != nil {
		t.Fatalf("unmarshal item: %v", err)
	}

	rec, _ = doJSONRequest(t, handler, http.MethodGet, fmt.Sprintf("/api/v1/items/%d", item.ID), nil, tokens.AccessToken)
	if rec.Code != http.StatusOK {
		t.Fatalf("get item without redis status = %d, want 200", rec.Code)
	}
}

func TestAppServerRunAndGracefulShutdown(t *testing.T) {
	cfg := loadTestConfig(t, "")
	cfg.Host = "127.0.0.1"
	cfg.Port = 0

	a, err := newApp(cfg)
	if err != nil {
		t.Fatalf("newApp failed: %v", err)
	}
	t.Cleanup(func() { _ = a.Close() })

	ctx, cancel := context.WithCancel(context.Background())
	defer cancel()

	runErrCh := make(chan error, 1)
	go func() {
		runErrCh <- a.srv.Run(ctx)
	}()

	// 等待服务绑定真实随机端口
	deadline := time.Now().Add(3 * time.Second)
	var addr string
	for time.Now().Before(deadline) {
		curr := a.srv.Addr()
		if curr != "" && curr != "127.0.0.1:0" {
			addr = curr
			break
		}
		time.Sleep(10 * time.Millisecond)
	}
	if addr == "" {
		t.Fatal("timed out waiting for server to bind ephemeral port")
	}

	resp, err := http.Get("http://" + addr + "/healthz")
	if err != nil {
		t.Fatalf("GET /healthz on real server failed: %v", err)
	}
	body, _ := io.ReadAll(resp.Body)
	_ = resp.Body.Close()
	if resp.StatusCode != http.StatusOK {
		t.Fatalf("GET /healthz status = %d, want 200 (body: %s)", resp.StatusCode, string(body))
	}

	// 取消上下文触发优雅停机
	cancel()
	select {
	case err := <-runErrCh:
		if err != nil {
			t.Fatalf("app.srv.Run returned error on graceful shutdown: %v", err)
		}
	case <-time.After(3 * time.Second):
		t.Fatal("timed out waiting for app.srv.Run to exit")
	}
}
