package auth

import (
	"context"
	"crypto"
	"crypto/ecdsa"
	"crypto/elliptic"
	"crypto/rsa"
	"crypto/subtle"
	"encoding/base64"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"math/big"
	"net/http"
	"strings"
	"sync"
	"time"

	"github.com/golang-jwt/jwt/v5"
)

const (
	// GoogleIssuer 是 Google OIDC 官方规范签发者。
	GoogleIssuer = "https://accounts.google.com"
	// AppleIssuer 是 Apple Sign-In 官方规范签发者。
	AppleIssuer = "https://appleid.apple.com"

	defaultJWKSCacheTTL        = 5 * time.Minute
	defaultJWKSForceRefreshMin = 30 * time.Second
	maxOIDCResponseBody        = 1 << 20 // 1 MiB
)

var (
	errOIDCProviderUnavailable = errors.New("oidc provider unavailable")
	errOIDCTokenInvalid        = errors.New("oidc token invalid")
	errUnknownKID              = errors.New("oidc unknown kid")
)

type jwkKey struct {
	Kty string `json:"kty"`
	Kid string `json:"kid"`
	Use string `json:"use"`
	Alg string `json:"alg"`
	N   string `json:"n"`
	E   string `json:"e"`
	Crv string `json:"crv"`
	X   string `json:"x"`
	Y   string `json:"y"`
}

func (k jwkKey) toPublicKey() (crypto.PublicKey, error) {
	switch k.Kty {
	case "RSA":
		nb, err := base64.RawURLEncoding.DecodeString(k.N)
		if err != nil || len(nb) == 0 {
			return nil, errors.New("invalid rsa n")
		}
		eb, err := base64.RawURLEncoding.DecodeString(k.E)
		if err != nil || len(eb) == 0 {
			return nil, errors.New("invalid rsa e")
		}
		n := new(big.Int).SetBytes(nb)
		e := int(new(big.Int).SetBytes(eb).Int64())
		if e <= 1 {
			return nil, errors.New("invalid rsa exponent")
		}
		return &rsa.PublicKey{N: n, E: e}, nil
	case "EC":
		var curve elliptic.Curve
		switch k.Crv {
		case "P-256":
			curve = elliptic.P256()
		case "P-384":
			curve = elliptic.P384()
		case "P-521":
			curve = elliptic.P521()
		default:
			return nil, fmt.Errorf("unsupported ec curve %q", k.Crv)
		}
		xb, err := base64.RawURLEncoding.DecodeString(k.X)
		if err != nil || len(xb) == 0 {
			return nil, errors.New("invalid ec x")
		}
		yb, err := base64.RawURLEncoding.DecodeString(k.Y)
		if err != nil || len(yb) == 0 {
			return nil, errors.New("invalid ec y")
		}
		x := new(big.Int).SetBytes(xb)
		y := new(big.Int).SetBytes(yb)
		if !curve.IsOnCurve(x, y) {
			return nil, errors.New("ec key not on curve")
		}
		return &ecdsa.PublicKey{Curve: curve, X: x, Y: y}, nil
	default:
		return nil, fmt.Errorf("unsupported jwk kty %q", k.Kty)
	}
}

type jwksRefreshCall struct {
	done chan struct{}
	err  error
}

type oidcJWKSClient struct {
	providerURL string
	httpClient  *http.Client
	now         func() time.Time

	mu                sync.Mutex
	jwksURI           string
	keys              map[string]crypto.PublicKey
	fetchedAt         time.Time
	lastForceRefresh  time.Time
	refreshInFlight   *jwksRefreshCall
}

func newOIDCJWKSClient(providerURL string, httpClient *http.Client, now func() time.Time) *oidcJWKSClient {
	if now == nil {
		now = time.Now
	}
	return &oidcJWKSClient{
		providerURL: strings.TrimRight(providerURL, "/"),
		httpClient:  httpClient,
		now:         now,
	}
}

func (c *oidcJWKSClient) verifyToken(ctx context.Context, rawToken, clientID string, allowedIssuers []string) (jwt.MapClaims, error) {
	return c.verifyClaims(ctx, rawToken, clientID, allowedIssuers, true)
}

func (c *oidcJWKSClient) verifyClaims(ctx context.Context, rawToken, clientID string, allowedIssuers []string, requireExp bool) (jwt.MapClaims, error) {
	// 先确保发现文档和 JWKS 至少可用，区分上游不可用（503）与令牌无效（401）。
	if err := c.ensureKeys(ctx, false); err != nil {
		return nil, errOIDCProviderUnavailable
	}

	opts := []jwt.ParserOption{
		jwt.WithValidMethods([]string{"RS256", "RS384", "RS512", "ES256", "ES384", "ES512"}),
		jwt.WithAudience(clientID),
		jwt.WithTimeFunc(c.now),
	}
	if requireExp {
		opts = append(opts, jwt.WithExpirationRequired())
	}

	parseWithKey := func() (jwt.MapClaims, error) {
		claims := jwt.MapClaims{}
		tok, err := jwt.ParseWithClaims(rawToken, claims, func(token *jwt.Token) (any, error) {
			kid, _ := token.Header["kid"].(string)
			key, ok := c.lookupKey(kid)
			if !ok {
				return nil, errUnknownKID
			}
			return key, nil
		}, opts...)
		if err != nil {
			if errors.Is(err, errUnknownKID) {
				return nil, errUnknownKID
			}
			return nil, errOIDCTokenInvalid
		}
		if !tok.Valid {
			return nil, errOIDCTokenInvalid
		}
		return claims, nil
	}

	claims, err := parseWithKey()
	if errors.Is(err, errUnknownKID) {
		// 仅当明确遇到未知 kid 时受冷却间隔保护地触发一次强制刷新，畸形/过期/受众错误绝不触发刷新。
		if refreshErr := c.ensureKeys(ctx, true); refreshErr != nil {
			return nil, errOIDCProviderUnavailable
		}
		claims, err = parseWithKey()
		if err != nil {
			return nil, errOIDCTokenInvalid
		}
	} else if err != nil {
		return nil, errOIDCTokenInvalid
	}

	iss, _ := claims.GetIssuer()
	matched := false
	for _, allowed := range allowedIssuers {
		if iss == allowed {
			matched = true
			break
		}
	}
	if !matched {
		return nil, errOIDCTokenInvalid
	}
	return claims, nil
}

func (c *oidcJWKSClient) lookupKey(kid string) (crypto.PublicKey, bool) {
	c.mu.Lock()
	defer c.mu.Unlock()
	if kid != "" {
		k, ok := c.keys[kid]
		return k, ok
	}
	if len(c.keys) == 1 {
		for _, k := range c.keys {
			return k, true
		}
	}
	return nil, false
}

func (c *oidcJWKSClient) ensureKeys(ctx context.Context, force bool) error {
	for {
		c.mu.Lock()
		now := c.now()
		if !force && len(c.keys) > 0 && now.Sub(c.fetchedAt) < defaultJWKSCacheTTL {
			c.mu.Unlock()
			return nil
		}
		if force && len(c.keys) > 0 && !c.lastForceRefresh.IsZero() && now.Sub(c.lastForceRefresh) < defaultJWKSForceRefreshMin {
			// 强制刷新仍处于冷却期内，复用当前已缓存的公钥集。
			c.mu.Unlock()
			return nil
		}
		if call := c.refreshInFlight; call != nil {
			c.mu.Unlock()
			select {
			case <-call.done:
				// 若单飞调用已成功且本轮非强制刷新，或已在冷却期内，下一轮循环直接命中缓存返回。
				if call.err != nil {
					return call.err
				}
				return nil
			case <-ctx.Done():
				return ctx.Err()
			}
		}

		call := &jwksRefreshCall{done: make(chan struct{})}
		c.refreshInFlight = call
		cachedJWKSURI := c.jwksURI
		if force {
			c.lastForceRefresh = now
		}
		c.mu.Unlock()

		// 锁外执行网络 IO，避免发现文档或 JWKS 慢响应阻塞正常登录验签。
		newURI, parsed, err := c.fetchKeys(ctx, cachedJWKSURI, force)

		c.mu.Lock()
		if err == nil {
			c.jwksURI = newURI
			c.keys = parsed
			c.fetchedAt = c.now()
		}
		call.err = err
		close(call.done)
		c.refreshInFlight = nil
		c.mu.Unlock()
		return err
	}
}

func (c *oidcJWKSClient) fetchKeys(ctx context.Context, cachedJWKSURI string, force bool) (string, map[string]crypto.PublicKey, error) {
	jwksURI := cachedJWKSURI
	if jwksURI == "" || force {
		discoveryURL := c.providerURL + "/.well-known/openid-configuration"
		var doc struct {
			JWKSURI string `json:"jwks_uri"`
		}
		if err := c.fetchJSON(ctx, discoveryURL, &doc); err != nil {
			return "", nil, err
		}
		if strings.TrimSpace(doc.JWKSURI) == "" {
			return "", nil, errors.New("oidc discovery missing jwks_uri")
		}
		jwksURI = strings.TrimSpace(doc.JWKSURI)
	}

	var jwks struct {
		Keys []jwkKey `json:"keys"`
	}
	if err := c.fetchJSON(ctx, jwksURI, &jwks); err != nil {
		return "", nil, err
	}
	parsed := make(map[string]crypto.PublicKey, len(jwks.Keys))
	for i, k := range jwks.Keys {
		if k.Use != "" && k.Use != "sig" {
			continue
		}
		pub, err := k.toPublicKey()
		if err != nil {
			continue
		}
		id := k.Kid
		if id == "" {
			id = fmt.Sprintf("key-%d", i)
		}
		parsed[id] = pub
	}
	if len(parsed) == 0 {
		return "", nil, errors.New("oidc jwks contains no valid signing keys")
	}
	return jwksURI, parsed, nil
}

func (c *oidcJWKSClient) fetchJSON(ctx context.Context, targetURL string, out any) error {
	req, err := http.NewRequestWithContext(ctx, http.MethodGet, targetURL, nil)
	if err != nil {
		return err
	}
	resp, err := c.httpClient.Do(req)
	if err != nil {
		return err
	}
	defer resp.Body.Close()
	if resp.StatusCode != http.StatusOK {
		return fmt.Errorf("oidc endpoint %s returned %d", targetURL, resp.StatusCode)
	}
	body, err := io.ReadAll(io.LimitReader(resp.Body, maxOIDCResponseBody))
	if err != nil {
		return err
	}
	return json.Unmarshal(body, out)
}

// EGoogleOIDCConfig 配置 Google OIDC ID Token 验签器。
// ClientID 为必填主受众；AllowedClientIDs 非 nil 时严格校验 azp 白名单（空切片拒绝所有请求）。
// ProviderURL 与 HTTPClient 可选注入，用于本地 httptest.Server 单元测试。
type EGoogleOIDCConfig struct {
	ClientID         string
	AllowedClientIDs []string
	ProviderURL      string
	HTTPClient       *http.Client
	Now              func() time.Time
}

// EGoogleOIDCVerifier 通过 OIDC Discovery 与 JWKS 验证 Google ID Token 签名、issuer、aud 与可选 azp 白名单。
type EGoogleOIDCVerifier struct {
	clientID         string
	checkAZP         bool
	allowedClientIDs map[string]struct{}
	providerURL      string
	jwks             *oidcJWKSClient
}

// NewGoogleOIDCVerifier 校验配置并创建 Google OIDC 验签器。
func NewGoogleOIDCVerifier(cfg EGoogleOIDCConfig) (*EGoogleOIDCVerifier, error) {
	clientID := strings.TrimSpace(cfg.ClientID)
	if len(clientID) == 0 || len(clientID) > 255 {
		return nil, errors.New("auth: google client_id is required")
	}

	var allowed map[string]struct{}
	checkAZP := cfg.AllowedClientIDs != nil
	if checkAZP {
		allowed = make(map[string]struct{}, len(cfg.AllowedClientIDs))
		for _, id := range cfg.AllowedClientIDs {
			trimmed := strings.TrimSpace(id)
			if trimmed == "" {
				return nil, errors.New("auth: google allowed_client_ids must contain nonempty strings")
			}
			allowed[trimmed] = struct{}{}
		}
	}

	providerURL := strings.TrimSpace(cfg.ProviderURL)
	if providerURL == "" {
		providerURL = GoogleIssuer
	}

	httpClient := cfg.HTTPClient
	if httpClient == nil {
		httpClient = &http.Client{Timeout: 8 * time.Second}
	}

	return &EGoogleOIDCVerifier{
		clientID:         clientID,
		checkAZP:         checkAZP,
		allowedClientIDs: allowed,
		providerURL:      strings.TrimRight(providerURL, "/"),
		jwks:             newOIDCJWKSClient(providerURL, httpClient, cfg.Now),
	}, nil
}

// Verify 验证 Google ID Token，返回标准化的 EExternalIdentity（issuer 归一为 GoogleIssuer）。
// 仅当 email_verified 为 true 时才填充 Email 字段，且绝不按邮箱关联账户。
func (v *EGoogleOIDCVerifier) Verify(ctx context.Context, rawIDToken string) (*EExternalIdentity, error) {
	if len(rawIDToken) == 0 || len(rawIDToken) > 16384 {
		return nil, newAuthError(http.StatusUnauthorized, CodeGoogleTokenInvalid, "Google 凭据无效")
	}

	allowedIssuers := []string{v.providerURL, GoogleIssuer, "accounts.google.com"}
	claims, err := v.jwks.verifyToken(ctx, rawIDToken, v.clientID, allowedIssuers)
	if err != nil {
		if errors.Is(err, errOIDCProviderUnavailable) {
			return nil, newAuthError(http.StatusServiceUnavailable, CodeGoogleUnavailable, "Google 验证服务暂不可用")
		}
		return nil, newAuthError(http.StatusUnauthorized, CodeGoogleTokenInvalid, "Google 凭据无效")
	}

	if v.checkAZP {
		azp, _ := claims["azp"].(string)
		if _, ok := v.allowedClientIDs[azp]; !ok {
			return nil, newAuthError(http.StatusUnauthorized, CodeGoogleTokenInvalid, "Google 凭据无效")
		}
	}

	sub, _ := claims["sub"].(string)
	name, _ := claims["name"].(string)
	var email string
	if verified, _ := claims["email_verified"].(bool); verified {
		email, _ = claims["email"].(string)
	}

	identity := &EExternalIdentity{
		Issuer:      GoogleIssuer,
		Subject:     sub,
		Email:       email,
		DisplayName: name,
	}
	if err := identity.Validate(); err != nil {
		return nil, newAuthError(http.StatusUnauthorized, CodeGoogleTokenInvalid, "Google 凭据无效")
	}
	return identity, nil
}

// EAppleOIDCConfig 配置 Apple OIDC ID Token 验签器。
// ProviderURL 与 HTTPClient 可选注入，用于本地 httptest.Server 单元测试。
type EAppleOIDCConfig struct {
	ClientID    string
	ProviderURL string
	HTTPClient  *http.Client
	Now         func() time.Time
}

// EAppleOIDCVerifier 通过 OIDC Discovery 与 JWKS 验证 Apple ID Token 签名、issuer、aud 与可选 nonce。
type EAppleOIDCVerifier struct {
	clientID    string
	providerURL string
	jwks        *oidcJWKSClient
}

// NewAppleOIDCVerifier 校验配置并创建 Apple OIDC 验签器。
func NewAppleOIDCVerifier(cfg EAppleOIDCConfig) (*EAppleOIDCVerifier, error) {
	clientID := strings.TrimSpace(cfg.ClientID)
	if len(clientID) == 0 || len(clientID) > 255 {
		return nil, errors.New("auth: apple client_id is required")
	}
	providerURL := strings.TrimSpace(cfg.ProviderURL)
	if providerURL == "" {
		providerURL = AppleIssuer
	}
	httpClient := cfg.HTTPClient
	if httpClient == nil {
		httpClient = &http.Client{Timeout: 8 * time.Second}
	}
	return &EAppleOIDCVerifier{
		clientID:    clientID,
		providerURL: strings.TrimRight(providerURL, "/"),
		jwks:        newOIDCJWKSClient(providerURL, httpClient, cfg.Now),
	}, nil
}

// Verify 验证 Apple ID Token（不校 nonce），满足 ExternalIdentityProvider 接口。
func (v *EAppleOIDCVerifier) Verify(ctx context.Context, rawIDToken string) (*EExternalIdentity, error) {
	return v.VerifyWithNonce(ctx, rawIDToken, "")
}

// VerifyWithNonce 验证 Apple ID Token 并在 expectedNonce 非空时以常量时间比对 nonce 声明。
func (v *EAppleOIDCVerifier) VerifyWithNonce(ctx context.Context, rawIDToken, expectedNonce string) (*EExternalIdentity, error) {
	if len(rawIDToken) == 0 || len(rawIDToken) > 16384 {
		return nil, newAuthError(http.StatusUnauthorized, CodeAppleTokenInvalid, "Apple 凭据无效")
	}

	allowedIssuers := []string{v.providerURL, AppleIssuer}
	claims, err := v.jwks.verifyToken(ctx, rawIDToken, v.clientID, allowedIssuers)
	if err != nil {
		if errors.Is(err, errOIDCProviderUnavailable) {
			return nil, newAuthError(http.StatusServiceUnavailable, CodeAppleUnavailable, "Apple 登录服务暂不可用")
		}
		return nil, newAuthError(http.StatusUnauthorized, CodeAppleTokenInvalid, "Apple 凭据无效")
	}

	if expectedNonce != "" {
		tokenNonce, _ := claims["nonce"].(string)
		if len(tokenNonce) != len(expectedNonce) ||
			subtle.ConstantTimeCompare([]byte(tokenNonce), []byte(expectedNonce)) != 1 {
			return nil, newAuthError(http.StatusUnauthorized, CodeAppleTokenInvalid, "Apple 凭据无效")
		}
	}

	sub, _ := claims["sub"].(string)
	rawEmail, _ := claims["email"].(string)
	var email string
	switch val := claims["email_verified"].(type) {
	case bool:
		if val {
			email = rawEmail
		}
	case string:
		if val == "true" {
			email = rawEmail
		}
	}

	identity := &EExternalIdentity{
		Issuer:  AppleIssuer,
		Subject: sub,
		Email:   email,
	}
	if err := identity.Validate(); err != nil {
		return nil, newAuthError(http.StatusUnauthorized, CodeAppleTokenInvalid, "Apple 凭据无效")
	}
	return identity, nil
}
