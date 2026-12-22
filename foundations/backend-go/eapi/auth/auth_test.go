package auth

import (
	"bytes"
	"context"
	"crypto/ecdsa"
	"crypto/elliptic"
	"crypto/rand"
	"crypto/rsa"
	"crypto/x509"
	"encoding/base64"
	"encoding/json"
	"encoding/pem"
	"fmt"
	"math/big"
	"net/http"
	"net/http/httptest"
	"strings"
	"sync"
	"sync/atomic"
	"testing"
	"time"

	"github.com/gin-gonic/gin"
	"github.com/glebarez/sqlite"
	"github.com/golang-jwt/jwt/v5"
	"github.com/google/uuid"
	"gorm.io/gorm"
	"gorm.io/gorm/logger"

	eapierrors "github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/errors"
)

const testJWTSecret = "test-auth-jwt-secret-must-be-at-least-32-bytes-long!"

func newTestDB(t *testing.T, useGoose bool) *gorm.DB {
	t.Helper()
	db, err := gorm.Open(sqlite.Open(":memory:"), &gorm.Config{
		Logger: logger.Default.LogMode(logger.Silent),
	})
	if err != nil {
		t.Fatalf("open sqlite: %v", err)
	}
	sqlDB, err := db.DB()
	if err != nil {
		t.Fatalf("db.DB(): %v", err)
	}
	sqlDB.SetMaxOpenConns(1)
	t.Cleanup(func() { _ = sqlDB.Close() })

	if useGoose {
		if err := Migrate(context.Background(), sqlDB, "sqlite"); err != nil {
			t.Fatalf("goose Migrate: %v", err)
		}
	} else {
		if err := AutoMigrate(db); err != nil {
			t.Fatalf("AutoMigrate: %v", err)
		}
	}
	return db
}

type memorySubjectStore struct {
	mu       sync.Mutex
	nextID   int
	subjects map[string]string
	emails   map[string]string
}

func newMemorySubjectStore() *memorySubjectStore {
	return &memorySubjectStore{
		subjects: make(map[string]string),
		emails:   make(map[string]string),
	}
}

func (s *memorySubjectStore) EnsureSubject(_ context.Context, _ *gorm.DB, reg ESubjectRegistration) (string, error) {
	s.mu.Lock()
	defer s.mu.Unlock()
	s.nextID++
	sub := fmt.Sprintf("user-%d", s.nextID)
	s.subjects[sub] = reg.Method
	if reg.Email != "" {
		s.emails[sub] = reg.Email
	}
	return sub, nil
}

func (s *memorySubjectStore) AdmitSubject(_ context.Context, _ *gorm.DB, subject string, _ string) error {
	s.mu.Lock()
	defer s.mu.Unlock()
	if _, ok := s.subjects[subject]; !ok {
		return newAuthError(http.StatusUnauthorized, CodeSessionInvalid, "主体不存在")
	}
	return nil
}

func (s *memorySubjectStore) UpdateSubjectEmail(_ context.Context, _ *gorm.DB, subject, newEmail string) error {
	s.mu.Lock()
	defer s.mu.Unlock()
	s.emails[subject] = newEmail
	return nil
}

type memoryCodeSender struct {
	mu    sync.Mutex
	codes map[string]string
	langs []string
}

func newMemoryCodeSender() *memoryCodeSender {
	return &memoryCodeSender{codes: make(map[string]string)}
}

func (s *memoryCodeSender) SendVerificationCode(_ context.Context, email, code, purpose, language string) error {
	s.mu.Lock()
	defer s.mu.Unlock()
	s.codes[purpose+":"+email] = code
	s.langs = append(s.langs, language)
	return nil
}

func (s *memoryCodeSender) lastCode(purpose, email string) string {
	s.mu.Lock()
	defer s.mu.Unlock()
	return s.codes[purpose+":"+email]
}

type mockExternalProvider struct {
	tokens map[string]*EExternalIdentity
}

func (m *mockExternalProvider) Verify(_ context.Context, credential string) (*EExternalIdentity, error) {
	if id, ok := m.tokens[credential]; ok {
		cp := *id
		return &cp, nil
	}
	return nil, newAuthError(http.StatusUnauthorized, CodeExternalTokenInvalid, "第三方凭据无效")
}

func assertAuthCode(t *testing.T, err error, wantCode string) {
	t.Helper()
	if err == nil {
		t.Fatalf("expected error code %q, got nil", wantCode)
	}
	ee, ok := eapierrors.As(err)
	if !ok {
		t.Fatalf("expected *EError with code %q, got %T: %v", wantCode, err, err)
	}
	if ee.Code != wantCode {
		t.Fatalf("error code = %q, want %q (msg=%q)", ee.Code, wantCode, ee.Message)
	}
}

func TestMigrations_GooseAndAutoMigrate(t *testing.T) {
	dbGoose := newTestDB(t, true)
	// 再次执行 Migrate 必须幂等。
	sqlDB, _ := dbGoose.DB()
	if err := Migrate(context.Background(), sqlDB, "sqlite"); err != nil {
		t.Fatalf("second Migrate should be idempotent: %v", err)
	}

	dbAuto := newTestDB(t, false)
	for _, m := range AllModels() {
		if !dbAuto.Migrator().HasTable(m) {
			t.Fatalf("AutoMigrate missing table for %T", m)
		}
	}
}

func TestJWTSessionBackend_IssueVerifyRotateAndReplayRevokesFamily(t *testing.T) {
	db := newTestDB(t, true)
	backend, err := NewJWTSessionBackend(db, EJWTSessionConfig{
		AppID:    "app-test",
		Secret:   testJWTSecret,
		Issuer:   "dwy-test",
		Audience: "dwy-clients",
	})
	if err != nil {
		t.Fatalf("NewJWTSessionBackend: %v", err)
	}

	ctx := context.Background()
	dev := uuid.NewString()
	issued, err := backend.Issue(ctx, db, EVerifiedIdentity{
		AppID:   "app-test",
		Subject: "user-1",
		Method:  MethodEmail,
	}, &dev)
	if err != nil {
		t.Fatalf("Issue: %v", err)
	}

	// String() 必须脱敏，不得泄露真实 JWT。
	if strings.Contains(issued.String(), issued.AccessToken) || strings.Contains(issued.String(), issued.RefreshToken) {
		t.Fatalf("ESessionTokens.String() leaked raw token: %s", issued.String())
	}

	p, err := backend.Verify(ctx, issued.AccessToken)
	if err != nil {
		t.Fatalf("Verify: %v", err)
	}
	if p.Subject != "user-1" || p.SessionID != issued.Principal.SessionID {
		t.Fatalf("unexpected principal: %+v", p)
	}

	// 正常轮换。
	rotated, err := backend.Refresh(ctx, issued.RefreshToken, nil)
	if err != nil {
		t.Fatalf("Refresh: %v", err)
	}
	if rotated.AccessToken == issued.AccessToken || rotated.RefreshToken == issued.RefreshToken {
		t.Fatalf("expected rotated tokens to differ")
	}

	// 旧 access token 应立即失效。
	if _, err := backend.Verify(ctx, issued.AccessToken); err == nil {
		t.Fatalf("expected old access token to fail verification")
	}
	// 新 access token 应有效。
	if _, err := backend.Verify(ctx, rotated.AccessToken); err != nil {
		t.Fatalf("new access token verify failed: %v", err)
	}

	// 重放已使用的旧 refresh token：必须拒绝并撤销整条会话家族（连带新 token 也失效）。
	_, err = backend.Refresh(ctx, issued.RefreshToken, nil)
	assertAuthCode(t, err, CodeSessionInvalid)

	_, err = backend.Verify(ctx, rotated.AccessToken)
	assertAuthCode(t, err, CodeSessionInvalid)

	_, err = backend.Refresh(ctx, rotated.RefreshToken, nil)
	assertAuthCode(t, err, CodeSessionInvalid)
}

func TestOIDCVerifiers_GoogleAndApple(t *testing.T) {
	privKey, err := rsa.GenerateKey(rand.Reader, 2048)
	if err != nil {
		t.Fatalf("rsa.GenerateKey: %v", err)
	}
	const kid = "test-kid-1"

	var srv *httptest.Server
	srv = httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		switch r.URL.Path {
		case "/.well-known/openid-configuration":
			_ = json.NewEncoder(w).Encode(map[string]any{
				"issuer":   srv.URL,
				"jwks_uri": srv.URL + "/jwks",
			})
		case "/jwks":
			_ = json.NewEncoder(w).Encode(map[string]any{
				"keys": []map[string]any{{
					"kty": "RSA",
					"use": "sig",
					"alg": "RS256",
					"kid": kid,
					"n":   base64.RawURLEncoding.EncodeToString(privKey.PublicKey.N.Bytes()),
					"e":   base64.RawURLEncoding.EncodeToString(big.NewInt(int64(privKey.PublicKey.E)).Bytes()),
				}},
			})
		default:
			http.NotFound(w, r)
		}
	}))
	defer srv.Close()

	signToken := func(claims jwt.MapClaims) string {
		tok := jwt.NewWithClaims(jwt.SigningMethodRS256, claims)
		tok.Header["kid"] = kid
		raw, err := tok.SignedString(privKey)
		if err != nil {
			t.Fatalf("sign token: %v", err)
		}
		return raw
	}

	now := time.Now().UTC()
	ctx := context.Background()

	// Google verifier with azp allowlist.
	gVerifier, err := NewGoogleOIDCVerifier(EGoogleOIDCConfig{
		ClientID:         "google-web-client",
		AllowedClientIDs: []string{"google-ios-client"},
		ProviderURL:      srv.URL,
		HTTPClient:       srv.Client(),
	})
	if err != nil {
		t.Fatalf("NewGoogleOIDCVerifier: %v", err)
	}

	validGoogleToken := signToken(jwt.MapClaims{
		"iss":            srv.URL,
		"aud":            "google-web-client",
		"azp":            "google-ios-client",
		"sub":            "google-sub-123",
		"email":          "alice@gmail.com",
		"email_verified": true,
		"name":           "Alice",
		"exp":            now.Add(10 * time.Minute).Unix(),
		"iat":            now.Unix(),
	})
	id, err := gVerifier.Verify(ctx, validGoogleToken)
	if err != nil {
		t.Fatalf("Google Verify valid: %v", err)
	}
	if id.Issuer != GoogleIssuer || id.Subject != "google-sub-123" || id.Email != "alice@gmail.com" {
		t.Fatalf("unexpected google identity: %+v", id)
	}

	// Unverified email must not be returned.
	unverifiedGoogleToken := signToken(jwt.MapClaims{
		"iss":            srv.URL,
		"aud":            "google-web-client",
		"azp":            "google-ios-client",
		"sub":            "google-sub-456",
		"email":          "bob@gmail.com",
		"email_verified": false,
		"exp":            now.Add(10 * time.Minute).Unix(),
	})
	id2, err := gVerifier.Verify(ctx, unverifiedGoogleToken)
	if err != nil {
		t.Fatalf("Google Verify unverified email: %v", err)
	}
	if id2.Email != "" {
		t.Fatalf("expected empty email when email_verified=false, got %q", id2.Email)
	}

	// Bad azp must fail.
	badAZPToken := signToken(jwt.MapClaims{
		"iss": srv.URL,
		"aud": "google-web-client",
		"azp": "unauthorized-client",
		"sub": "google-sub-789",
		"exp": now.Add(10 * time.Minute).Unix(),
	})
	_, err = gVerifier.Verify(ctx, badAZPToken)
	assertAuthCode(t, err, CodeGoogleTokenInvalid)

	// Apple verifier with nonce check.
	aVerifier, err := NewAppleOIDCVerifier(EAppleOIDCConfig{
		ClientID:    "com.dwy.app",
		ProviderURL: srv.URL,
		HTTPClient:  srv.Client(),
	})
	if err != nil {
		t.Fatalf("NewAppleOIDCVerifier: %v", err)
	}

	appleToken := signToken(jwt.MapClaims{
		"iss":            srv.URL,
		"aud":            "com.dwy.app",
		"sub":            "001234.abcdef.5678",
		"nonce":          "nonce-xyz",
		"email":          "priv@privaterelay.appleid.com",
		"email_verified": "true",
		"exp":            now.Add(10 * time.Minute).Unix(),
	})
	aID, err := aVerifier.VerifyWithNonce(ctx, appleToken, "nonce-xyz")
	if err != nil {
		t.Fatalf("Apple VerifyWithNonce: %v", err)
	}
	if aID.Issuer != AppleIssuer || aID.Subject != "001234.abcdef.5678" || aID.Email != "priv@privaterelay.appleid.com" {
		t.Fatalf("unexpected apple identity: %+v", aID)
	}
	_, err = aVerifier.VerifyWithNonce(ctx, appleToken, "wrong-nonce")
	assertAuthCode(t, err, CodeAppleTokenInvalid)
}

type fakeAppleUpstream struct {
	mu            sync.Mutex
	exchangeRes   *EAppleTokenExchangeResult
	identity      *EExternalIdentity
	revokedTokens []string
	notification  *EAppleNotificationClaims
}

func (f *fakeAppleUpstream) ExchangeCode(_ context.Context, _ string) (*EAppleTokenExchangeResult, error) {
	return f.exchangeRes, nil
}

func (f *fakeAppleUpstream) VerifyIDToken(_ context.Context, _, expectedNonce string) (*EExternalIdentity, error) {
	if expectedNonce == "" {
		return nil, newAuthError(http.StatusUnauthorized, CodeAppleTokenInvalid, "missing nonce")
	}
	cp := *f.identity
	return &cp, nil
}

func (f *fakeAppleUpstream) RevokeToken(_ context.Context, refreshToken, _ string) error {
	f.mu.Lock()
	defer f.mu.Unlock()
	f.revokedTokens = append(f.revokedTokens, refreshToken)
	return nil
}

func (f *fakeAppleUpstream) VerifyNotification(_ context.Context, _ string) (*EAppleNotificationClaims, error) {
	return f.notification, nil
}

func TestAppleAuthService_ChallengeLoginNotificationAndRevocation(t *testing.T) {
	db := newTestDB(t, true)
	store := newMemorySubjectStore()
	sessions, err := NewJWTSessionBackend(db, EJWTSessionConfig{
		AppID:    "app-test",
		Secret:   testJWTSecret,
		Issuer:   "dwy-test",
		Audience: "dwy-clients",
	})
	if err != nil {
		t.Fatalf("NewJWTSessionBackend: %v", err)
	}
	rt, err := NewAuthRuntime(ERuntimeConfig{
		AppID:          "app-test",
		DB:             db,
		Subjects:       store,
		SessionBackend: sessions,
	})
	if err != nil {
		t.Fatalf("NewAuthRuntime: %v", err)
	}

	ecKey, err := ecdsa.GenerateKey(elliptic.P256(), rand.Reader)
	if err != nil {
		t.Fatalf("ecdsa.GenerateKey: %v", err)
	}
	pkcs8, err := x509.MarshalPKCS8PrivateKey(ecKey)
	if err != nil {
		t.Fatalf("MarshalPKCS8PrivateKey: %v", err)
	}
	pemKey := string(pem.EncodeToMemory(&pem.Block{Type: "PRIVATE KEY", Bytes: pkcs8}))
	encKey := make([]byte, 32)
	_, _ = rand.Read(encKey)

	// AES-GCM 加解密自检。
	ct, err := EncryptAESGCM(encKey, "apple-refresh-secret")
	if err != nil {
		t.Fatalf("EncryptAESGCM: %v", err)
	}
	pt, err := DecryptAESGCM(encKey, ct)
	if err != nil || pt != "apple-refresh-secret" {
		t.Fatalf("DecryptAESGCM got (%q, %v)", pt, err)
	}

	upstream := &fakeAppleUpstream{
		exchangeRes: &EAppleTokenExchangeResult{IDToken: "id-tok-1", RefreshToken: "apple-rt-1"},
		identity:    &EExternalIdentity{Issuer: AppleIssuer, Subject: "apple-sub-001", Email: "u@icloud.com"},
		notification: &EAppleNotificationClaims{
			JTI:             "notif-jti-1",
			Issuer:          AppleIssuer,
			ExternalSubject: "apple-sub-001",
			EventType:       "consent-revoked",
			EventTime:       time.Now().Unix(),
		},
	}

	appleSvc, err := NewAppleAuthService(rt, EAppleSignInConfig{
		ClientID:           "com.dwy.ios",
		TeamID:             "TEAM123456",
		KeyID:              "KEY1234567",
		PrivateKeyPEM:      pemKey,
		TokenEncryptionKey: encKey,
	}, upstream)
	if err != nil {
		t.Fatalf("NewAppleAuthService: %v", err)
	}

	ctx := context.Background()
	ch, err := appleSvc.CreateChallenge(ctx, "login", nil, "127.0.0.1")
	if err != nil {
		t.Fatalf("CreateChallenge: %v", err)
	}

	tokens, err := appleSvc.Login(ctx, ch.ChallengeID, "id-tok-1", "auth-code-1", nil, "Apple User", "127.0.0.1", "")
	if err != nil {
		t.Fatalf("Apple Login: %v", err)
	}
	if _, err := rt.Verify(ctx, tokens.AccessToken); err != nil {
		t.Fatalf("Verify after Apple login: %v", err)
	}

	// 1) 注销准备 + 后台撤销任务处理（此时 grant 仍存在，应入队并成功撤销）。
	if err := db.Transaction(func(tx *gorm.DB) error {
		ids, err := appleSvc.PrepareDelete(ctx, tx, tokens.Principal.Subject)
		if err != nil {
			return err
		}
		if len(ids) != 1 {
			return fmt.Errorf("expected 1 revocation job, got %d", len(ids))
		}
		return nil
	}); err != nil {
		t.Fatalf("PrepareDelete: %v", err)
	}
	n, err := appleSvc.ProcessRevocations(ctx, 10)
	if err != nil {
		t.Fatalf("ProcessRevocations: %v", err)
	}
	if n != 1 || len(upstream.revokedTokens) != 1 || upstream.revokedTokens[0] != "apple-rt-1" {
		t.Fatalf("expected 1 revoked token apple-rt-1, got count=%d tokens=%v", n, upstream.revokedTokens)
	}

	// 2) S2S consent-revoked 通知：重新登录后测试撤销该用户全部会话，重复投递同一 jti 必须幂等。
	upstream.identity.Subject = "apple-sub-002"
	upstream.notification.ExternalSubject = "apple-sub-002"
	ch2, err := appleSvc.CreateChallenge(ctx, "login", nil, "127.0.0.1")
	if err != nil {
		t.Fatalf("CreateChallenge 2: %v", err)
	}
	tokens2, err := appleSvc.Login(ctx, ch2.ChallengeID, "id-tok-2", "auth-code-2", nil, "Apple User 2", "127.0.0.1", "")
	if err != nil {
		t.Fatalf("Apple Login 2: %v", err)
	}
	dup1, err := appleSvc.HandleNotification(ctx, "signed-notif-payload")
	if err != nil || dup1 {
		t.Fatalf("HandleNotification: dup=%v err=%v", dup1, err)
	}
	dup2, err := appleSvc.HandleNotification(ctx, "signed-notif-payload")
	if err != nil || !dup2 {
		t.Fatalf("duplicate HandleNotification must return duplicate=true, got dup=%v err=%v", dup2, err)
	}
	_, err = rt.Verify(ctx, tokens2.AccessToken)
	assertAuthCode(t, err, CodeSessionInvalid)
}

func TestAuthRuntime_FullLifecycleAndRoutes(t *testing.T) {
	gin.SetMode(gin.TestMode)
	db := newTestDB(t, true)
	store := newMemorySubjectStore()
	sender := newMemoryCodeSender()
	sessions, err := NewJWTSessionBackend(db, EJWTSessionConfig{
		AppID:    "app-test",
		Secret:   testJWTSecret,
		Issuer:   "dwy-test",
		Audience: "dwy-clients",
	})
	if err != nil {
		t.Fatalf("NewJWTSessionBackend: %v", err)
	}
	googleMock := &mockExternalProvider{
		tokens: map[string]*EExternalIdentity{
			"good-google-token": {
				Issuer:      GoogleIssuer,
				Subject:     "g-sub-999",
				Email:       "user@gmail.com",
				DisplayName: "Tester",
			},
		},
	}

	rt, err := NewAuthRuntime(ERuntimeConfig{
		AppID:          "app-test",
		DB:             db,
		Subjects:       store,
		SessionBackend: sessions,
		EmailSender:    sender,
		EmailConfig: &EEmailAuthConfig{
			ChallengeSecret:     testJWTSecret,
			EnforceCommonDomain: true,
		},
		Providers: map[string]ExternalIdentityProvider{
			"google": googleMock,
		},
	})
	if err != nil {
		t.Fatalf("NewAuthRuntime: %v", err)
	}

	ctx := context.Background()

	// 1. 非常见邮箱域名必须被拦截（422 EMAIL_DOMAIN_NOT_ALLOWED）。
	_, err = rt.SendEmailCode(ctx, "spam@temp-disposable-xyz.invalid", PurposeRegister, "10.0.0.1", "zh-CN")
	assertAuthCode(t, err, "EMAIL_DOMAIN_NOT_ALLOWED")

	// 2. 通过 Gin 路由端到端注册与登录。
	router := gin.New()
	authGroup := router.Group("/api/v1/auth")
	binding := InstallRuntimeRoutes(authGroup, rt, WithProfileLoader(func(_ context.Context, p EAuthPrincipal) (any, error) {
		return map[string]string{"id": p.Subject}, nil
	}))
	router.GET("/api/v1/me", binding.RequirePrincipal, func(c *gin.Context) {
		p, _ := PrincipalFromContext(c)
		c.JSON(http.StatusOK, gin.H{"subject": p.Subject})
	})

	doJSON := func(method, path string, body any, bearer string) *httptest.ResponseRecorder {
		var buf bytes.Buffer
		if body != nil {
			_ = json.NewEncoder(&buf).Encode(body)
		}
		req := httptest.NewRequest(method, path, &buf)
		req.Header.Set("Content-Type", "application/json")
		req.Header.Set("Accept-Language", "en-US,en;q=0.9")
		if bearer != "" {
			req.Header.Set("Authorization", "Bearer "+bearer)
		}
		w := httptest.NewRecorder()
		router.ServeHTTP(w, req)
		return w
	}

	// Capabilities check + no-store header.
	w := doJSON(http.MethodGet, "/api/v1/auth/capabilities", nil, "")
	if w.Code != http.StatusOK || w.Header().Get("Cache-Control") != "no-store" {
		t.Fatalf("capabilities failed: status=%d cache-control=%q body=%s", w.Code, w.Header().Get("Cache-Control"), w.Body.String())
	}

	// Send register code.
	w = doJSON(http.MethodPost, "/api/v1/auth/email/code", map[string]any{
		"email":   "Alice@Gmail.com",
		"purpose": "register",
	}, "")
	if w.Code != http.StatusOK {
		t.Fatalf("send code failed: status=%d body=%s", w.Code, w.Body.String())
	}
	var codeResp struct {
		Data EEmailCodeChallenge `json:"data"`
	}
	_ = json.Unmarshal(w.Body.Bytes(), &codeResp)
	code := sender.lastCode(PurposeRegister, "alice@gmail.com")
	if len(code) != 6 {
		t.Fatalf("expected 6-digit code, got %q", code)
	}

	// Register.
	w = doJSON(http.MethodPost, "/api/v1/auth/register", map[string]any{
		"email":        "alice@gmail.com",
		"password":     "StrongPass1234!",
		"code":         code,
		"challenge_id": codeResp.Data.ChallengeID,
	}, "")
	if w.Code != http.StatusOK {
		t.Fatalf("register failed: status=%d body=%s", w.Code, w.Body.String())
	}
	var authResp struct {
		Data struct {
			AccessToken  string            `json:"access_token"`
			RefreshToken string            `json:"refresh_token"`
			User         map[string]string `json:"user"`
		} `json:"data"`
	}
	_ = json.Unmarshal(w.Body.Bytes(), &authResp)
	if authResp.Data.AccessToken == "" || authResp.Data.User["id"] == "" {
		t.Fatalf("register returned empty token/user: %s", w.Body.String())
	}

	// Access protected endpoint.
	w = doJSON(http.MethodGet, "/api/v1/me", nil, authResp.Data.AccessToken)
	if w.Code != http.StatusOK {
		t.Fatalf("/me failed: status=%d body=%s", w.Code, w.Body.String())
	}

	// Malformed Authorization header must return 401.
	badReq := httptest.NewRequest(http.MethodGet, "/api/v1/me", nil)
	badReq.Header.Set("Authorization", "Basic abc")
	badW := httptest.NewRecorder()
	router.ServeHTTP(badW, badReq)
	if badW.Code != http.StatusUnauthorized {
		t.Fatalf("expected 401 for bad Authorization scheme, got %d", badW.Code)
	}

	// List identities.
	w = doJSON(http.MethodGet, "/api/v1/auth/identities", nil, authResp.Data.AccessToken)
	if w.Code != http.StatusOK || !strings.Contains(w.Body.String(), "alice@gmail.com") {
		t.Fatalf("identities failed: status=%d body=%s", w.Code, w.Body.String())
	}

	// Attempting to unlink the only login method must fail with LAST_CREDENTIAL.
	w = doJSON(http.MethodPost, "/api/v1/auth/identity/unlink", map[string]any{
		"kind":  "email",
		"value": "alice@gmail.com",
		"reauthentication": map[string]any{
			"method":     "email",
			"identifier": "alice@gmail.com",
			"password":   "StrongPass1234!",
		},
	}, authResp.Data.AccessToken)
	if w.Code != http.StatusConflict || !strings.Contains(w.Body.String(), CodeLastCredential) {
		t.Fatalf("expected 409 LAST_CREDENTIAL, got status=%d body=%s", w.Code, w.Body.String())
	}

	// Bind username + bind Google external identity.
	w = doJSON(http.MethodPost, "/api/v1/auth/username/bind", map[string]any{
		"username": "alice_dev",
		"password": "StrongPass1234!",
	}, authResp.Data.AccessToken)
	if w.Code != http.StatusOK {
		t.Fatalf("bind username failed: status=%d body=%s", w.Code, w.Body.String())
	}

	w = doJSON(http.MethodPost, "/api/v1/auth/external/bind", map[string]any{
		"provider":   "google",
		"credential": "good-google-token",
		"reauthentication": map[string]any{
			"method":     "email",
			"identifier": "alice@gmail.com",
			"password":   "StrongPass1234!",
		},
	}, authResp.Data.AccessToken)
	if w.Code != http.StatusOK {
		t.Fatalf("bind google failed: status=%d body=%s", w.Code, w.Body.String())
	}

	// Issue a reauth proof before changing password, then confirm password change invalidates that proof.
	staleProof, err := rt.Authenticate(ctx, MethodEmail, "alice@gmail.com", "StrongPass1234!", "", "127.0.0.1", AuthPurposeEmailUpdate)
	if err != nil {
		t.Fatalf("Authenticate for proof: %v", err)
	}

	// Change password -> invalidates all old sessions and bumps credential_version.
	w = doJSON(http.MethodPost, "/api/v1/auth/password/change", map[string]any{
		"old_password": "StrongPass1234!",
		"new_password": "NewStrongPass5678!",
	}, authResp.Data.AccessToken)
	if w.Code != http.StatusOK {
		t.Fatalf("change password failed: status=%d body=%s", w.Code, w.Body.String())
	}

	// Old access token must now be revoked.
	w = doJSON(http.MethodGet, "/api/v1/me", nil, authResp.Data.AccessToken)
	if w.Code != http.StatusUnauthorized {
		t.Fatalf("expected 401 after password change, got %d", w.Code)
	}

	// Login with username and new password.
	w = doJSON(http.MethodPost, "/api/v1/auth/username/login", map[string]any{
		"username": "alice_dev",
		"password": "NewStrongPass5678!",
	}, "")
	if w.Code != http.StatusOK {
		t.Fatalf("username login failed: status=%d body=%s", w.Code, w.Body.String())
	}
	var loginResp struct {
		Data struct {
			AccessToken  string `json:"access_token"`
			RefreshToken string `json:"refresh_token"`
		} `json:"data"`
	}
	_ = json.Unmarshal(w.Body.Bytes(), &loginResp)

	principal, err := rt.Verify(ctx, loginResp.Data.AccessToken)
	if err != nil {
		t.Fatalf("Verify new token: %v", err)
	}

	// Stale proof created before password change must be rejected.
	_, err = rt.SendEmailUpdateCode(ctx, *principal, "alice2@gmail.com", *staleProof, "127.0.0.1", "zh-CN")
	assertAuthCode(t, err, CodeReauthenticationInvalid)

	// Email update end-to-end with fresh reauthentication.
	w = doJSON(http.MethodPost, "/api/v1/auth/email/update/code", map[string]any{
		"email": "alice2@gmail.com",
		"reauthentication": map[string]any{
			"method":     "email",
			"identifier": "alice@gmail.com",
			"password":   "NewStrongPass5678!",
		},
	}, loginResp.Data.AccessToken)
	if w.Code != http.StatusOK {
		t.Fatalf("email update code failed: status=%d body=%s", w.Code, w.Body.String())
	}
	var updCodeResp struct {
		Data EEmailCodeChallenge `json:"data"`
	}
	_ = json.Unmarshal(w.Body.Bytes(), &updCodeResp)
	updCode := sender.lastCode(PurposeEmailUpdate, "alice2@gmail.com")

	w = doJSON(http.MethodPost, "/api/v1/auth/email/update", map[string]any{
		"email":        "alice2@gmail.com",
		"code":         updCode,
		"challenge_id": updCodeResp.Data.ChallengeID,
	}, loginResp.Data.AccessToken)
	if w.Code != http.StatusOK {
		t.Fatalf("email update failed: status=%d body=%s", w.Code, w.Body.String())
	}
	var updResp struct {
		Data struct {
			AccessToken string `json:"access_token"`
		} `json:"data"`
	}
	_ = json.Unmarshal(w.Body.Bytes(), &updResp)

	// DeleteAccount removes identifiers, external identities, and revokes sessions.
	updPrincipal, err := rt.Verify(ctx, updResp.Data.AccessToken)
	if err != nil {
		t.Fatalf("Verify after email update: %v", err)
	}
	if err := rt.DeleteAccount(ctx, *updPrincipal, nil); err != nil {
		t.Fatalf("DeleteAccount: %v", err)
	}
	_, err = rt.Verify(ctx, updResp.Data.AccessToken)
	assertAuthCode(t, err, CodeSessionInvalid)

	// Bad challenge UUID validation check.
	w = doJSON(http.MethodPost, "/api/v1/auth/password/reset", map[string]any{
		"email":        "alice2@gmail.com",
		"password":     "ResetStrongPass99!",
		"code":         "123456",
		"challenge_id": uuid.NewString(),
	}, "")
	if w.Code != http.StatusBadRequest {
		t.Fatalf("expected 400 for invalid reset code, got status=%d body=%s", w.Code, w.Body.String())
	}

	// Oversized request body must return 413 via server.BindJSON MaxBytesError mapping.
	hugeJSON := `{"email":"` + strings.Repeat("a", 200*1024) + `"}`
	hugeReq := httptest.NewRequest(http.MethodPost, "/api/v1/auth/login", strings.NewReader(hugeJSON))
	hugeReq.Header.Set("Content-Type", "application/json")
	hugeW := httptest.NewRecorder()
	router.ServeHTTP(hugeW, hugeReq)
	if hugeW.Code != http.StatusRequestEntityTooLarge {
		t.Fatalf("expected 413 for oversized auth body, got status=%d body=%s", hugeW.Code, hugeW.Body.String())
	}
}

func TestOIDC_UnknownKIDOnlyRefreshWithCooldownAndNoLockIO(t *testing.T) {
	key1, err := rsa.GenerateKey(rand.Reader, 2048)
	if err != nil {
		t.Fatalf("rsa key1: %v", err)
	}
	key2, err := rsa.GenerateKey(rand.Reader, 2048)
	if err != nil {
		t.Fatalf("rsa key2: %v", err)
	}

	var discoveryHits atomic.Int32
	var jwksHits atomic.Int32
	var serveKey2 atomic.Bool

	encodeKey := func(k *rsa.PrivateKey, kid string) map[string]any {
		return map[string]any{
			"kty": "RSA",
			"use": "sig",
			"alg": "RS256",
			"kid": kid,
			"n":   base64.RawURLEncoding.EncodeToString(k.PublicKey.N.Bytes()),
			"e":   base64.RawURLEncoding.EncodeToString(big.NewInt(int64(k.PublicKey.E)).Bytes()),
		}
	}

	var srv *httptest.Server
	srv = httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		switch r.URL.Path {
		case "/.well-known/openid-configuration":
			discoveryHits.Add(1)
			_ = json.NewEncoder(w).Encode(map[string]any{
				"issuer":   srv.URL,
				"jwks_uri": srv.URL + "/jwks",
			})
		case "/jwks":
			jwksHits.Add(1)
			keys := []map[string]any{encodeKey(key1, "kid-1")}
			if serveKey2.Load() {
				keys = append(keys, encodeKey(key2, "kid-2"))
			}
			_ = json.NewEncoder(w).Encode(map[string]any{"keys": keys})
		default:
			http.NotFound(w, r)
		}
	}))
	defer srv.Close()

	var clockMu sync.Mutex
	curNow := time.Date(2026, 12, 22, 10, 0, 0, 0, time.UTC)
	clock := func() time.Time {
		clockMu.Lock()
		defer clockMu.Unlock()
		return curNow
	}

	verifier, err := NewGoogleOIDCVerifier(EGoogleOIDCConfig{
		ClientID:    "google-client-1",
		ProviderURL: srv.URL,
		HTTPClient:  srv.Client(),
		Now:         clock,
	})
	if err != nil {
		t.Fatalf("NewGoogleOIDCVerifier: %v", err)
	}

	sign := func(k *rsa.PrivateKey, kid string, claims jwt.MapClaims) string {
		tok := jwt.NewWithClaims(jwt.SigningMethodRS256, claims)
		tok.Header["kid"] = kid
		s, err := tok.SignedString(k)
		if err != nil {
			t.Fatalf("sign: %v", err)
		}
		return s
	}

	ctx := context.Background()
	validTok1 := sign(key1, "kid-1", jwt.MapClaims{
		"iss": srv.URL,
		"aud": "google-client-1",
		"sub": "sub-1",
		"exp": curNow.Add(10 * time.Minute).Unix(),
	})
	if _, err := verifier.Verify(ctx, validTok1); err != nil {
		t.Fatalf("initial verify: %v", err)
	}
	if discoveryHits.Load() != 1 || jwksHits.Load() != 1 {
		t.Fatalf("expected 1 discovery & 1 jwks hit after warmup, got %d/%d", discoveryHits.Load(), jwksHits.Load())
	}

	// 1. 连续 20 次畸形 / 过期 / 受众错误 token 不得触发任何额外 Discovery 或 JWKS 请求。
	expiredTok := sign(key1, "kid-1", jwt.MapClaims{
		"iss": srv.URL,
		"aud": "google-client-1",
		"sub": "sub-1",
		"exp": curNow.Add(-5 * time.Minute).Unix(),
	})
	wrongAudTok := sign(key1, "kid-1", jwt.MapClaims{
		"iss": srv.URL,
		"aud": "other-client",
		"sub": "sub-1",
		"exp": curNow.Add(10 * time.Minute).Unix(),
	})
	badTokens := []string{"not-a-jwt", "a.b.c", expiredTok, wrongAudTok}
	for i := range 20 {
		_, err := verifier.Verify(ctx, badTokens[i%len(badTokens)])
		assertAuthCode(t, err, CodeGoogleTokenInvalid)
	}
	if discoveryHits.Load() != 1 || jwksHits.Load() != 1 {
		t.Fatalf("malformed/expired/wrong-aud tokens must not trigger refresh; got discovery=%d jwks=%d",
			discoveryHits.Load(), jwksHits.Load())
	}

	// 2. 真实未知 kid（不存在的 kid-missing）只触发 1 次强制刷新；冷却期内（30s 内）再次命中未知 kid 不再刷上游。
	unknownTok := sign(key2, "kid-missing", jwt.MapClaims{
		"iss": srv.URL,
		"aud": "google-client-1",
		"sub": "sub-unknown",
		"exp": curNow.Add(10 * time.Minute).Unix(),
	})
	for range 5 {
		_, err := verifier.Verify(ctx, unknownTok)
		assertAuthCode(t, err, CodeGoogleTokenInvalid)
	}
	if discoveryHits.Load() != 2 || jwksHits.Load() != 2 {
		t.Fatalf("expected exactly 1 cooldown-guarded refresh (total 2/2), got discovery=%d jwks=%d",
			discoveryHits.Load(), jwksHits.Load())
	}

	// 3. 超过冷却期（+31s）后上游已发布 kid-2，验签触发刷新并成功。
	serveKey2.Store(true)
	clockMu.Lock()
	curNow = curNow.Add(31 * time.Second)
	clockMu.Unlock()

	rotatedTok := sign(key2, "kid-2", jwt.MapClaims{
		"iss": srv.URL,
		"aud": "google-client-1",
		"sub": "sub-rotated",
		"exp": clock().Add(10 * time.Minute).Unix(),
	})
	id, err := verifier.Verify(ctx, rotatedTok)
	if err != nil || id.Subject != "sub-rotated" {
		t.Fatalf("expected rotated kid-2 token to succeed after cooldown, got id=%+v err=%v", id, err)
	}
	if discoveryHits.Load() != 3 || jwksHits.Load() != 3 {
		t.Fatalf("expected 3/3 hits after post-cooldown key rotation, got discovery=%d jwks=%d",
			discoveryHits.Load(), jwksHits.Load())
	}
}

func TestAppleUpstream_VerifyNotificationRejectsStaleAndFutureTimestamps(t *testing.T) {
	rsaKey, err := rsa.GenerateKey(rand.Reader, 2048)
	if err != nil {
		t.Fatalf("rsa key: %v", err)
	}
	const kid = "apple-notif-kid"

	var srv *httptest.Server
	srv = httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		switch r.URL.Path {
		case "/.well-known/openid-configuration":
			_ = json.NewEncoder(w).Encode(map[string]any{
				"issuer":   srv.URL,
				"jwks_uri": srv.URL + "/jwks",
			})
		case "/jwks":
			_ = json.NewEncoder(w).Encode(map[string]any{
				"keys": []map[string]any{{
					"kty": "RSA",
					"use": "sig",
					"alg": "RS256",
					"kid": kid,
					"n":   base64.RawURLEncoding.EncodeToString(rsaKey.PublicKey.N.Bytes()),
					"e":   base64.RawURLEncoding.EncodeToString(big.NewInt(int64(rsaKey.PublicKey.E)).Bytes()),
				}},
			})
		default:
			http.NotFound(w, r)
		}
	}))
	defer srv.Close()

	ecKey, _ := ecdsa.GenerateKey(elliptic.P256(), rand.Reader)
	pkcs8, _ := x509.MarshalPKCS8PrivateKey(ecKey)
	pemKey := string(pem.EncodeToMemory(&pem.Block{Type: "PRIVATE KEY", Bytes: pkcs8}))
	encKey := make([]byte, 32)
	_, _ = rand.Read(encKey)

	fixedNow := time.Date(2026, 12, 22, 10, 0, 0, 0, time.UTC)
	upstream, err := newDefaultAppleUpstream(EAppleSignInConfig{
		ClientID:           "com.dwy.ios",
		TeamID:             "TEAM123456",
		KeyID:              "KEY1234567",
		PrivateKeyPEM:      pemKey,
		TokenEncryptionKey: encKey,
		BaseURL:            srv.URL,
		HTTPClient:         srv.Client(),
	}, ecKey, func() time.Time { return fixedNow })
	if err != nil {
		t.Fatalf("newDefaultAppleUpstream: %v", err)
	}

	signNotif := func(iat int64, eventTime int64, includeIAT bool) string {
		evJSON, _ := json.Marshal(map[string]any{
			"type":       "consent-revoked",
			"sub":        "apple-sub-replay",
			"event_time": eventTime,
		})
		claims := jwt.MapClaims{
			"iss":    srv.URL,
			"aud":    "com.dwy.ios",
			"jti":    uuid.NewString(),
			"events": string(evJSON),
		}
		if includeIAT {
			claims["iat"] = iat
		}
		tok := jwt.NewWithClaims(jwt.SigningMethodRS256, claims)
		tok.Header["kid"] = kid
		s, err := tok.SignedString(rsaKey)
		if err != nil {
			t.Fatalf("sign notif: %v", err)
		}
		return s
	}

	ctx := context.Background()
	// 1. 合法近期通知通过。
	if _, err := upstream.VerifyNotification(ctx, signNotif(fixedNow.Unix()-60, fixedNow.Unix()-60, true)); err != nil {
		t.Fatalf("valid recent notification failed: %v", err)
	}
	// 2. 缺失 iat 被拒。
	_, err = upstream.VerifyNotification(ctx, signNotif(0, fixedNow.Unix(), false))
	assertAuthCode(t, err, CodeAppleTokenInvalid)
	// 3. 超过 7 天最大通知寿命的重放载荷（iat 过期）被拒。
	staleTS := fixedNow.Unix() - appleNotificationMaxAge - 60
	_, err = upstream.VerifyNotification(ctx, signNotif(staleTS, fixedNow.Unix(), true))
	assertAuthCode(t, err, CodeAppleTokenInvalid)
	// 4. event_time 过期（> 7 天）被拒。
	_, err = upstream.VerifyNotification(ctx, signNotif(fixedNow.Unix(), staleTS, true))
	assertAuthCode(t, err, CodeAppleTokenInvalid)
	// 5. 超前未来超过 5 分钟（iat 或 event_time）被拒。
	futureTS := fixedNow.Unix() + appleNotificationMaxSkew + 60
	_, err = upstream.VerifyNotification(ctx, signNotif(futureTS, fixedNow.Unix(), true))
	assertAuthCode(t, err, CodeAppleTokenInvalid)
	_, err = upstream.VerifyNotification(ctx, signNotif(fixedNow.Unix(), futureTS, true))
	assertAuthCode(t, err, CodeAppleTokenInvalid)
}

func TestRuntime_ConcurrentCodeAttemptsAndRateLimitErrorCodes(t *testing.T) {
	db := newTestDB(t, true)
	store := newMemorySubjectStore()
	sender := newMemoryCodeSender()
	sessions, err := NewJWTSessionBackend(db, EJWTSessionConfig{
		AppID:    "app-test",
		Secret:   testJWTSecret,
		Issuer:   "dwy-test",
		Audience: "dwy-clients",
	})
	if err != nil {
		t.Fatalf("NewJWTSessionBackend: %v", err)
	}

	rt, err := NewAuthRuntime(ERuntimeConfig{
		AppID:          "app-test",
		DB:             db,
		Subjects:       store,
		SessionBackend: sessions,
		EmailSender:    sender,
		EmailConfig: &EEmailAuthConfig{
			ChallengeSecret: testJWTSecret,
			MaxAttempts:     3,
		},
		Limits: &EAuthLimits{
			LoginIP:       2,
			LoginIdentity: 2,
			SendIP:        1,
			SendEmail:     1,
			VerifyIP:      100,
			VerifyEmail:   100,
		},
	})
	if err != nil {
		t.Fatalf("NewAuthRuntime: %v", err)
	}

	ctx := context.Background()
	ch, err := rt.SendEmailCode(ctx, "race@gmail.com", PurposeRegister, "10.9.9.1", "zh-CN")
	if err != nil {
		t.Fatalf("SendEmailCode: %v", err)
	}
	realCode := sender.lastCode(PurposeRegister, "race@gmail.com")
	wrongCode := "000000"
	if realCode == wrongCode {
		wrongCode = "999999"
	}

	// 1. 并发 10 个协程用错误码猜码，单挑战 attempts 不得突破 MaxAttempts(3)，且之后用正确码也必须被拒绝。
	var wg sync.WaitGroup
	for range 10 {
		wg.Add(1)
		go func() {
			defer wg.Done()
			_ = rt.recordCodeAttempt(ctx, "race@gmail.com", PurposeRegister, wrongCode, ch.ChallengeID, "10.9.9.2")
		}()
	}
	wg.Wait()

	var row EAuthEmailChallenge
	if err := db.Where("app_id = ? AND id = ?", "app-test", ch.ChallengeID).First(&row).Error; err != nil {
		t.Fatalf("query challenge: %v", err)
	}
	if row.Attempts != 3 {
		t.Fatalf("expected attempts capped at MaxAttempts=3, got %d", row.Attempts)
	}
	err = rt.recordCodeAttempt(ctx, "race@gmail.com", PurposeRegister, realCode, ch.ChallengeID, "10.9.9.2")
	assertAuthCode(t, err, CodeEmailCodeInvalid)

	// 2. 邮箱发码限流返回 CodeEmailRateLimited；非邮箱登录限流返回 CodeAuthRateLimited。
	_, err = rt.SendEmailCode(ctx, "second@gmail.com", PurposeRegister, "10.9.9.1", "zh-CN")
	assertAuthCode(t, err, CodeEmailRateLimited)

	for range 2 {
		_, _ = rt.Login(ctx, MethodUsername, "nobody_user", "WrongPassword123!", "", nil, "10.9.9.9", "")
	}
	_, err = rt.Login(ctx, MethodUsername, "nobody_user", "WrongPassword123!", "", nil, "10.9.9.9", "")
	assertAuthCode(t, err, CodeAuthRateLimited)
}
