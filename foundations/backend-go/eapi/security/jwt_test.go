package security

import (
	"crypto/rand"
	"crypto/rsa"
	"errors"
	"strings"
	"testing"
	"time"

	"github.com/golang-jwt/jwt/v5"
)

const testJWTSecret = "0123456789abcdef0123456789abcdef"

func TestNewJWTManager_RejectsShortSecret(t *testing.T) {
	cases := []struct {
		name   string
		secret string
	}{
		{name: "empty", secret: ""},
		{name: "too short", secret: strings.Repeat("a", MinJWTSecretLen-1)},
	}

	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			mgr, err := NewJWTManager(EJWTConfig{Secret: tc.secret})
			if err == nil {
				t.Fatalf("expected error for secret len %d, got nil", len(tc.secret))
			}
			if mgr != nil {
				t.Fatalf("expected nil manager on error, got %v", mgr)
			}
		})
	}
}

func TestNewJWTManager_Defaults(t *testing.T) {
	mgr, err := NewJWTManager(EJWTConfig{Secret: testJWTSecret})
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}

	tokenStr, err := mgr.SignAccess("user-1", nil)
	if err != nil {
		t.Fatalf("SignAccess failed: %v", err)
	}

	claims, err := mgr.Verify(tokenStr, TokenTypeAccess)
	if err != nil {
		t.Fatalf("Verify failed: %v", err)
	}
	if claims.Issuer != "dwyeapi" {
		t.Fatalf("expected default issuer dwyeapi, got %q", claims.Issuer)
	}
	if claims.IssuedAt == nil || claims.ExpiresAt == nil {
		t.Fatalf("expected IssuedAt and ExpiresAt to be set")
	}
	ttl := claims.ExpiresAt.Time.Sub(claims.IssuedAt.Time)
	if ttl != 30*time.Minute {
		t.Fatalf("expected default access TTL 30m, got %v", ttl)
	}

	refreshStr, err := mgr.SignRefresh("user-1")
	if err != nil {
		t.Fatalf("SignRefresh failed: %v", err)
	}
	refreshClaims, err := mgr.Verify(refreshStr, TokenTypeRefresh)
	if err != nil {
		t.Fatalf("Verify refresh failed: %v", err)
	}
	refreshTTL := refreshClaims.ExpiresAt.Time.Sub(refreshClaims.IssuedAt.Time)
	if refreshTTL != 7*24*time.Hour {
		t.Fatalf("expected default refresh TTL 7d, got %v", refreshTTL)
	}
}

func TestJWTManager_RejectsEmptySubject(t *testing.T) {
	mgr, err := NewJWTManager(EJWTConfig{Secret: testJWTSecret})
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}

	if _, err := mgr.SignAccess("", map[string]any{"role": "admin"}); err == nil {
		t.Fatal("expected error for empty subject in SignAccess")
	}
	if _, err := mgr.SignRefresh(""); err == nil {
		t.Fatal("expected error for empty subject in SignRefresh")
	}
}

func TestJWTManager_SignAccessAndVerifyRoundTrip(t *testing.T) {
	mgr, err := NewJWTManager(EJWTConfig{
		Secret:         testJWTSecret,
		Issuer:         "custom-issuer",
		AccessTokenTTL: 10 * time.Minute,
	})
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}

	extra := map[string]any{
		"role":      "admin",
		"tenant_id": float64(42),
	}
	tokenStr, err := mgr.SignAccess("user-123", extra)
	if err != nil {
		t.Fatalf("SignAccess failed: %v", err)
	}

	claims, err := mgr.Verify(tokenStr, TokenTypeAccess)
	if err != nil {
		t.Fatalf("Verify failed: %v", err)
	}
	if claims.Subject != "user-123" {
		t.Fatalf("expected subject user-123, got %q", claims.Subject)
	}
	if claims.Issuer != "custom-issuer" {
		t.Fatalf("expected issuer custom-issuer, got %q", claims.Issuer)
	}
	if claims.TokenType != TokenTypeAccess {
		t.Fatalf("expected token type %q, got %q", TokenTypeAccess, claims.TokenType)
	}
	if claims.Extra["role"] != "admin" {
		t.Fatalf("expected extra role=admin, got %v", claims.Extra["role"])
	}
	if claims.Extra["tenant_id"] != float64(42) {
		t.Fatalf("expected extra tenant_id=42, got %v", claims.Extra["tenant_id"])
	}

	// 不传 expectedType 或传空字符串也应校验通过
	if _, err := mgr.Verify(tokenStr); err != nil {
		t.Fatalf("Verify without expectedType failed: %v", err)
	}
	if _, err := mgr.Verify(tokenStr, ""); err != nil {
		t.Fatalf("Verify with empty expectedType failed: %v", err)
	}
}

func TestJWTManager_SignRefreshAndVerify(t *testing.T) {
	mgr, err := NewJWTManager(EJWTConfig{
		Secret:          testJWTSecret,
		RefreshTokenTTL: 2 * time.Hour,
	})
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}

	tokenStr, err := mgr.SignRefresh("user-999")
	if err != nil {
		t.Fatalf("SignRefresh failed: %v", err)
	}

	claims, err := mgr.Verify(tokenStr, TokenTypeRefresh)
	if err != nil {
		t.Fatalf("Verify failed: %v", err)
	}
	if claims.Subject != "user-999" {
		t.Fatalf("expected subject user-999, got %q", claims.Subject)
	}
	if claims.TokenType != TokenTypeRefresh {
		t.Fatalf("expected token type %q, got %q", TokenTypeRefresh, claims.TokenType)
	}
	if claims.Extra != nil {
		t.Fatalf("expected nil extra for refresh token, got %v", claims.Extra)
	}
}

func TestJWTManager_Verify_TokenTypeMismatch(t *testing.T) {
	mgr, err := NewJWTManager(EJWTConfig{Secret: testJWTSecret})
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}

	refreshToken, err := mgr.SignRefresh("user-1")
	if err != nil {
		t.Fatalf("SignRefresh failed: %v", err)
	}

	_, err = mgr.Verify(refreshToken, TokenTypeAccess)
	if !errors.Is(err, ErrTokenTypeMismatch) {
		t.Fatalf("expected ErrTokenTypeMismatch, got %v", err)
	}

	accessToken, err := mgr.SignAccess("user-1", nil)
	if err != nil {
		t.Fatalf("SignAccess failed: %v", err)
	}

	_, err = mgr.Verify(accessToken, TokenTypeRefresh)
	if !errors.Is(err, ErrTokenTypeMismatch) {
		t.Fatalf("expected ErrTokenTypeMismatch, got %v", err)
	}
}

func TestJWTManager_Verify_ExpiredToken(t *testing.T) {
	mgr, err := NewJWTManager(EJWTConfig{Secret: testJWTSecret})
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}

	past := time.Now().Add(-2 * time.Minute)
	claims := EClaims{
		TokenType: TokenTypeAccess,
		RegisteredClaims: jwt.RegisteredClaims{
			Subject:   "user-1",
			Issuer:    "dwyeapi",
			IssuedAt:  jwt.NewNumericDate(past.Add(-time.Minute)),
			ExpiresAt: jwt.NewNumericDate(past),
		},
	}
	tokenStr, err := jwt.NewWithClaims(jwt.SigningMethodHS256, claims).SignedString([]byte(testJWTSecret))
	if err != nil {
		t.Fatalf("sign expired token failed: %v", err)
	}

	_, err = mgr.Verify(tokenStr, TokenTypeAccess)
	if !errors.Is(err, ErrExpiredToken) {
		t.Fatalf("expected ErrExpiredToken, got %v", err)
	}
}

func TestJWTManager_Verify_SecurityAttacksAndInvalidTokens(t *testing.T) {
	mgr, err := NewJWTManager(EJWTConfig{Secret: testJWTSecret})
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}

	otherMgr, err := NewJWTManager(EJWTConfig{
		Secret: "fedcba9876543210fedcba9876543210",
	})
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}

	validToken, err := mgr.SignAccess("user-1", nil)
	if err != nil {
		t.Fatalf("SignAccess failed: %v", err)
	}

	wrongKeyToken, err := otherMgr.SignAccess("user-1", nil)
	if err != nil {
		t.Fatalf("otherMgr.SignAccess failed: %v", err)
	}

	// 篡改签名段首字节（避免仅改动 Base64url 末位 2bit 填充位导致解码字节不变）
	parts := strings.Split(validToken, ".")
	if len(parts) != 3 || len(parts[2]) == 0 {
		t.Fatalf("unexpected jwt format: %q", validToken)
	}
	sigFirst := byte('A')
	if parts[2][0] == 'A' {
		sigFirst = 'B'
	}
	tampered := parts[0] + "." + parts[1] + "." + string(sigFirst) + parts[2][1:]

	// alg: none 攻击
	now := time.Now()
	noneClaims := EClaims{
		TokenType: TokenTypeAccess,
		RegisteredClaims: jwt.RegisteredClaims{
			Subject:   "user-1",
			Issuer:    "dwyeapi",
			IssuedAt:  jwt.NewNumericDate(now),
			ExpiresAt: jwt.NewNumericDate(now.Add(10 * time.Minute)),
		},
	}
	noneToken, err := jwt.NewWithClaims(jwt.SigningMethodNone, noneClaims).SignedString(jwt.UnsafeAllowNoneSignatureType)
	if err != nil {
		t.Fatalf("sign alg=none token failed: %v", err)
	}

	// HS384 算法混淆攻击
	hs384Token, err := jwt.NewWithClaims(jwt.SigningMethodHS384, noneClaims).SignedString([]byte(testJWTSecret))
	if err != nil {
		t.Fatalf("sign HS384 token failed: %v", err)
	}

	// RS256 非对称算法攻击
	rsaKey, err := rsa.GenerateKey(rand.Reader, 2048)
	if err != nil {
		t.Fatalf("generate rsa key failed: %v", err)
	}
	rs256Token, err := jwt.NewWithClaims(jwt.SigningMethodRS256, noneClaims).SignedString(rsaKey)
	if err != nil {
		t.Fatalf("sign RS256 token failed: %v", err)
	}

	// 缺少 exp 声明
	noExpClaims := EClaims{
		TokenType: TokenTypeAccess,
		RegisteredClaims: jwt.RegisteredClaims{
			Subject:  "user-1",
			Issuer:   "dwyeapi",
			IssuedAt: jwt.NewNumericDate(now),
		},
	}
	noExpToken, err := jwt.NewWithClaims(jwt.SigningMethodHS256, noExpClaims).SignedString([]byte(testJWTSecret))
	if err != nil {
		t.Fatalf("sign no-exp token failed: %v", err)
	}

	// Issuer 不匹配
	wrongIssuerMgr, err := NewJWTManager(EJWTConfig{
		Secret: testJWTSecret,
		Issuer: "other-issuer",
	})
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	wrongIssuerToken, err := wrongIssuerMgr.SignAccess("user-1", nil)
	if err != nil {
		t.Fatalf("wrongIssuerMgr.SignAccess failed: %v", err)
	}
	expiredWrongIssuerClaims := EClaims{
		TokenType: TokenTypeAccess,
		RegisteredClaims: jwt.RegisteredClaims{
			Subject:   "user-1",
			Issuer:    "other-issuer",
			IssuedAt:  jwt.NewNumericDate(now.Add(-2 * time.Hour)),
			ExpiresAt: jwt.NewNumericDate(now.Add(-time.Hour)),
		},
	}
	expiredWrongIssuerToken, err := jwt.NewWithClaims(jwt.SigningMethodHS256, expiredWrongIssuerClaims).SignedString([]byte(testJWTSecret))
	if err != nil {
		t.Fatalf("sign expiredWrongIssuerToken failed: %v", err)
	}

	cases := []struct {
		name  string
		token string
	}{
		{name: "empty token", token: ""},
		{name: "malformed token", token: "not.a.jwt"},
		{name: "wrong secret", token: wrongKeyToken},
		{name: "tampered signature", token: tampered},
		{name: "alg none attack", token: noneToken},
		{name: "HS384 algorithm rejected", token: hs384Token},
		{name: "RS256 algorithm rejected", token: rs256Token},
		{name: "missing exp claim", token: noExpToken},
		{name: "wrong issuer", token: wrongIssuerToken},
		{name: "expired and wrong issuer", token: expiredWrongIssuerToken},
	}

	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			_, err := mgr.Verify(tc.token, TokenTypeAccess)
			if !errors.Is(err, ErrInvalidToken) {
				t.Fatalf("expected ErrInvalidToken for %s, got %v", tc.name, err)
			}
		})
	}
}
