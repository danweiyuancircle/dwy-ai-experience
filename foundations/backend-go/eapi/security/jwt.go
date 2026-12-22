package security

import (
	"crypto/ecdsa"
	"crypto/elliptic"
	"crypto/x509"
	"encoding/pem"
	"errors"
	"fmt"
	"maps"
	"time"

	"github.com/golang-jwt/jwt/v5"
)

const (
	// TokenTypeAccess 标识用于接口鉴权的访问令牌。
	TokenTypeAccess = "access"
	// TokenTypeRefresh 标识用于续签访问令牌的刷新令牌。
	TokenTypeRefresh = "refresh"
	// MinJWTSecretLen 限定 HS256 密钥最小字节长度，避免弱密钥被暴力破解。
	MinJWTSecretLen = 32
	// MaxBcryptPassLen 限定 bcrypt 密码最大字节长度，避免底层静默截断。
	MaxBcryptPassLen = 72

	defaultJWTIssuer       = "dwyeapi"
	defaultAccessTokenTTL  = 30 * time.Minute
	defaultRefreshTokenTTL = 7 * 24 * time.Hour
)

var (
	// ErrInvalidToken 表示令牌格式错误、签名校验失败、算法非法或声明不满足要求。
	ErrInvalidToken = errors.New("invalid token")
	// ErrExpiredToken 表示令牌已超过过期时间（exp）。
	ErrExpiredToken = errors.New("token expired")
	// ErrTokenTypeMismatch 表示令牌类型（access/refresh）与调用方预期不匹配。
	ErrTokenTypeMismatch = errors.New("token type mismatch")
)

// EClaims 定义 JWT 载荷声明，包含令牌类型、扩展字段和标准注册声明。
type EClaims struct {
	TokenType string         `json:"type"`
	Extra     map[string]any `json:"extra,omitempty"`
	jwt.RegisteredClaims
}

// EJWTConfig 定义 EJWTManager 的初始化配置。
// Secret 为必填项且字节长度不得小于 MinJWTSecretLen；其余字段留空或 <=0 时使用默认值。
// Audience 非空时会在签发载荷中写入 aud 并在验签时强制校验；KeyID 非空时会写入 JWT Header 的 kid。
type EJWTConfig struct {
	Secret          string
	Issuer          string
	Audience        string
	KeyID           string
	AccessTokenTTL  time.Duration
	RefreshTokenTTL time.Duration
}

// EJWTManager 提供无状态 HS256 JWT 的签发与校验能力，实例创建后并发安全。
type EJWTManager struct {
	secret     []byte
	issuer     string
	audience   string
	keyID      string
	accessTTL  time.Duration
	refreshTTL time.Duration
}

// NewJWTManager 根据配置创建 EJWTManager。
// Secret 字节长度小于 MinJWTSecretLen 时返回错误；内部会拷贝密钥切片避免外部共享。
func NewJWTManager(cfg EJWTConfig) (*EJWTManager, error) {
	if len(cfg.Secret) < MinJWTSecretLen {
		return nil, fmt.Errorf("jwt secret length must be at least %d bytes", MinJWTSecretLen)
	}

	issuer := cfg.Issuer
	if issuer == "" {
		issuer = defaultJWTIssuer
	}

	accessTTL := cfg.AccessTokenTTL
	if accessTTL <= 0 {
		accessTTL = defaultAccessTokenTTL
	}

	refreshTTL := cfg.RefreshTokenTTL
	if refreshTTL <= 0 {
		refreshTTL = defaultRefreshTokenTTL
	}

	secret := make([]byte, len(cfg.Secret))
	copy(secret, cfg.Secret)

	return &EJWTManager{
		secret:     secret,
		issuer:     issuer,
		audience:   cfg.Audience,
		keyID:      cfg.KeyID,
		accessTTL:  accessTTL,
		refreshTTL: refreshTTL,
	}, nil
}

// SignAccess 使用 HS256 签发访问令牌（TokenTypeAccess），subject 为空时返回错误。
func (m *EJWTManager) SignAccess(subject string, extra map[string]any) (string, error) {
	return m.sign(subject, TokenTypeAccess, m.accessTTL, extra)
}

// SignRefresh 使用 HS256 签发刷新令牌（TokenTypeRefresh），subject 为空时返回错误。
func (m *EJWTManager) SignRefresh(subject string) (string, error) {
	return m.sign(subject, TokenTypeRefresh, m.refreshTTL, nil)
}

// SignWithClaims 使用 HS256 签发自定义 MapClaims，自动补齐 iss/aud（若配置）以及 iat/exp（若未设置）。
// ttl <= 0 时默认使用 AccessTokenTTL。
func (m *EJWTManager) SignWithClaims(claims jwt.MapClaims, ttl time.Duration) (string, error) {
	if ttl <= 0 {
		ttl = m.accessTTL
	}
	payload := prepareMapClaims(claims, m.issuer, m.audience, ttl)
	token := jwt.NewWithClaims(jwt.SigningMethodHS256, payload)
	if m.keyID != "" {
		token.Header["kid"] = m.keyID
	}
	signed, err := token.SignedString(m.secret)
	if err != nil {
		return "", fmt.Errorf("sign jwt token: %w", err)
	}
	return signed, nil
}

func (m *EJWTManager) sign(subject, tokenType string, ttl time.Duration, extra map[string]any) (string, error) {
	if subject == "" {
		return "", errors.New("jwt subject must not be empty")
	}

	now := time.Now()
	reg := jwt.RegisteredClaims{
		Subject:   subject,
		Issuer:    m.issuer,
		IssuedAt:  jwt.NewNumericDate(now),
		ExpiresAt: jwt.NewNumericDate(now.Add(ttl)),
	}
	if m.audience != "" {
		reg.Audience = jwt.ClaimStrings{m.audience}
	}

	claims := EClaims{
		TokenType:        tokenType,
		Extra:            extra,
		RegisteredClaims: reg,
	}

	token := jwt.NewWithClaims(jwt.SigningMethodHS256, claims)
	if m.keyID != "" {
		token.Header["kid"] = m.keyID
	}
	signed, err := token.SignedString(m.secret)
	if err != nil {
		return "", fmt.Errorf("sign jwt token: %w", err)
	}
	return signed, nil
}

// Verify 校验令牌签名、算法（严格限定 HS256）、过期时间、签发者及可选 Audience。
// 若传入非空的 expectedType[0]，还会校验载荷中的 TokenType 是否一致，不匹配返回 ErrTokenTypeMismatch。
// 过期返回包装了 ErrExpiredToken 的错误，其余校验失败返回包装了 ErrInvalidToken 的错误。
func (m *EJWTManager) Verify(tokenStr string, expectedType ...string) (*EClaims, error) {
	if tokenStr == "" {
		return nil, fmt.Errorf("%w: empty token", ErrInvalidToken)
	}

	opts := buildParserOptions(jwt.SigningMethodHS256.Alg(), m.issuer, m.audience)
	claims := &EClaims{}
	token, err := jwt.ParseWithClaims(
		tokenStr,
		claims,
		func(*jwt.Token) (any, error) {
			return m.secret, nil
		},
		opts...,
	)
	if err != nil {
		return nil, classifyJWTParseError(err)
	}
	if !token.Valid {
		return nil, ErrInvalidToken
	}

	if len(expectedType) > 0 && expectedType[0] != "" && claims.TokenType != expectedType[0] {
		return nil, ErrTokenTypeMismatch
	}

	return claims, nil
}

// VerifyRaw 使用 HS256 校验令牌并返回原始 MapClaims，同时校验 issuer、audience（若配置）和 requiredClaims 存在性。
func (m *EJWTManager) VerifyRaw(tokenStr string, requiredClaims ...string) (jwt.MapClaims, error) {
	if tokenStr == "" {
		return nil, fmt.Errorf("%w: empty token", ErrInvalidToken)
	}

	opts := buildParserOptions(jwt.SigningMethodHS256.Alg(), m.issuer, m.audience)
	claims := jwt.MapClaims{}
	token, err := jwt.ParseWithClaims(
		tokenStr,
		claims,
		func(*jwt.Token) (any, error) {
			return m.secret, nil
		},
		opts...,
	)
	if err != nil {
		return nil, classifyJWTParseError(err)
	}
	if !token.Valid {
		return nil, ErrInvalidToken
	}
	if err := checkRequiredClaims(claims, requiredClaims); err != nil {
		return nil, err
	}
	return claims, nil
}

// EECJWTConfig 定义 ES256（ECDSA P-256）JWT 管理器的初始化配置。
// PrivateKey 与 VerifyKeys 至少须提供一个：仅验签服务可只提供 VerifyKeys；
// 若同时提供 PrivateKey，则会自动将其公钥纳入验签集合（有 KeyID 时按 KeyID 登记）。
type EECJWTConfig struct {
	PrivateKey      *ecdsa.PrivateKey
	VerifyKeys      map[string]*ecdsa.PublicKey
	KeyID           string
	Issuer          string
	Audience        string
	AccessTokenTTL  time.Duration
	RefreshTokenTTL time.Duration
}

// EECJWTManager 提供无状态 ES256 JWT 签发与多公钥 kid 轮换验签能力，实例创建后并发安全。
type EECJWTManager struct {
	privateKey *ecdsa.PrivateKey
	verifyKeys map[string]*ecdsa.PublicKey
	defaultPub *ecdsa.PublicKey
	keyID      string
	issuer     string
	audience   string
	accessTTL  time.Duration
	refreshTTL time.Duration
}

// NewECJWTManager 根据配置创建 ES256（P-256）JWT 管理器。
// 非 P-256 曲线密钥、空验签公钥集或带无效 nil 公钥均会返回错误。
func NewECJWTManager(cfg EECJWTConfig) (*EECJWTManager, error) {
	if cfg.PrivateKey != nil && cfg.PrivateKey.Curve != elliptic.P256() {
		return nil, errors.New("ec jwt private key must use P-256 curve")
	}

	keys := make(map[string]*ecdsa.PublicKey, len(cfg.VerifyKeys)+1)
	for kid, pub := range cfg.VerifyKeys {
		if kid == "" || pub == nil {
			return nil, errors.New("ec jwt verify keys must have non-empty kid and non-nil public key")
		}
		if pub.Curve != elliptic.P256() {
			return nil, fmt.Errorf("ec jwt verify key %q must use P-256 curve", kid)
		}
		keys[kid] = pub
	}

	var defaultPub *ecdsa.PublicKey
	if cfg.PrivateKey != nil {
		defaultPub = &cfg.PrivateKey.PublicKey
		if cfg.KeyID != "" {
			if _, exists := keys[cfg.KeyID]; !exists {
				keys[cfg.KeyID] = defaultPub
			}
		}
	}

	if len(keys) == 0 && defaultPub == nil {
		return nil, errors.New("ec jwt requires at least PrivateKey or VerifyKeys")
	}

	issuer := cfg.Issuer
	if issuer == "" {
		issuer = defaultJWTIssuer
	}
	accessTTL := cfg.AccessTokenTTL
	if accessTTL <= 0 {
		accessTTL = defaultAccessTokenTTL
	}
	refreshTTL := cfg.RefreshTokenTTL
	if refreshTTL <= 0 {
		refreshTTL = defaultRefreshTokenTTL
	}

	return &EECJWTManager{
		privateKey: cfg.PrivateKey,
		verifyKeys: keys,
		defaultPub: defaultPub,
		keyID:      cfg.KeyID,
		issuer:     issuer,
		audience:   cfg.Audience,
		accessTTL:  accessTTL,
		refreshTTL: refreshTTL,
	}, nil
}

// SignAccess 使用 ES256 签发访问令牌（TokenTypeAccess）；未配置 PrivateKey 或 subject 为空时返回错误。
func (m *EECJWTManager) SignAccess(subject string, extra map[string]any) (string, error) {
	return m.sign(subject, TokenTypeAccess, m.accessTTL, extra)
}

// SignRefresh 使用 ES256 签发刷新令牌（TokenTypeRefresh）；未配置 PrivateKey 或 subject 为空时返回错误。
func (m *EECJWTManager) SignRefresh(subject string) (string, error) {
	return m.sign(subject, TokenTypeRefresh, m.refreshTTL, nil)
}

// SignWithClaims 使用 ES256 签发自定义 MapClaims；未配置 PrivateKey 时返回错误。
func (m *EECJWTManager) SignWithClaims(claims jwt.MapClaims, ttl time.Duration) (string, error) {
	if m.privateKey == nil {
		return "", errors.New("ec jwt manager has no private key for signing")
	}
	if ttl <= 0 {
		ttl = m.accessTTL
	}
	payload := prepareMapClaims(claims, m.issuer, m.audience, ttl)
	token := jwt.NewWithClaims(jwt.SigningMethodES256, payload)
	if m.keyID != "" {
		token.Header["kid"] = m.keyID
	}
	signed, err := token.SignedString(m.privateKey)
	if err != nil {
		return "", fmt.Errorf("sign es256 jwt token: %w", err)
	}
	return signed, nil
}

func (m *EECJWTManager) sign(subject, tokenType string, ttl time.Duration, extra map[string]any) (string, error) {
	if m.privateKey == nil {
		return "", errors.New("ec jwt manager has no private key for signing")
	}
	if subject == "" {
		return "", errors.New("jwt subject must not be empty")
	}

	now := time.Now()
	reg := jwt.RegisteredClaims{
		Subject:   subject,
		Issuer:    m.issuer,
		IssuedAt:  jwt.NewNumericDate(now),
		ExpiresAt: jwt.NewNumericDate(now.Add(ttl)),
	}
	if m.audience != "" {
		reg.Audience = jwt.ClaimStrings{m.audience}
	}

	claims := EClaims{
		TokenType:        tokenType,
		Extra:            extra,
		RegisteredClaims: reg,
	}
	token := jwt.NewWithClaims(jwt.SigningMethodES256, claims)
	if m.keyID != "" {
		token.Header["kid"] = m.keyID
	}
	signed, err := token.SignedString(m.privateKey)
	if err != nil {
		return "", fmt.Errorf("sign es256 jwt token: %w", err)
	}
	return signed, nil
}

// Verify 校验 ES256 令牌，按 Header 中的 kid 匹配验签公钥，并校验过期时间、签发者、Audience 与可选 TokenType。
func (m *EECJWTManager) Verify(tokenStr string, expectedType ...string) (*EClaims, error) {
	if tokenStr == "" {
		return nil, fmt.Errorf("%w: empty token", ErrInvalidToken)
	}

	opts := buildParserOptions(jwt.SigningMethodES256.Alg(), m.issuer, m.audience)
	claims := &EClaims{}
	token, err := jwt.ParseWithClaims(tokenStr, claims, m.resolveVerifyKey, opts...)
	if err != nil {
		return nil, classifyJWTParseError(err)
	}
	if !token.Valid {
		return nil, ErrInvalidToken
	}
	if len(expectedType) > 0 && expectedType[0] != "" && claims.TokenType != expectedType[0] {
		return nil, ErrTokenTypeMismatch
	}
	return claims, nil
}

// VerifyRaw 校验 ES256 令牌并返回原始 MapClaims，同时校验 issuer、audience（若配置）和 requiredClaims 存在性。
func (m *EECJWTManager) VerifyRaw(tokenStr string, requiredClaims ...string) (jwt.MapClaims, error) {
	if tokenStr == "" {
		return nil, fmt.Errorf("%w: empty token", ErrInvalidToken)
	}

	opts := buildParserOptions(jwt.SigningMethodES256.Alg(), m.issuer, m.audience)
	claims := jwt.MapClaims{}
	token, err := jwt.ParseWithClaims(tokenStr, claims, m.resolveVerifyKey, opts...)
	if err != nil {
		return nil, classifyJWTParseError(err)
	}
	if !token.Valid {
		return nil, ErrInvalidToken
	}
	if err := checkRequiredClaims(claims, requiredClaims); err != nil {
		return nil, err
	}
	return claims, nil
}

func (m *EECJWTManager) resolveVerifyKey(token *jwt.Token) (any, error) {
	if rawKid, exists := token.Header["kid"]; exists {
		kid, ok := rawKid.(string)
		if !ok || kid == "" {
			return nil, errors.New("invalid kid header")
		}
		pub, found := m.verifyKeys[kid]
		if !found {
			return nil, fmt.Errorf("unknown kid %q", kid)
		}
		return pub, nil
	}

	if m.defaultPub != nil {
		return m.defaultPub, nil
	}
	if len(m.verifyKeys) == 1 {
		for _, pub := range m.verifyKeys {
			return pub, nil
		}
	}
	return nil, errors.New("missing kid header")
}

// ParseECPrivateKeyPEM 解析 PEM 编码的 ECDSA P-256 私钥（支持 PKCS#8 与 SEC1 EC PRIVATE KEY）。
func ParseECPrivateKeyPEM(pemBytes []byte) (*ecdsa.PrivateKey, error) {
	block, _ := pem.Decode(pemBytes)
	if block == nil {
		return nil, errors.New("invalid ec private key pem")
	}

	if key, err := x509.ParsePKCS8PrivateKey(block.Bytes); err == nil {
		ecKey, ok := key.(*ecdsa.PrivateKey)
		if !ok || ecKey.Curve != elliptic.P256() {
			return nil, errors.New("pkcs8 private key is not ECDSA P-256")
		}
		return ecKey, nil
	}

	ecKey, err := x509.ParseECPrivateKey(block.Bytes)
	if err != nil {
		return nil, fmt.Errorf("parse ec private key: %w", err)
	}
	if ecKey.Curve != elliptic.P256() {
		return nil, errors.New("ec private key must use P-256 curve")
	}
	return ecKey, nil
}

// ParseECPublicKeyPEM 解析 PEM 编码的 SubjectPublicKeyInfo（PKIX）ECDSA P-256 公钥。
func ParseECPublicKeyPEM(pemBytes []byte) (*ecdsa.PublicKey, error) {
	block, _ := pem.Decode(pemBytes)
	if block == nil {
		return nil, errors.New("invalid ec public key pem")
	}
	pub, err := x509.ParsePKIXPublicKey(block.Bytes)
	if err != nil {
		return nil, fmt.Errorf("parse ec public key: %w", err)
	}
	ecPub, ok := pub.(*ecdsa.PublicKey)
	if !ok || ecPub.Curve != elliptic.P256() {
		return nil, errors.New("public key is not ECDSA P-256")
	}
	return ecPub, nil
}

func prepareMapClaims(claims jwt.MapClaims, issuer, audience string, ttl time.Duration) jwt.MapClaims {
	payload := make(jwt.MapClaims, len(claims)+4)
	maps.Copy(payload, claims)

	now := time.Now()
	if _, exists := payload["iss"]; !exists && issuer != "" {
		payload["iss"] = issuer
	}
	if _, exists := payload["aud"]; !exists && audience != "" {
		payload["aud"] = audience
	}
	if _, exists := payload["iat"]; !exists {
		payload["iat"] = jwt.NewNumericDate(now)
	}
	if _, exists := payload["exp"]; !exists {
		payload["exp"] = jwt.NewNumericDate(now.Add(ttl))
	}
	return payload
}

func buildParserOptions(alg, issuer, audience string) []jwt.ParserOption {
	opts := []jwt.ParserOption{
		jwt.WithValidMethods([]string{alg}),
		jwt.WithExpirationRequired(),
		jwt.WithIssuer(issuer),
	}
	if audience != "" {
		opts = append(opts, jwt.WithAudience(audience))
	}
	return opts
}

func classifyJWTParseError(err error) error {
	if errors.Is(err, jwt.ErrTokenExpired) &&
		!errors.Is(err, jwt.ErrTokenInvalidIssuer) &&
		!errors.Is(err, jwt.ErrTokenInvalidAudience) {
		return fmt.Errorf("%w: %v", ErrExpiredToken, err)
	}
	return fmt.Errorf("%w: %v", ErrInvalidToken, err)
}

func checkRequiredClaims(claims jwt.MapClaims, required []string) error {
	for _, key := range required {
		if key == "" {
			continue
		}
		val, exists := claims[key]
		if !exists || val == nil || val == "" {
			return fmt.Errorf("%w: missing required claim %q", ErrInvalidToken, key)
		}
	}
	return nil
}
