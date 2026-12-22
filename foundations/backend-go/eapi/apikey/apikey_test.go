package apikey

import (
	"bytes"
	"context"
	"encoding/json"
	"io"
	"net/http"
	"net/http/httptest"
	"strconv"
	"strings"
	"testing"
	"time"

	"github.com/alicebob/miniredis/v2"
	"github.com/gin-gonic/gin"
	"github.com/redis/go-redis/v9"
	"gorm.io/gorm"

	"github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/database"
	eapierrors "github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/errors"
	"github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/response"
)

func init() {
	gin.SetMode(gin.TestMode)
}

func setupTestDB(t *testing.T) *gorm.DB {
	t.Helper()
	edb, err := database.Open(database.EDBConfig{
		Driver: database.DriverSQLite,
		DSN:    ":memory:",
	})
	if err != nil {
		t.Fatalf("open sqlite failed: %v", err)
	}
	t.Cleanup(func() { _ = edb.Close() })
	if err := AutoMigrate(edb.DB()); err != nil {
		t.Fatalf("automigrate failed: %v", err)
	}
	return edb.DB()
}

func setupTestRedis(t *testing.T) (*miniredis.Miniredis, *redis.Client) {
	t.Helper()
	mr := miniredis.RunT(t)
	rdb := redis.NewClient(&redis.Options{Addr: mr.Addr()})
	t.Cleanup(func() { _ = rdb.Close() })
	return mr, rdb
}

func TestConfigValidate(t *testing.T) {
	validLimit := 10
	zeroLimit := 0
	cases := []struct {
		name    string
		cfg     EAPIKeyConfig
		wantErr bool
	}{
		{"default valid", DefaultConfig("my.app_1-prod"), false},
		{"valid with daily limit and zero usage", EAPIKeyConfig{
			Namespace:             "app",
			Client:                "cli_1",
			TimestampDriftSeconds: 60,
			DailyCallLimit:        &validLimit,
			UsageUpdateSeconds:    0,
		}, false},
		{"empty namespace", DefaultConfig(""), true},
		{"invalid namespace char", DefaultConfig("app:prod"), true},
		{"namespace too long", DefaultConfig(strings.Repeat("a", 129)), true},
		{"empty client", EAPIKeyConfig{Namespace: "app", TimestampDriftSeconds: 300}, true},
		{"client too long", EAPIKeyConfig{Namespace: "app", Client: strings.Repeat("c", 17), TimestampDriftSeconds: 300}, true},
		{"client invalid char", EAPIKeyConfig{Namespace: "app", Client: "sdk.v1", TimestampDriftSeconds: 300}, true},
		{"drift too small", EAPIKeyConfig{Namespace: "app", Client: "sdk", TimestampDriftSeconds: 0}, true},
		{"drift too large", EAPIKeyConfig{Namespace: "app", Client: "sdk", TimestampDriftSeconds: 3601}, true},
		{"daily limit zero", EAPIKeyConfig{Namespace: "app", Client: "sdk", TimestampDriftSeconds: 300, DailyCallLimit: &zeroLimit}, true},
		{"negative usage update", EAPIKeyConfig{Namespace: "app", Client: "sdk", TimestampDriftSeconds: 300, UsageUpdateSeconds: -1}, true},
	}
	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			err := tc.cfg.Validate()
			if (err != nil) != tc.wantErr {
				t.Fatalf("Validate() err = %v, wantErr %v", err, tc.wantErr)
			}
		})
	}
}

func TestSigningPureFunctions(t *testing.T) {
	if got := NonceWindowSeconds(300); got != 601 {
		t.Fatalf("NonceWindowSeconds(300) = %d, want 601", got)
	}

	if got := NormalizeQuery(""); got != "" {
		t.Fatalf("NormalizeQuery empty = %q, want empty", got)
	}
	if got := NormalizeQuery("b=2&a=1&b=1&empty=&flag&sp=hello+world"); got != "a=1&b=1&b=2&empty=&flag=&sp=hello+world" {
		t.Fatalf("NormalizeQuery unexpected: %q", got)
	}

	if got := MaskSignSecret("0123456789abcdef"); got != "••••cdef" {
		t.Fatalf("MaskSignSecret = %q, want ••••cdef", got)
	}
	if got := MaskSignSecret("abc"); got != "••••" {
		t.Fatalf("MaskSignSecret short = %q, want ••••", got)
	}

	secret := strings.Repeat("a", 64)
	now := int64(1700000000)
	ts := strconv.FormatInt(now, 10)
	sig := SignRequest(secret, "post", "/v1/items", "a=1&b=2", ts, "nonce-1", []byte(`{"x":1}`))
	if len(sig) != 64 {
		t.Fatalf("signature len = %d, want 64", len(sig))
	}
	if !verifySignatureAt(secret, "POST", "/v1/items", "a=1&b=2", ts, "nonce-1", []byte(`{"x":1}`), sig, 300, now+300) {
		t.Fatal("expected valid signature at upper drift boundary")
	}
	if !verifySignatureAt(secret, "POST", "/v1/items", "a=1&b=2", ts, "nonce-1", []byte(`{"x":1}`), sig, 300, now-300) {
		t.Fatal("expected valid signature at lower drift boundary")
	}
	if verifySignatureAt(secret, "POST", "/v1/items", "a=1&b=2", ts, "nonce-1", []byte(`{"x":1}`), sig, 300, now+301) {
		t.Fatal("expected failure outside drift window")
	}
	if verifySignatureAt(secret, "POST", "/v1/items", "a=1&b=2", "not-a-num", "nonce-1", []byte(`{"x":1}`), sig, 300, now) {
		t.Fatal("expected failure for non-numeric timestamp")
	}
	if verifySignatureAt(secret, "POST", "/v1/items", "a=1&b=2", ts, "nonce-1", []byte(`{"x":2}`), sig, 300, now) {
		t.Fatal("expected failure for tampered body")
	}
}

func TestIPInWhitelist(t *testing.T) {
	strPtr := func(s string) *string { return &s }

	if !IPInWhitelist("192.0.2.10", nil) {
		t.Fatal("nil whitelist should allow")
	}
	if !IPInWhitelist("192.0.2.10", strPtr("")) {
		t.Fatal("empty whitelist should allow")
	}
	if !IPInWhitelist("192.0.2.10", strPtr(`["192.0.2.0/24"]`)) {
		t.Fatal("IPv4 in CIDR should allow")
	}
	if !IPInWhitelist("192.0.2.10", strPtr(`["192.0.2.10"]`)) {
		t.Fatal("single IPv4 should allow")
	}
	if !IPInWhitelist("2001:db8::1", strPtr(`["2001:db8::/32"]`)) {
		t.Fatal("IPv6 in CIDR should allow")
	}
	if IPInWhitelist("198.51.100.1", strPtr(`["192.0.2.0/24"]`)) {
		t.Fatal("IPv4 outside CIDR should deny")
	}
	if IPInWhitelist("192.0.2.10", strPtr(`[]`)) {
		t.Fatal("empty JSON array should conservatively deny")
	}
	if IPInWhitelist("192.0.2.10", strPtr(`{bad json`)) {
		t.Fatal("corrupted JSON should conservatively deny")
	}
	if IPInWhitelist("192.0.2.10", strPtr(`"192.0.2.0/24"`)) {
		t.Fatal("non-array JSON should conservatively deny")
	}
	if IPInWhitelist("not-an-ip", strPtr(`["192.0.2.0/24"]`)) {
		t.Fatal("invalid source IP should deny")
	}
	if IPInWhitelist("", strPtr(`["192.0.2.0/24"]`)) {
		t.Fatal("empty source IP should deny")
	}
	if !IPInWhitelist("::ffff:192.0.2.10", strPtr(`["192.0.2.10"]`)) {
		t.Fatal("IPv4-mapped IPv6 should match single IPv4")
	}
	if !IPInWhitelist("::ffff:192.0.2.10", strPtr(`["192.0.2.0/24"]`)) {
		t.Fatal("IPv4-mapped IPv6 should match IPv4 CIDR")
	}
	if !IPInWhitelist("192.0.2.10", strPtr(`["::ffff:192.0.2.10"]`)) {
		t.Fatal("IPv4 should match IPv4-mapped IPv6 whitelist entry")
	}
}

func TestServiceLifecycle(t *testing.T) {
	db := setupTestDB(t)
	svc := NewService(db)
	baseTime := time.Date(2026, 6, 1, 10, 0, 0, 0, time.UTC)
	curTime := baseTime
	svc.nowFunc = func() time.Time { return curTime }

	ctx := context.Background()

	// 未创建时 GetKey 返回 nil, nil；ResetKey 返回 KEY_NOT_FOUND
	got, err := svc.GetKey(ctx, 101, "sdk")
	if err != nil || got != nil {
		t.Fatalf("GetKey before create = (%v, %v), want (nil, nil)", got, err)
	}
	if _, err := svc.ResetKey(ctx, 101, "sdk"); err == nil {
		t.Fatal("expected KEY_NOT_FOUND")
	} else if e, ok := eapierrors.As(err); !ok || e.Code != CodeKeyNotFound || e.HTTPStatus != http.StatusUnprocessableEntity {
		t.Fatalf("unexpected error: %v", err)
	}

	// CreateKey 成功
	k1, err := svc.CreateKey(ctx, 101, "sdk")
	if err != nil {
		t.Fatalf("CreateKey failed: %v", err)
	}
	if !strings.HasPrefix(k1.AccessKey, "AK") || len(k1.AccessKey) != 32 || len(k1.SignSecret) != 64 {
		t.Fatalf("unexpected key format: ak=%q skLen=%d", k1.AccessKey, len(k1.SignSecret))
	}

	// 重复 CreateKey 返 422 KEY_EXISTS
	if _, err := svc.CreateKey(ctx, 101, "sdk"); err == nil {
		t.Fatal("expected KEY_EXISTS")
	} else if e, ok := eapierrors.As(err); !ok || e.Code != CodeKeyExists || e.HTTPStatus != http.StatusUnprocessableEntity {
		t.Fatalf("unexpected error: %v", err)
	}

	// 不同 client 隔离
	if _, err := svc.CreateKey(ctx, 101, "desktop"); err != nil {
		t.Fatalf("CreateKey different client failed: %v", err)
	}

	// 写入 last_used 后再 ResetKey，应刷新密钥与 created_at 且清空 last_used
	usedAt := baseTime.Add(5 * time.Minute)
	usedIP := "192.0.2.9"
	if err := db.Model(&EAPIKey{}).Where("id = ?", k1.ID).Updates(map[string]any{
		"last_used_at": usedAt,
		"last_used_ip": usedIP,
	}).Error; err != nil {
		t.Fatalf("update last_used failed: %v", err)
	}

	curTime = baseTime.Add(10 * time.Minute)
	k2, err := svc.ResetKey(ctx, 101, "sdk")
	if err != nil {
		t.Fatalf("ResetKey failed: %v", err)
	}
	if k2.AccessKey == k1.AccessKey || k2.SignSecret == k1.SignSecret {
		t.Fatal("ResetKey did not rotate credentials")
	}
	if !k2.CreatedAt.Equal(curTime) {
		t.Fatalf("ResetKey created_at = %v, want %v", k2.CreatedAt, curTime)
	}
	if k2.LastUsedAt != nil || k2.LastUsedIP != nil {
		t.Fatalf("ResetKey did not clear last_used: at=%v ip=%v", k2.LastUsedAt, k2.LastUsedIP)
	}

	// RevokeKey 幂等
	if err := svc.RevokeKey(ctx, 101, "sdk"); err != nil {
		t.Fatalf("RevokeKey failed: %v", err)
	}
	if err := svc.RevokeKey(ctx, 101, "sdk"); err != nil {
		t.Fatalf("RevokeKey second call should be idempotent: %v", err)
	}
	if err := svc.RevokeKey(ctx, 999, "sdk"); err != nil {
		t.Fatalf("RevokeKey non-existent should be idempotent: %v", err)
	}

	// 已吊销禁止 ResetKey
	if _, err := svc.ResetKey(ctx, 101, "sdk"); err == nil {
		t.Fatal("expected KEY_REVOKED")
	} else if e, ok := eapierrors.As(err); !ok || e.Code != CodeKeyRevoked || e.HTTPStatus != http.StatusUnprocessableEntity {
		t.Fatalf("unexpected error: %v", err)
	}
}

func TestKeyRoutes(t *testing.T) {
	db := setupTestDB(t)
	svc := NewService(db)
	cfg := DefaultConfig("testapp")

	r := gin.New()
	rg := r.Group("/api/keys")
	RegisterKeyRoutes(rg, svc, cfg, func(c *gin.Context) (int64, error) {
		if c.GetHeader("X-User-ID") == "" {
			return 0, eapierrors.Unauthorized("请先登录")
		}
		return strconv.ParseInt(c.GetHeader("X-User-ID"), 10, 64)
	})

	// 未登录返回 401 且带 Cache-Control
	w := httptest.NewRecorder()
	req := httptest.NewRequest(http.MethodGet, "/api/keys", nil)
	r.ServeHTTP(w, req)
	if w.Code != http.StatusUnauthorized || w.Header().Get("Cache-Control") != "private, no-store" {
		t.Fatalf("unauth GET status=%d cache=%q", w.Code, w.Header().Get("Cache-Control"))
	}

	// GET 未创建返回 data=null
	w = httptest.NewRecorder()
	req = httptest.NewRequest(http.MethodGet, "/api/keys", nil)
	req.Header.Set("X-User-ID", "42")
	r.ServeHTTP(w, req)
	if w.Code != http.StatusOK || w.Header().Get("Cache-Control") != "private, no-store" {
		t.Fatalf("empty GET status=%d cache=%q", w.Code, w.Header().Get("Cache-Control"))
	}
	var nullEnv response.EResponse[*EAPIKeyResponse]
	if err := json.Unmarshal(w.Body.Bytes(), &nullEnv); err != nil || nullEnv.Data != nil {
		t.Fatalf("expected null data, got body=%s err=%v", w.Body.String(), err)
	}

	// POST 创建返回 201 与完整 sign_secret
	w = httptest.NewRecorder()
	req = httptest.NewRequest(http.MethodPost, "/api/keys", nil)
	req.Header.Set("X-User-ID", "42")
	r.ServeHTTP(w, req)
	if w.Code != http.StatusCreated || w.Header().Get("Cache-Control") != "private, no-store" {
		t.Fatalf("POST status=%d cache=%q body=%s", w.Code, w.Header().Get("Cache-Control"), w.Body.String())
	}
	var createdEnv response.EResponse[EAPIKeyCreatedResponse]
	if err := json.Unmarshal(w.Body.Bytes(), &createdEnv); err != nil {
		t.Fatalf("decode created failed: %v", err)
	}
	if len(createdEnv.Data.SignSecret) != 64 {
		t.Fatalf("expected 64-char sign_secret, got %q", createdEnv.Data.SignSecret)
	}

	// GET 返回掩码
	w = httptest.NewRecorder()
	req = httptest.NewRequest(http.MethodGet, "/api/keys", nil)
	req.Header.Set("X-User-ID", "42")
	r.ServeHTTP(w, req)
	var getEnv response.EResponse[EAPIKeyResponse]
	if err := json.Unmarshal(w.Body.Bytes(), &getEnv); err != nil {
		t.Fatalf("decode get failed: %v", err)
	}
	if getEnv.Data.SignSecretMasked != MaskSignSecret(createdEnv.Data.SignSecret) {
		t.Fatalf("masked = %q, want %q", getEnv.Data.SignSecretMasked, MaskSignSecret(createdEnv.Data.SignSecret))
	}

	// POST /reset 返回 200 新密钥
	w = httptest.NewRecorder()
	req = httptest.NewRequest(http.MethodPost, "/api/keys/reset", nil)
	req.Header.Set("X-User-ID", "42")
	r.ServeHTTP(w, req)
	if w.Code != http.StatusOK || w.Header().Get("Cache-Control") != "private, no-store" {
		t.Fatalf("reset status=%d cache=%q", w.Code, w.Header().Get("Cache-Control"))
	}
	var resetEnv response.EResponse[EAPIKeyCreatedResponse]
	if err := json.Unmarshal(w.Body.Bytes(), &resetEnv); err != nil {
		t.Fatalf("decode reset failed: %v", err)
	}
	if resetEnv.Data.SignSecret == createdEnv.Data.SignSecret {
		t.Fatal("reset did not change sign_secret")
	}

	// DELETE 吊销返回 204
	w = httptest.NewRecorder()
	req = httptest.NewRequest(http.MethodDelete, "/api/keys", nil)
	req.Header.Set("X-User-ID", "42")
	r.ServeHTTP(w, req)
	if w.Code != http.StatusNoContent || w.Header().Get("Cache-Control") != "private, no-store" {
		t.Fatalf("delete status=%d cache=%q", w.Code, w.Header().Get("Cache-Control"))
	}

	// 吊销后 POST /reset 返回 422 KEY_REVOKED
	w = httptest.NewRecorder()
	req = httptest.NewRequest(http.MethodPost, "/api/keys/reset", nil)
	req.Header.Set("X-User-ID", "42")
	r.ServeHTTP(w, req)
	if w.Code != http.StatusUnprocessableEntity {
		t.Fatalf("reset revoked status=%d, want 422", w.Code)
	}
	var errEnv response.EResponse[any]
	_ = json.Unmarshal(w.Body.Bytes(), &errEnv)
	if errEnv.Code != CodeKeyRevoked {
		t.Fatalf("reset revoked code=%q, want %q", errEnv.Code, CodeKeyRevoked)
	}
}

func TestSDKAuthMiddleware(t *testing.T) {
	db := setupTestDB(t)
	_, rdb := setupTestRedis(t)
	svc := NewService(db)
	ctx := context.Background()

	key, err := svc.CreateKey(ctx, 7, "sdk")
	if err != nil {
		t.Fatalf("CreateKey failed: %v", err)
	}

	dailyLimit := 2
	cfg := DefaultConfig("demo")
	cfg.DailyCallLimit = &dailyLimit
	cfg.UsageUpdateSeconds = 60

	type testUser struct {
		ID   int64  `json:"id"`
		Name string `json:"name"`
	}

	userActive := true
	r := gin.New()
	r.Use(NewSDKAuthMiddleware(db, rdb, cfg, func(_ context.Context, userID int64) (any, error) {
		if !userActive {
			return nil, nil
		}
		return &testUser{ID: userID, Name: "alice"}, nil
	}))
	r.POST("/sdk/echo", func(c *gin.Context) {
		u, ok := SDKUserFromContext(c)
		if !ok {
			c.Status(http.StatusInternalServerError)
			return
		}
		raw, _ := io.ReadAll(c.Request.Body)
		c.JSON(http.StatusOK, gin.H{"user": u, "body": string(raw)})
	})

	signedReq := func(ak, sk, rawQuery, nonce string, body []byte, remoteAddr string) *http.Request {
		ts := strconv.FormatInt(time.Now().Unix(), 10)
		urlPath := "/sdk/echo"
		fullURL := urlPath
		if rawQuery != "" {
			fullURL += "?" + rawQuery
		}
		sig := SignRequest(sk, http.MethodPost, urlPath, NormalizeQuery(rawQuery), ts, nonce, body)
		req := httptest.NewRequest(http.MethodPost, fullURL, bytes.NewReader(body))
		req.RemoteAddr = remoteAddr
		req.Header.Set(headerAPIKey, ak)
		req.Header.Set(headerTimestamp, ts)
		req.Header.Set(headerNonce, nonce)
		req.Header.Set(headerSignature, sig)
		return req
	}

	// 1. 缺失或非法 Header 返回 422
	w := httptest.NewRecorder()
	badReq := httptest.NewRequest(http.MethodPost, "/sdk/echo", nil)
	badReq.Header.Set(headerTimestamp, "abc")
	badReq.Header.Set(headerSignature, "INVALID")
	r.ServeHTTP(w, badReq)
	if w.Code != http.StatusUnprocessableEntity {
		t.Fatalf("bad headers status=%d, want 422", w.Code)
	}

	// 2. 正常请求（query 乱序 + JSON body）成功且更新 last_used
	w = httptest.NewRecorder()
	r.ServeHTTP(w, signedReq(key.AccessKey, key.SignSecret, "b=2&a=1", "nonce-ok-1", []byte(`{"hello":"world"}`), "192.0.2.10:50000"))
	if w.Code != http.StatusOK {
		t.Fatalf("valid request status=%d body=%s", w.Code, w.Body.String())
	}
	if !strings.Contains(w.Body.String(), `"alice"`) || !strings.Contains(w.Body.String(), `{\"hello\":\"world\"}`) {
		t.Fatalf("unexpected response body: %s", w.Body.String())
	}

	reloaded, _ := svc.GetKey(ctx, 7, "sdk")
	if reloaded.LastUsedAt == nil || reloaded.LastUsedIP == nil || *reloaded.LastUsedIP != "192.0.2.10" {
		t.Fatalf("last_used not updated: at=%v ip=%v", reloaded.LastUsedAt, reloaded.LastUsedIP)
	}
	firstUsedAt := *reloaded.LastUsedAt

	// 3. Nonce 重放拒绝 401
	w = httptest.NewRecorder()
	r.ServeHTTP(w, signedReq(key.AccessKey, key.SignSecret, "b=2&a=1", "nonce-ok-1", []byte(`{"hello":"world"}`), "192.0.2.10:50000"))
	if w.Code != http.StatusUnauthorized {
		t.Fatalf("replay status=%d, want 401", w.Code)
	}

	// 4. 第二次有效请求成功，且在节流窗口内不更新 last_used_ip
	w = httptest.NewRecorder()
	r.ServeHTTP(w, signedReq(key.AccessKey, key.SignSecret, "a=1&b=2", "nonce-ok-2", []byte(`{"hello":"world"}`), "192.0.2.20:50001"))
	if w.Code != http.StatusOK {
		t.Fatalf("second request status=%d body=%s", w.Code, w.Body.String())
	}
	reloaded2, _ := svc.GetKey(ctx, 7, "sdk")
	if !reloaded2.LastUsedAt.Equal(firstUsedAt) || *reloaded2.LastUsedIP != "192.0.2.10" {
		t.Fatalf("usage update should be throttled within window: at=%v ip=%v", reloaded2.LastUsedAt, *reloaded2.LastUsedIP)
	}

	// 5. 第三次超过日限额 2 -> 返回 429 HTTP_429
	w = httptest.NewRecorder()
	r.ServeHTTP(w, signedReq(key.AccessKey, key.SignSecret, "", "nonce-ok-3", nil, "192.0.2.10:50002"))
	if w.Code != http.StatusTooManyRequests {
		t.Fatalf("rate limit status=%d, want 429 body=%s", w.Code, w.Body.String())
	}
	var errEnv response.EResponse[any]
	_ = json.Unmarshal(w.Body.Bytes(), &errEnv)
	if errEnv.Code != CodeTooManyRequests {
		t.Fatalf("rate limit code=%q, want %q", errEnv.Code, CodeTooManyRequests)
	}

	// 6. AK 级更高日限额覆盖全局，并校验 IP 白名单
	higherLimit := 10
	wl := `["198.51.100.0/24"]`
	db.Model(&EAPIKey{}).Where("id = ?", key.ID).Updates(map[string]any{
		"daily_call_limit": higherLimit,
		"ip_whitelist":     wl,
	})

	// 不在白名单 -> 401
	w = httptest.NewRecorder()
	r.ServeHTTP(w, signedReq(key.AccessKey, key.SignSecret, "", "nonce-wl-deny", nil, "192.0.2.10:50003"))
	if w.Code != http.StatusUnauthorized {
		t.Fatalf("ip not in whitelist status=%d, want 401", w.Code)
	}
	// 在白名单 -> 200
	w = httptest.NewRecorder()
	r.ServeHTTP(w, signedReq(key.AccessKey, key.SignSecret, "", "nonce-wl-allow", nil, "198.51.100.42:50004"))
	if w.Code != http.StatusOK {
		t.Fatalf("ip in whitelist status=%d, want 200 body=%s", w.Code, w.Body.String())
	}

	// 7. resolveUser 返回 nil -> 401
	userActive = false
	w = httptest.NewRecorder()
	r.ServeHTTP(w, signedReq(key.AccessKey, key.SignSecret, "", "nonce-user-nil", nil, "198.51.100.42:50005"))
	if w.Code != http.StatusUnauthorized {
		t.Fatalf("nil user status=%d, want 401", w.Code)
	}
	userActive = true

	// 8. 吊销后请求 -> 401
	if err := svc.RevokeKey(ctx, 7, "sdk"); err != nil {
		t.Fatalf("RevokeKey failed: %v", err)
	}
	w = httptest.NewRecorder()
	r.ServeHTTP(w, signedReq(key.AccessKey, key.SignSecret, "", "nonce-revoked", nil, "198.51.100.42:50006"))
	if w.Code != http.StatusUnauthorized {
		t.Fatalf("revoked key status=%d, want 401", w.Code)
	}
}

type trackingReadCloser struct {
	r          io.Reader
	readCalled bool
}

func (t *trackingReadCloser) Read(p []byte) (int, error) {
	t.readCalled = true
	return t.r.Read(p)
}

func (t *trackingReadCloser) Close() error { return nil }

func TestSDKAuthBodyReadOrderAndSizeLimit(t *testing.T) {
	db := setupTestDB(t)
	_, rdb := setupTestRedis(t)
	svc := NewService(db)
	ctx := context.Background()

	key, err := svc.CreateKey(ctx, 9, "sdk")
	if err != nil {
		t.Fatalf("CreateKey failed: %v", err)
	}
	wl := `["192.0.2.0/24"]`
	db.Model(&EAPIKey{}).Where("id = ?", key.ID).Update("ip_whitelist", wl)

	cfg := DefaultConfig("demo")
	cfg.MaxBodyBytes = 64

	r := gin.New()
	r.Use(NewSDKAuthMiddleware(db, rdb, cfg, func(_ context.Context, userID int64) (any, error) {
		return userID, nil
	}))
	r.POST("/sdk/upload", func(c *gin.Context) {
		c.Status(http.StatusOK)
	})

	dummySig := strings.Repeat("a", 64)
	nowTS := strconv.FormatInt(time.Now().Unix(), 10)
	expiredTS := strconv.FormatInt(time.Now().Unix()-3600, 10)

	// 1. 无效 X-Api-Key -> 401 且不读取 req.Body
	body1 := &trackingReadCloser{r: strings.NewReader("payload")}
	req := httptest.NewRequest(http.MethodPost, "/sdk/upload", body1)
	req.RemoteAddr = "192.0.2.10:1234"
	req.Header.Set(headerAPIKey, "AK_nonexistent_key")
	req.Header.Set(headerTimestamp, nowTS)
	req.Header.Set(headerNonce, "n-invalid-key")
	req.Header.Set(headerSignature, dummySig)
	w := httptest.NewRecorder()
	r.ServeHTTP(w, req)
	if w.Code != http.StatusUnauthorized {
		t.Fatalf("invalid api key status=%d, want 401", w.Code)
	}
	if body1.readCalled {
		t.Fatal("expected req.Body NOT to be read when X-Api-Key is invalid")
	}

	// 2. IP 不在白名单 -> 401 且不读取 req.Body
	body2 := &trackingReadCloser{r: strings.NewReader("payload")}
	req = httptest.NewRequest(http.MethodPost, "/sdk/upload", body2)
	req.RemoteAddr = "198.51.100.1:1234"
	req.Header.Set(headerAPIKey, key.AccessKey)
	req.Header.Set(headerTimestamp, nowTS)
	req.Header.Set(headerNonce, "n-ip-denied")
	req.Header.Set(headerSignature, dummySig)
	w = httptest.NewRecorder()
	r.ServeHTTP(w, req)
	if w.Code != http.StatusUnauthorized {
		t.Fatalf("ip denied status=%d, want 401", w.Code)
	}
	if body2.readCalled {
		t.Fatal("expected req.Body NOT to be read when IP is not in whitelist")
	}

	// 3. 时间戳超窗 -> 401 且不读取 req.Body
	body3 := &trackingReadCloser{r: strings.NewReader("payload")}
	req = httptest.NewRequest(http.MethodPost, "/sdk/upload", body3)
	req.RemoteAddr = "192.0.2.10:1234"
	req.Header.Set(headerAPIKey, key.AccessKey)
	req.Header.Set(headerTimestamp, expiredTS)
	req.Header.Set(headerNonce, "n-ts-expired")
	req.Header.Set(headerSignature, dummySig)
	w = httptest.NewRecorder()
	r.ServeHTTP(w, req)
	if w.Code != http.StatusUnauthorized {
		t.Fatalf("expired timestamp status=%d, want 401", w.Code)
	}
	if body3.readCalled {
		t.Fatal("expected req.Body NOT to be read when timestamp is out of window")
	}

	// 4. 超大请求体（含未知 ContentLength 流）-> 413 REQUEST_TOO_LARGE
	oversized := bytes.Repeat([]byte("x"), 65)
	sig := SignRequest(key.SignSecret, http.MethodPost, "/sdk/upload", "", nowTS, "n-oversized", oversized)
	req = httptest.NewRequest(http.MethodPost, "/sdk/upload", &trackingReadCloser{r: bytes.NewReader(oversized)})
	req.ContentLength = -1
	req.RemoteAddr = "192.0.2.10:1234"
	req.Header.Set(headerAPIKey, key.AccessKey)
	req.Header.Set(headerTimestamp, nowTS)
	req.Header.Set(headerNonce, "n-oversized")
	req.Header.Set(headerSignature, sig)
	w = httptest.NewRecorder()
	r.ServeHTTP(w, req)
	if w.Code != http.StatusRequestEntityTooLarge {
		t.Fatalf("oversized body status=%d, want 413 body=%s", w.Code, w.Body.String())
	}
	var errEnv response.EResponse[any]
	_ = json.Unmarshal(w.Body.Bytes(), &errEnv)
	if errEnv.Code != CodeRequestTooLarge {
		t.Fatalf("oversized body code=%q, want %q", errEnv.Code, CodeRequestTooLarge)
	}
}
