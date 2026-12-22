package security

import (
	"crypto/ecdsa"
	"crypto/elliptic"
	"crypto/rand"
	"crypto/rsa"
	"crypto/x509"
	"encoding/pem"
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

func TestJWTManager_AudienceKeyIDAndRawClaims(t *testing.T) {
	mgr, err := NewJWTManager(EJWTConfig{
		Secret:   testJWTSecret,
		Issuer:   "dwy-auth",
		Audience: "adbox",
		KeyID:    "hs-k1",
	})
	if err != nil {
		t.Fatalf("NewJWTManager failed: %v", err)
	}

	tok, err := mgr.SignAccess("user-42", nil)
	if err != nil {
		t.Fatalf("SignAccess failed: %v", err)
	}
	parsed, _, err := jwt.NewParser().ParseUnverified(tok, &EClaims{})
	if err != nil {
		t.Fatalf("ParseUnverified failed: %v", err)
	}
	if parsed.Header["kid"] != "hs-k1" {
		t.Fatalf("expected kid hs-k1, got %v", parsed.Header["kid"])
	}

	claims, err := mgr.Verify(tok, TokenTypeAccess)
	if err != nil {
		t.Fatalf("Verify failed: %v", err)
	}
	if len(claims.Audience) != 1 || claims.Audience[0] != "adbox" {
		t.Fatalf("expected audience adbox, got %v", claims.Audience)
	}

	otherAudMgr, err := NewJWTManager(EJWTConfig{
		Secret:   testJWTSecret,
		Issuer:   "dwy-auth",
		Audience: "rightflow",
	})
	if err != nil {
		t.Fatalf("NewJWTManager otherAud failed: %v", err)
	}
	if _, err := otherAudMgr.Verify(tok, TokenTypeAccess); !errors.Is(err, ErrInvalidToken) {
		t.Fatalf("expected ErrInvalidToken on audience mismatch, got %v", err)
	}

	rawToken, err := mgr.SignWithClaims(jwt.MapClaims{
		"sub": "u-1",
		"sid": "s-1",
	}, 5*time.Minute)
	if err != nil {
		t.Fatalf("SignWithClaims failed: %v", err)
	}
	rawClaims, err := mgr.VerifyRaw(rawToken, "sub", "sid")
	if err != nil {
		t.Fatalf("VerifyRaw failed: %v", err)
	}
	if rawClaims["sid"] != "s-1" {
		t.Fatalf("unexpected sid: %v", rawClaims["sid"])
	}
	if _, err := mgr.VerifyRaw(rawToken, "missing_claim"); !errors.Is(err, ErrInvalidToken) {
		t.Fatalf("expected ErrInvalidToken for missing required claim, got %v", err)
	}
}

func TestECJWTManager_SignVerifyAndKeyRotation(t *testing.T) {
	priv1, err := ecdsa.GenerateKey(elliptic.P256(), rand.Reader)
	if err != nil {
		t.Fatalf("generate key1 failed: %v", err)
	}
	priv2, err := ecdsa.GenerateKey(elliptic.P256(), rand.Reader)
	if err != nil {
		t.Fatalf("generate key2 failed: %v", err)
	}
	p384Key, err := ecdsa.GenerateKey(elliptic.P384(), rand.Reader)
	if err != nil {
		t.Fatalf("generate p384 key failed: %v", err)
	}

	// 构造校验
	if _, err := NewECJWTManager(EECJWTConfig{}); err == nil {
		t.Fatal("expected error when neither PrivateKey nor VerifyKeys provided")
	}
	if _, err := NewECJWTManager(EECJWTConfig{PrivateKey: p384Key}); err == nil {
		t.Fatal("expected error for non-P256 private key")
	}
	if _, err := NewECJWTManager(EECJWTConfig{VerifyKeys: map[string]*ecdsa.PublicKey{"k": &p384Key.PublicKey}}); err == nil {
		t.Fatal("expected error for non-P256 verify key")
	}

	issuer1, err := NewECJWTManager(EECJWTConfig{
		PrivateKey: priv1,
		KeyID:      "k1",
		Issuer:     "dwy-auth",
		Audience:   "adbox",
	})
	if err != nil {
		t.Fatalf("NewECJWTManager issuer1 failed: %v", err)
	}
	issuer2, err := NewECJWTManager(EECJWTConfig{
		PrivateKey: priv2,
		KeyID:      "k2",
		Issuer:     "dwy-auth",
		Audience:   "adbox",
	})
	if err != nil {
		t.Fatalf("NewECJWTManager issuer2 failed: %v", err)
	}

	// 仅验签实例（多公钥按 kid 轮换）
	verifierOnly, err := NewECJWTManager(EECJWTConfig{
		VerifyKeys: map[string]*ecdsa.PublicKey{
			"k1": &priv1.PublicKey,
			"k2": &priv2.PublicKey,
		},
		Issuer:   "dwy-auth",
		Audience: "adbox",
	})
	if err != nil {
		t.Fatalf("NewECJWTManager verifierOnly failed: %v", err)
	}
	if _, err := verifierOnly.SignAccess("u-1", nil); err == nil {
		t.Fatal("expected error when signing without private key")
	}

	tok1, err := issuer1.SignAccess("user-1", map[string]any{"role": "owner"})
	if err != nil {
		t.Fatalf("issuer1.SignAccess failed: %v", err)
	}
	tok2, err := issuer2.SignRefresh("user-2")
	if err != nil {
		t.Fatalf("issuer2.SignRefresh failed: %v", err)
	}

	c1, err := verifierOnly.Verify(tok1, TokenTypeAccess)
	if err != nil || c1.Subject != "user-1" || c1.Extra["role"] != "owner" {
		t.Fatalf("verify tok1 failed: claims=%+v err=%v", c1, err)
	}
	c2, err := verifierOnly.Verify(tok2, TokenTypeRefresh)
	if err != nil || c2.Subject != "user-2" {
		t.Fatalf("verify tok2 failed: claims=%+v err=%v", c2, err)
	}
	if _, err := verifierOnly.Verify(tok2, TokenTypeAccess); !errors.Is(err, ErrTokenTypeMismatch) {
		t.Fatalf("expected ErrTokenTypeMismatch, got %v", err)
	}

	// 未知 kid 拒绝
	unknownIssuer, err := NewECJWTManager(EECJWTConfig{
		PrivateKey: priv1,
		KeyID:      "unknown-kid",
		Issuer:     "dwy-auth",
		Audience:   "adbox",
	})
	if err != nil {
		t.Fatalf("NewECJWTManager unknownIssuer failed: %v", err)
	}
	unknownTok, err := unknownIssuer.SignAccess("user-1", nil)
	if err != nil {
		t.Fatalf("unknownIssuer.SignAccess failed: %v", err)
	}
	if _, err := verifierOnly.Verify(unknownTok, TokenTypeAccess); !errors.Is(err, ErrInvalidToken) {
		t.Fatalf("expected ErrInvalidToken for unknown kid, got %v", err)
	}

	// HS256 跨算法攻击必须被 ES256 验签器拒绝
	hsMgr, err := NewJWTManager(EJWTConfig{Secret: testJWTSecret, Issuer: "dwy-auth", Audience: "adbox", KeyID: "k1"})
	if err != nil {
		t.Fatalf("NewJWTManager failed: %v", err)
	}
	hsTok, err := hsMgr.SignAccess("user-1", nil)
	if err != nil {
		t.Fatalf("hsMgr.SignAccess failed: %v", err)
	}
	if _, err := verifierOnly.Verify(hsTok, TokenTypeAccess); !errors.Is(err, ErrInvalidToken) {
		t.Fatalf("expected ErrInvalidToken for HS256 token on ES256 verifier, got %v", err)
	}

	// SignWithClaims + VerifyRaw
	rawTok, err := issuer1.SignWithClaims(jwt.MapClaims{"sub": "user-9", "did": "dev-1"}, 2*time.Minute)
	if err != nil {
		t.Fatalf("issuer1.SignWithClaims failed: %v", err)
	}
	rawClaims, err := verifierOnly.VerifyRaw(rawTok, "sub", "did")
	if err != nil || rawClaims["did"] != "dev-1" {
		t.Fatalf("VerifyRaw failed: claims=%+v err=%v", rawClaims, err)
	}
	if _, err := verifierOnly.VerifyRaw(rawTok, "absent"); !errors.Is(err, ErrInvalidToken) {
		t.Fatalf("expected ErrInvalidToken for missing required claim, got %v", err)
	}
}

func TestParseECKeyPEM(t *testing.T) {
	priv, err := ecdsa.GenerateKey(elliptic.P256(), rand.Reader)
	if err != nil {
		t.Fatalf("generate P-256 key failed: %v", err)
	}

	pkcs8DER, err := x509.MarshalPKCS8PrivateKey(priv)
	if err != nil {
		t.Fatalf("marshal PKCS8 failed: %v", err)
	}
	pkcs8PEM := pem.EncodeToMemory(&pem.Block{Type: "PRIVATE KEY", Bytes: pkcs8DER})
	parsedPKCS8, err := ParseECPrivateKeyPEM(pkcs8PEM)
	if err != nil || !parsedPKCS8.Equal(priv) {
		t.Fatalf("ParseECPrivateKeyPEM PKCS8 failed: %v", err)
	}

	sec1DER, err := x509.MarshalECPrivateKey(priv)
	if err != nil {
		t.Fatalf("marshal SEC1 failed: %v", err)
	}
	sec1PEM := pem.EncodeToMemory(&pem.Block{Type: "EC PRIVATE KEY", Bytes: sec1DER})
	parsedSEC1, err := ParseECPrivateKeyPEM(sec1PEM)
	if err != nil || !parsedSEC1.Equal(priv) {
		t.Fatalf("ParseECPrivateKeyPEM SEC1 failed: %v", err)
	}

	pubDER, err := x509.MarshalPKIXPublicKey(&priv.PublicKey)
	if err != nil {
		t.Fatalf("marshal PKIX pub failed: %v", err)
	}
	pubPEM := pem.EncodeToMemory(&pem.Block{Type: "PUBLIC KEY", Bytes: pubDER})
	parsedPub, err := ParseECPublicKeyPEM(pubPEM)
	if err != nil || !parsedPub.Equal(&priv.PublicKey) {
		t.Fatalf("ParseECPublicKeyPEM failed: %v", err)
	}

	// 非法 PEM 及非 P-256 拒绝
	if _, err := ParseECPrivateKeyPEM([]byte("not pem")); err == nil {
		t.Fatal("expected error for invalid private PEM")
	}
	if _, err := ParseECPublicKeyPEM([]byte("not pem")); err == nil {
		t.Fatal("expected error for invalid public PEM")
	}

	p384, _ := ecdsa.GenerateKey(elliptic.P384(), rand.Reader)
	p384PrivDER, _ := x509.MarshalPKCS8PrivateKey(p384)
	if _, err := ParseECPrivateKeyPEM(pem.EncodeToMemory(&pem.Block{Type: "PRIVATE KEY", Bytes: p384PrivDER})); err == nil {
		t.Fatal("expected error for P-384 private key")
	}
	p384PubDER, _ := x509.MarshalPKIXPublicKey(&p384.PublicKey)
	if _, err := ParseECPublicKeyPEM(pem.EncodeToMemory(&pem.Block{Type: "PUBLIC KEY", Bytes: p384PubDER})); err == nil {
		t.Fatal("expected error for P-384 public key")
	}
}
