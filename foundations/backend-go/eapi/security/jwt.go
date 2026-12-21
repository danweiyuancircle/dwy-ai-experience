package security

import (
	"errors"
	"fmt"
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
type EJWTConfig struct {
	Secret          string
	Issuer          string
	AccessTokenTTL  time.Duration
	RefreshTokenTTL time.Duration
}

// EJWTManager 提供无状态 HS256 JWT 的签发与校验能力，实例创建后并发安全。
type EJWTManager struct {
	secret     []byte
	issuer     string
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

func (m *EJWTManager) sign(subject, tokenType string, ttl time.Duration, extra map[string]any) (string, error) {
	if subject == "" {
		return "", errors.New("jwt subject must not be empty")
	}

	now := time.Now()
	claims := EClaims{
		TokenType: tokenType,
		Extra:     extra,
		RegisteredClaims: jwt.RegisteredClaims{
			Subject:   subject,
			Issuer:    m.issuer,
			IssuedAt:  jwt.NewNumericDate(now),
			ExpiresAt: jwt.NewNumericDate(now.Add(ttl)),
		},
	}

	token := jwt.NewWithClaims(jwt.SigningMethodHS256, claims)
	signed, err := token.SignedString(m.secret)
	if err != nil {
		return "", fmt.Errorf("sign jwt token: %w", err)
	}
	return signed, nil
}

// Verify 校验令牌签名、算法（严格限定 HS256）、过期时间和签发者。
// 若传入非空的 expectedType[0]，还会校验载荷中的 TokenType 是否一致，不匹配返回 ErrTokenTypeMismatch。
// 过期返回包装了 ErrExpiredToken 的错误，其余校验失败返回包装了 ErrInvalidToken 的错误。
func (m *EJWTManager) Verify(tokenStr string, expectedType ...string) (*EClaims, error) {
	if tokenStr == "" {
		return nil, fmt.Errorf("%w: empty token", ErrInvalidToken)
	}

	claims := &EClaims{}
	token, err := jwt.ParseWithClaims(
		tokenStr,
		claims,
		func(*jwt.Token) (any, error) {
			return m.secret, nil
		},
		jwt.WithValidMethods([]string{jwt.SigningMethodHS256.Alg()}),
		jwt.WithExpirationRequired(),
		jwt.WithIssuer(m.issuer),
	)
	if err != nil {
		if errors.Is(err, jwt.ErrTokenExpired) && !errors.Is(err, jwt.ErrTokenInvalidIssuer) {
			return nil, fmt.Errorf("%w: %v", ErrExpiredToken, err)
		}
		return nil, fmt.Errorf("%w: %v", ErrInvalidToken, err)
	}
	if !token.Valid {
		return nil, ErrInvalidToken
	}

	if len(expectedType) > 0 && expectedType[0] != "" && claims.TokenType != expectedType[0] {
		return nil, ErrTokenTypeMismatch
	}

	return claims, nil
}
