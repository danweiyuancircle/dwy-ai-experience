package auth

import (
	"context"
	"crypto/aes"
	"crypto/cipher"
	"crypto/ecdsa"
	"crypto/elliptic"
	"crypto/rand"
	"crypto/sha256"
	"crypto/subtle"
	"crypto/x509"
	"encoding/base64"
	"encoding/hex"
	"encoding/json"
	"encoding/pem"
	"errors"
	"fmt"
	"io"
	"net/http"
	"net/url"
	"regexp"
	"strings"
	"time"

	"github.com/golang-jwt/jwt/v5"
	"github.com/google/uuid"
	"gorm.io/gorm"
	"gorm.io/gorm/clause"
)

const (
	appleTokenKeySize           = 32
	appleChallengeTTL           = 300
	appleNotificationTTL        = 30 * 86400
	appleNotificationMaxAge     = 7 * 86400 // 7 天，严格小于 30 天去重窗口，防止过期通知重放
	appleNotificationMaxSkew    = 5 * 60    // 允许最多 5 分钟时钟超前
	appleMaxResponseBytes       = 65536
)

var (
	appleTeamKeyPattern  = regexp.MustCompile(`^[A-Z0-9]{10}$`)
	appleClientIDPattern = regexp.MustCompile(`^[A-Za-z0-9][A-Za-z0-9.-]{0,254}$`)
	appleAllowedEvents   = map[string]struct{}{
		"email-enabled":   {},
		"email-disabled":  {},
		"consent-revoked": {},
		"account-deleted": {},
	}
)

// EAppleSignInConfig 配置 Apple Sign-In 客户端与加密密钥。
// PrivateKeyPEM 为 Apple P-256（ES256）私钥 PEM；TokenEncryptionKey 必须为精确 32 字节（AES-256-GCM）。
type EAppleSignInConfig struct {
	ClientID           string
	TeamID             string
	KeyID              string
	PrivateKeyPEM      string
	TokenEncryptionKey []byte
	// BaseURL 可选覆盖 Apple 端点（默认 https://appleid.apple.com），仅用于本地测试注入。
	BaseURL    string
	HTTPClient *http.Client
}

// Validate 校验 Apple Sign-In 配置与 P-256 私钥、32 字节 AES-256-GCM 密钥。
func (c EAppleSignInConfig) Validate() (*ecdsa.PrivateKey, error) {
	if !appleClientIDPattern.MatchString(c.ClientID) {
		return nil, errors.New("auth: invalid apple client_id")
	}
	if !appleTeamKeyPattern.MatchString(c.TeamID) {
		return nil, errors.New("auth: invalid apple team_id")
	}
	if !appleTeamKeyPattern.MatchString(c.KeyID) {
		return nil, errors.New("auth: invalid apple key_id")
	}
	if len(c.TokenEncryptionKey) != appleTokenKeySize {
		return nil, fmt.Errorf("auth: apple token encryption key must be %d bytes", appleTokenKeySize)
	}
	priv, err := parseAppleP256Key(c.PrivateKeyPEM)
	if err != nil {
		return nil, err
	}
	return priv, nil
}

func parseAppleP256Key(pemText string) (*ecdsa.PrivateKey, error) {
	if len(pemText) == 0 || len(pemText) > 16384 {
		return nil, errors.New("auth: apple signing key is invalid")
	}
	block, _ := pem.Decode([]byte(pemText))
	if block == nil {
		return nil, errors.New("auth: apple signing key is invalid")
	}
	var parsed any
	var err error
	if block.Type == "EC PRIVATE KEY" {
		parsed, err = x509.ParseECPrivateKey(block.Bytes)
	} else {
		parsed, err = x509.ParsePKCS8PrivateKey(block.Bytes)
	}
	if err != nil {
		return nil, errors.New("auth: apple signing key is invalid")
	}
	ecKey, ok := parsed.(*ecdsa.PrivateKey)
	if !ok || ecKey.Curve != elliptic.P256() {
		return nil, errors.New("auth: apple signing key must be P-256 ECDSA")
	}
	return ecKey, nil
}

// EncryptAESGCM 使用 AES-256-GCM 加密明文并返回 base64url(nonce || ciphertext)。
// key 必须为 32 字节，用于加密存储 Apple refresh token 与 challenge nonce。
func EncryptAESGCM(key []byte, plaintext string) (string, error) {
	if len(key) != appleTokenKeySize {
		return "", fmt.Errorf("auth: encryption key must be %d bytes", appleTokenKeySize)
	}
	block, err := aes.NewCipher(key)
	if err != nil {
		return "", err
	}
	gcm, err := cipher.NewGCM(block)
	if err != nil {
		return "", err
	}
	nonce := make([]byte, gcm.NonceSize())
	if _, err := rand.Read(nonce); err != nil {
		return "", err
	}
	sealed := gcm.Seal(nonce, nonce, []byte(plaintext), nil)
	return base64.RawURLEncoding.EncodeToString(sealed), nil
}

// DecryptAESGCM 解密由 EncryptAESGCM 生成的密文。
func DecryptAESGCM(key []byte, ciphertext string) (string, error) {
	if len(key) != appleTokenKeySize {
		return "", fmt.Errorf("auth: encryption key must be %d bytes", appleTokenKeySize)
	}
	raw, err := base64.RawURLEncoding.DecodeString(ciphertext)
	if err != nil {
		return "", errors.New("auth: invalid ciphertext encoding")
	}
	block, err := aes.NewCipher(key)
	if err != nil {
		return "", err
	}
	gcm, err := cipher.NewGCM(block)
	if err != nil {
		return "", err
	}
	nonceSize := gcm.NonceSize()
	if len(raw) < nonceSize+gcm.Overhead() {
		return "", errors.New("auth: ciphertext too short")
	}
	plain, err := gcm.Open(nil, raw[:nonceSize], raw[nonceSize:], nil)
	if err != nil {
		return "", errors.New("auth: ciphertext authentication failed")
	}
	return string(plain), nil
}

// EAppleChallengeResponse 为客户端发起 Apple 登录或绑定时下发的一次性挑战。
type EAppleChallengeResponse struct {
	ChallengeID string `json:"challenge_id"`
	Nonce       string `json:"nonce"`
	ExpiresIn   int64  `json:"expires_in"`
}

// EAppleTokenExchangeResult 表示 Apple /auth/token 授权码兑换响应。
type EAppleTokenExchangeResult struct {
	IDToken      string `json:"id_token"`
	RefreshToken string `json:"refresh_token"`
}

// EAppleNotificationClaims 表示验签后的 Apple Server-to-Server 通知载荷。
type EAppleNotificationClaims struct {
	JTI             string `json:"jti"`
	Issuer          string `json:"iss"`
	ExternalSubject string `json:"sub"`
	EventType       string `json:"type"`
	EventTime       int64  `json:"event_time"`
}

// AppleUpstream 抽象 Apple 远程协议操作，默认实现直连 Apple 官方端点，测试可注入 mock。
type AppleUpstream interface {
	VerifyIDToken(ctx context.Context, idToken, expectedNonce string) (*EExternalIdentity, error)
	ExchangeCode(ctx context.Context, authorizationCode string) (*EAppleTokenExchangeResult, error)
	RevokeToken(ctx context.Context, refreshToken, clientID string) error
	VerifyNotification(ctx context.Context, payload string) (*EAppleNotificationClaims, error)
}

type defaultAppleUpstream struct {
	cfg        EAppleSignInConfig
	privateKey *ecdsa.PrivateKey
	baseURL    string
	httpClient *http.Client
	verifier   *EAppleOIDCVerifier
	now        func() time.Time
}

func newDefaultAppleUpstream(cfg EAppleSignInConfig, priv *ecdsa.PrivateKey, now func() time.Time) (*defaultAppleUpstream, error) {
	baseURL := strings.TrimRight(strings.TrimSpace(cfg.BaseURL), "/")
	if baseURL == "" {
		baseURL = AppleIssuer
	}
	httpClient := cfg.HTTPClient
	if httpClient == nil {
		httpClient = &http.Client{
			Timeout: 8 * time.Second,
			CheckRedirect: func(*http.Request, []*http.Request) error {
				return http.ErrUseLastResponse
			},
		}
	}
	verifier, err := NewAppleOIDCVerifier(EAppleOIDCConfig{
		ClientID:    cfg.ClientID,
		ProviderURL: baseURL,
		HTTPClient:  httpClient,
		Now:         now,
	})
	if err != nil {
		return nil, err
	}
	return &defaultAppleUpstream{
		cfg:        cfg,
		privateKey: priv,
		baseURL:    baseURL,
		httpClient: httpClient,
		verifier:   verifier,
		now:        now,
	}, nil
}

func (u *defaultAppleUpstream) clientSecret() (string, error) {
	now := u.now()
	claims := jwt.RegisteredClaims{
		Issuer:    u.cfg.TeamID,
		Subject:   u.cfg.ClientID,
		Audience:  jwt.ClaimStrings{AppleIssuer},
		IssuedAt:  jwt.NewNumericDate(now),
		ExpiresAt: jwt.NewNumericDate(now.Add(5 * time.Minute)),
	}
	tok := jwt.NewWithClaims(jwt.SigningMethodES256, claims)
	tok.Header["kid"] = u.cfg.KeyID
	signed, err := tok.SignedString(u.privateKey)
	if err != nil {
		return "", newAuthError(http.StatusServiceUnavailable, CodeAppleUnavailable, "Apple 登录服务暂不可用")
	}
	return signed, nil
}

func (u *defaultAppleUpstream) VerifyIDToken(ctx context.Context, idToken, expectedNonce string) (*EExternalIdentity, error) {
	return u.verifier.VerifyWithNonce(ctx, idToken, expectedNonce)
}

func (u *defaultAppleUpstream) ExchangeCode(ctx context.Context, authorizationCode string) (*EAppleTokenExchangeResult, error) {
	if len(authorizationCode) == 0 || len(authorizationCode) > 4096 {
		return nil, newAuthError(http.StatusUnauthorized, CodeAppleTokenInvalid, "Apple 凭据无效")
	}
	secret, err := u.clientSecret()
	if err != nil {
		return nil, err
	}
	form := url.Values{
		"client_id":     {u.cfg.ClientID},
		"client_secret": {secret},
		"code":          {authorizationCode},
		"grant_type":    {"authorization_code"},
	}
	raw, err := u.postForm(ctx, "/auth/token", form)
	if err != nil {
		return nil, err
	}
	var resp struct {
		IDToken      string `json:"id_token"`
		RefreshToken string `json:"refresh_token"`
		Error        string `json:"error"`
	}
	if err := json.Unmarshal(raw, &resp); err != nil || resp.Error != "" || resp.RefreshToken == "" || resp.IDToken == "" {
		return nil, newAuthError(http.StatusUnauthorized, CodeAppleTokenInvalid, "Apple 凭据无效")
	}
	return &EAppleTokenExchangeResult{
		IDToken:      resp.IDToken,
		RefreshToken: resp.RefreshToken,
	}, nil
}

func (u *defaultAppleUpstream) RevokeToken(ctx context.Context, refreshToken, clientID string) error {
	if len(refreshToken) == 0 || len(refreshToken) > 16384 {
		return newAuthError(http.StatusUnauthorized, CodeAppleTokenInvalid, "Apple 凭据无效")
	}
	if clientID != "" && clientID != u.cfg.ClientID {
		return newAuthError(http.StatusUnauthorized, CodeAppleTokenInvalid, "Apple 凭据无效")
	}
	secret, err := u.clientSecret()
	if err != nil {
		return err
	}
	form := url.Values{
		"client_id":       {u.cfg.ClientID},
		"client_secret":   {secret},
		"token":           {refreshToken},
		"token_type_hint": {"refresh_token"},
	}
	_, err = u.postForm(ctx, "/auth/revoke", form)
	return err
}

func (u *defaultAppleUpstream) VerifyNotification(ctx context.Context, payload string) (*EAppleNotificationClaims, error) {
	if len(payload) == 0 || len(payload) > 16384 {
		return nil, newAuthError(http.StatusUnauthorized, CodeAppleTokenInvalid, "Apple 凭据无效")
	}
	allowedIssuers := []string{u.verifier.providerURL, AppleIssuer}
	claims, err := u.verifier.jwks.verifyClaims(ctx, payload, u.verifier.clientID, allowedIssuers, false)
	if err != nil {
		if errors.Is(err, errOIDCProviderUnavailable) {
			return nil, newAuthError(http.StatusServiceUnavailable, CodeAppleUnavailable, "Apple 登录服务暂不可用")
		}
		return nil, newAuthError(http.StatusUnauthorized, CodeAppleTokenInvalid, "Apple 凭据无效")
	}

	jti, _ := claims["jti"].(string)
	if jti == "" || len(jti) > 255 {
		return nil, newAuthError(http.StatusUnauthorized, CodeAppleTokenInvalid, "Apple 凭据无效")
	}

	nowSec := u.now().Unix()
	iatDate, err := claims.GetIssuedAt()
	if err != nil || iatDate == nil {
		return nil, newAuthError(http.StatusUnauthorized, CodeAppleTokenInvalid, "Apple 凭据无效")
	}
	iatSec := iatDate.Unix()
	if iatSec < nowSec-appleNotificationMaxAge || iatSec > nowSec+appleNotificationMaxSkew {
		return nil, newAuthError(http.StatusUnauthorized, CodeAppleTokenInvalid, "Apple 凭据无效")
	}

	// Apple 的 events 既可能是嵌套 JSON 字符串也可能是 JSON 对象。
	rawEvents, ok := claims["events"]
	if !ok {
		return nil, newAuthError(http.StatusUnauthorized, CodeAppleTokenInvalid, "Apple 凭据无效")
	}
	var eventBytes []byte
	switch ev := rawEvents.(type) {
	case string:
		eventBytes = []byte(ev)
	default:
		b, err := json.Marshal(ev)
		if err != nil {
			return nil, newAuthError(http.StatusUnauthorized, CodeAppleTokenInvalid, "Apple 凭据无效")
		}
		eventBytes = b
	}
	var event struct {
		Type      string `json:"type"`
		Sub       string `json:"sub"`
		EventTime int64  `json:"event_time"`
	}
	if err := json.Unmarshal(eventBytes, &event); err != nil {
		return nil, newAuthError(http.StatusUnauthorized, CodeAppleTokenInvalid, "Apple 凭据无效")
	}
	if _, ok := appleAllowedEvents[event.Type]; !ok || !subjectPattern.MatchString(event.Sub) || event.EventTime <= 0 {
		return nil, newAuthError(http.StatusUnauthorized, CodeAppleTokenInvalid, "Apple 凭据无效")
	}
	// Apple S2S 通知的 event_time 通常为 Unix 秒，部分场景为 Unix 毫秒，统一归一化到秒级后校时间窗口。
	eventTimeSec := event.EventTime
	if eventTimeSec > 1_000_000_000_000 {
		eventTimeSec /= 1000
	}
	if eventTimeSec < nowSec-appleNotificationMaxAge || eventTimeSec > nowSec+appleNotificationMaxSkew {
		return nil, newAuthError(http.StatusUnauthorized, CodeAppleTokenInvalid, "Apple 凭据无效")
	}
	return &EAppleNotificationClaims{
		JTI:             jti,
		Issuer:          AppleIssuer,
		ExternalSubject: event.Sub,
		EventType:       event.Type,
		EventTime:       event.EventTime,
	}, nil
}

func (u *defaultAppleUpstream) postForm(ctx context.Context, path string, form url.Values) ([]byte, error) {
	req, err := http.NewRequestWithContext(ctx, http.MethodPost, u.baseURL+path, strings.NewReader(form.Encode()))
	if err != nil {
		return nil, newAuthError(http.StatusServiceUnavailable, CodeAppleUnavailable, "Apple 登录服务暂不可用")
	}
	req.Header.Set("Content-Type", "application/x-www-form-urlencoded")
	resp, err := u.httpClient.Do(req)
	if err != nil {
		return nil, newAuthError(http.StatusServiceUnavailable, CodeAppleUnavailable, "Apple 登录服务暂不可用")
	}
	defer resp.Body.Close()

	body, err := io.ReadAll(io.LimitReader(resp.Body, appleMaxResponseBytes+1))
	if err != nil || len(body) > appleMaxResponseBytes {
		return nil, newAuthError(http.StatusServiceUnavailable, CodeAppleUnavailable, "Apple 登录服务暂不可用")
	}
	if resp.StatusCode >= 500 || resp.StatusCode == http.StatusTooManyRequests {
		return nil, newAuthError(http.StatusServiceUnavailable, CodeAppleUnavailable, "Apple 登录服务暂不可用")
	}
	if resp.StatusCode >= 400 {
		return nil, newAuthError(http.StatusUnauthorized, CodeAppleTokenInvalid, "Apple 凭据无效")
	}
	return body, nil
}

// EAppleAuthService 提供 Apple Sign-In 的挑战签发、授权码兑换、绑定、注销入队撤销与 S2S 通知去重处理。
// 内部使用 AES-256-GCM 加密持久化 nonce 与 refresh token，确保数据库不存明文凭证。
type EAppleAuthService struct {
	runtime  *EAuthRuntime
	cfg      EAppleSignInConfig
	encKey   []byte
	upstream AppleUpstream
	now      func() time.Time
}

// NewAppleAuthService 创建 EAppleAuthService。
// upstream 为 nil 时自动创建基于配置直连 Apple 端点的默认实现。
func NewAppleAuthService(rt *EAuthRuntime, cfg EAppleSignInConfig, upstream AppleUpstream) (*EAppleAuthService, error) {
	if rt == nil {
		return nil, errors.New("auth: runtime is required")
	}
	priv, err := cfg.Validate()
	if err != nil {
		return nil, err
	}
	encKey := make([]byte, appleTokenKeySize)
	copy(encKey, cfg.TokenEncryptionKey)

	if upstream == nil {
		upstream, err = newDefaultAppleUpstream(cfg, priv, rt.now)
		if err != nil {
			return nil, err
		}
	}
	svc := &EAppleAuthService{
		runtime:  rt,
		cfg:      cfg,
		encKey:   encKey,
		upstream: upstream,
		now:      rt.now,
	}
	if rt.providers == nil {
		rt.providers = make(map[string]ExternalIdentityProvider)
	}
	if _, exists := rt.providers["apple"]; !exists {
		rt.providers["apple"] = svc
	}
	return svc, nil
}

// Verify 拒绝绕过一次性挑战的通用单凭据调用，满足 ExternalIdentityProvider 接口。
func (s *EAppleAuthService) Verify(_ context.Context, _ string) (*EExternalIdentity, error) {
	return nil, newAuthError(http.StatusBadRequest, CodeAppleFlowRequired, "Apple 认证必须使用专用授权流程")
}

// CreateChallenge 创建一次性 Apple nonce 挑战并加密落库（有效期 5 分钟）。
// purpose 支持 "login"（principal 必须为 nil）或 "bind"/"reauth_bind"/"reauth_unlink"/"reauth_email_update"（principal 必须非 nil）。
func (s *EAppleAuthService) CreateChallenge(ctx context.Context, purpose string, principal *EAuthPrincipal, remoteKey string) (*EAppleChallengeResponse, error) {
	validPurpose := purpose == "login" || purpose == "bind" || purpose == "reauth_bind" || purpose == "reauth_unlink" || purpose == "reauth_email_update"
	if !validPurpose || (purpose != "login") != (principal != nil) {
		return nil, newAuthError(http.StatusUnprocessableEntity, CodeAuthPurposeInvalid, "认证用途无效")
	}
	if err := s.runtime.checkRateLimit(ctx, "apple-challenge", remoteKey, 30, 900); err != nil {
		return nil, err
	}

	nonceBytes := make([]byte, 32)
	if _, err := rand.Read(nonceBytes); err != nil {
		return nil, err
	}
	nonce := base64.RawURLEncoding.EncodeToString(nonceBytes)
	nonceHash := digestToken(nonce)
	nonceCipher, err := EncryptAESGCM(s.encKey, nonce)
	if err != nil {
		return nil, err
	}

	challengeID := uuid.NewString()
	now := s.now().Unix()
	nowNS := s.now().UnixNano()
	var subj *string
	if principal != nil {
		v := principal.Subject
		subj = &v
	}

	err = s.runtime.db.WithContext(ctx).Transaction(func(tx *gorm.DB) error {
		if principal != nil {
			if err := s.runtime.verifyPrincipalInTx(ctx, tx, *principal); err != nil {
				return err
			}
		}
		if err := tx.Where("app_id = ? AND expires_at <= ?", s.runtime.appID, now).Delete(&EAppleChallenge{}).Error; err != nil {
			return err
		}
		row := EAppleChallenge{
			AppID:           s.runtime.appID,
			ID:              challengeID,
			NonceHash:       nonceHash,
			NonceCiphertext: nonceCipher,
			Purpose:         purpose,
			Subject:         subj,
			CreatedAt:       nowNS,
			ExpiresAt:       now + appleChallengeTTL,
		}
		return tx.Create(&row).Error
	})
	if err != nil {
		return nil, err
	}

	return &EAppleChallengeResponse{
		ChallengeID: challengeID,
		Nonce:       nonce,
		ExpiresIn:   appleChallengeTTL,
	}, nil
}

// Login 原子领取一次性挑战、验签 ID Token 并兑换授权码，最后同事务建号/关联、加密存储 grant 并签发会话。
// 若兑换成功后本地写入失败，自动将已获得的 Apple refresh token 加密入队等待补偿撤销。
func (s *EAppleAuthService) Login(
	ctx context.Context,
	challengeID, identityToken, authorizationCode string,
	deviceID *string,
	displayName, remoteKey, admissionProof string,
) (*ESessionTokens, error) {
	ch, identity, refreshToken, err := s.authorize(ctx, challengeID, identityToken, authorizationCode, "login", nil, displayName, remoteKey)
	if err != nil {
		return nil, err
	}

	var tokens *ESessionTokens
	txErr := s.runtime.db.WithContext(ctx).Transaction(func(tx *gorm.DB) error {
		if err := s.checkNotRevokedSinceChallenge(ctx, tx, ch, identity); err != nil {
			return err
		}
		verified, err := s.runtime.resolveExternalInTx(ctx, tx, "apple", *identity, AuthPurposeLogin)
		if err != nil {
			return err
		}
		if err := s.runtime.subjects.AdmitSubject(ctx, tx, verified.Subject, admissionProof); err != nil {
			return err
		}
		if err := s.runtime.consumeProofInTx(ctx, tx, *verified, AuthPurposeLogin, verified.Subject); err != nil {
			return err
		}
		if err := s.storeGrantInTx(ctx, tx, identity, verified.Subject, refreshToken); err != nil {
			return err
		}
		issued, err := s.runtime.sessionBackend.Issue(ctx, tx, *verified, deviceID)
		if err != nil {
			return err
		}
		tokens = issued
		return nil
	})
	if txErr != nil {
		_ = s.enqueueRevocation(ctx, refreshToken, s.cfg.ClientID)
		return nil, txErr
	}
	return tokens, nil
}

// Bind 在当前已认证主体下消费 bind 挑战与一次性重认证证明，绑定 Apple 外部身份并加密保存 grant。
func (s *EAppleAuthService) Bind(
	ctx context.Context,
	principal EAuthPrincipal,
	challengeID, identityToken, authorizationCode string,
	reauth EVerifiedIdentity,
	remoteKey string,
) error {
	if principal.AppID != s.runtime.appID {
		return newAuthError(http.StatusUnauthorized, CodeAuthAppMismatch, "认证应用不匹配")
	}
	subj := principal.Subject
	ch, identity, refreshToken, err := s.authorize(ctx, challengeID, identityToken, authorizationCode, "bind", &subj, "", remoteKey)
	if err != nil {
		return err
	}

	txErr := s.runtime.db.WithContext(ctx).Transaction(func(tx *gorm.DB) error {
		if err := s.runtime.verifyPrincipalInTx(ctx, tx, principal); err != nil {
			return err
		}
		if err := s.checkNotRevokedSinceChallenge(ctx, tx, ch, identity); err != nil {
			return err
		}
		if err := s.runtime.consumeProofInTx(ctx, tx, reauth, AuthPurposeBind, principal.Subject); err != nil {
			return err
		}
		row := EAuthExternalIdentity{
			AppID:           s.runtime.appID,
			Provider:        "apple",
			Issuer:          identity.Issuer,
			ExternalSubject: identity.Subject,
			Subject:         principal.Subject,
			Generation:      uuid.NewString(),
		}
		if err := tx.Create(&row).Error; err != nil {
			if isUniqueConstraintError(err) {
				return newAuthError(http.StatusConflict, CodeIdentityAlreadyBound, "外部身份已绑定")
			}
			return err
		}
		if err := s.storeGrantInTx(ctx, tx, identity, principal.Subject, refreshToken); err != nil {
			return err
		}
		return s.runtime.bumpCredentialVersionInTx(ctx, tx, principal.Subject, "")
	})
	if txErr != nil {
		_ = s.enqueueRevocation(ctx, refreshToken, s.cfg.ClientID)
		return txErr
	}
	return nil
}

// PrepareDelete 在宿主删号事务 tx 内将主体全部 Apple grant 加密转入 auth_apple_revocations 队列并清理 grant 与挑战。
func (s *EAppleAuthService) PrepareDelete(ctx context.Context, tx *gorm.DB, subject string) ([]string, error) {
	if tx == nil {
		return nil, errors.New("auth: transaction db is required for PrepareDelete")
	}
	var grants []EAppleGrant
	if err := tx.WithContext(ctx).Where("app_id = ? AND subject = ?", s.runtime.appID, subject).Find(&grants).Error; err != nil {
		return nil, err
	}

	now := s.now().Unix()
	nowNS := s.now().UnixNano()
	jobIDs := make([]string, 0, len(grants))
	for _, g := range grants {
		jobID := uuid.NewString()
		rev := EAppleRevocation{
			AppID:             s.runtime.appID,
			ID:                jobID,
			ClientID:          g.ClientID,
			RefreshCiphertext: g.RefreshCiphertext,
			Attempts:          0,
			NextAttemptAt:     now,
			LeaseUntil:        0,
		}
		if err := tx.WithContext(ctx).Create(&rev).Error; err != nil {
			return nil, err
		}
		notice := EAppleNotification{
			AppID:           s.runtime.appID,
			ID:              uuid.NewString(),
			Issuer:          g.Issuer,
			ExternalSubject: g.ExternalSubject,
			Event:           "local-delete",
			ReceivedAt:      nowNS,
			ExpiresAt:       now + appleNotificationTTL,
		}
		if err := tx.WithContext(ctx).Create(&notice).Error; err != nil {
			return nil, err
		}
		jobIDs = append(jobIDs, jobID)
	}

	if err := tx.WithContext(ctx).Where("app_id = ? AND subject = ?", s.runtime.appID, subject).Delete(&EAppleGrant{}).Error; err != nil {
		return nil, err
	}
	if err := tx.WithContext(ctx).Where("app_id = ? AND subject = ?", s.runtime.appID, subject).Delete(&EAppleChallenge{}).Error; err != nil {
		return nil, err
	}
	return jobIDs, nil
}

// ProcessRevocations 批量消费 auth_apple_revocations 队列，调用 Apple /auth/revoke；
// 成功即删除任务，失败保留密文并按指数退避延后重试。
func (s *EAppleAuthService) ProcessRevocations(ctx context.Context, limit int) (int, error) {
	if limit < 1 || limit > 100 {
		return 0, errors.New("auth: revocation batch limit must be between 1 and 100")
	}
	completed := 0
	for range limit {
		now := s.now().Unix()
		leaseID := uuid.NewString()
		var job EAppleRevocation
		claimed := false

		err := s.runtime.db.WithContext(ctx).Transaction(func(tx *gorm.DB) error {
			err := tx.Where("app_id = ? AND next_attempt_at <= ? AND lease_until <= ?", s.runtime.appID, now, now).
				Order("next_attempt_at ASC, id ASC").
				First(&job).Error
			if errors.Is(err, gorm.ErrRecordNotFound) {
				return nil
			}
			if err != nil {
				return err
			}
			res := tx.Model(&EAppleRevocation{}).
				Where("app_id = ? AND id = ? AND lease_until <= ?", s.runtime.appID, job.ID, now).
				Updates(map[string]any{
					"lease_id":    leaseID,
					"lease_until": now + 120,
				})
			if res.Error != nil {
				return res.Error
			}
			claimed = res.RowsAffected == 1
			return nil
		})
		if err != nil {
			return completed, err
		}
		if !claimed {
			break
		}

		refreshToken, decErr := DecryptAESGCM(s.encKey, job.RefreshCiphertext)
		var revokeErr error
		if decErr == nil {
			revokeErr = s.upstream.RevokeToken(ctx, refreshToken, job.ClientID)
		} else {
			revokeErr = decErr
		}

		if revokeErr != nil {
			shift := job.Attempts
			if shift > 12 {
				shift = 12
			}
			backoff := int64(30) << shift
			if backoff > 86400 {
				backoff = 86400
			}
			_ = s.runtime.db.WithContext(ctx).Model(&EAppleRevocation{}).
				Where("app_id = ? AND id = ? AND lease_id = ?", s.runtime.appID, job.ID, leaseID).
				Updates(map[string]any{
					"attempts":        job.Attempts + 1,
					"lease_id":        nil,
					"lease_until":     0,
					"next_attempt_at": s.now().Unix() + backoff,
				}).Error
			continue
		}

		res := s.runtime.db.WithContext(ctx).
			Where("app_id = ? AND id = ? AND lease_id = ?", s.runtime.appID, job.ID, leaseID).
			Delete(&EAppleRevocation{})
		if res.Error == nil && res.RowsAffected == 1 {
			completed++
		}
	}
	return completed, nil
}

// HandleNotification 验签 Apple Server-to-Server 通知，按 jti 幂等去重；
// 收到 consent-revoked 或 account-deleted 时同事务撤销对应主体全部会话、删除外部身份与 grant。
func (s *EAppleAuthService) HandleNotification(ctx context.Context, payload string) (duplicate bool, err error) {
	claims, err := s.upstream.VerifyNotification(ctx, payload)
	if err != nil {
		return false, err
	}

	now := s.now().Unix()
	nowNS := s.now().UnixNano()

	txErr := s.runtime.db.WithContext(ctx).Transaction(func(tx *gorm.DB) error {
		if err := tx.Where("app_id = ? AND expires_at <= ?", s.runtime.appID, now).Delete(&EAppleNotification{}).Error; err != nil {
			return err
		}

		notice := EAppleNotification{
			AppID:           s.runtime.appID,
			ID:              claims.JTI,
			Issuer:          claims.Issuer,
			ExternalSubject: claims.ExternalSubject,
			Event:           claims.EventType,
			ReceivedAt:      nowNS,
			ExpiresAt:       now + appleNotificationTTL,
		}
		res := tx.Clauses(clause.OnConflict{
			Columns:   []clause.Column{{Name: "app_id"}, {Name: "id"}},
			DoNothing: true,
		}).Create(&notice)
		if res.Error != nil {
			return res.Error
		}
		if res.RowsAffected == 0 {
			duplicate = true
			return nil
		}

		if claims.EventType == "consent-revoked" || claims.EventType == "account-deleted" {
			var subjects []string
			if err := tx.Model(&EAuthExternalIdentity{}).
				Where("app_id = ? AND provider = ? AND issuer = ? AND external_subject = ?",
					s.runtime.appID, "apple", claims.Issuer, claims.ExternalSubject).
				Pluck("subject", &subjects).Error; err != nil {
				return err
			}
			for _, subject := range subjects {
				if err := s.runtime.sessionBackend.RevokeSubject(ctx, tx, subject); err != nil {
					return err
				}
				if err := tx.Where("app_id = ? AND subject = ? AND method = ?", s.runtime.appID, subject, "apple").
					Delete(&EAuthProof{}).Error; err != nil {
					return err
				}
			}
			if err := tx.Where("app_id = ? AND provider = ? AND issuer = ? AND external_subject = ?",
				s.runtime.appID, "apple", claims.Issuer, claims.ExternalSubject).
				Delete(&EAuthExternalIdentity{}).Error; err != nil {
				return err
			}
			if err := tx.Where("app_id = ? AND issuer = ? AND external_subject = ?",
				s.runtime.appID, claims.Issuer, claims.ExternalSubject).
				Delete(&EAppleGrant{}).Error; err != nil {
				return err
			}
		}
		return nil
	})
	return duplicate, txErr
}

func (s *EAppleAuthService) authorize(
	ctx context.Context,
	challengeID, identityToken, authorizationCode, purpose string,
	subject *string,
	displayName, remoteKey string,
) (*EAppleChallenge, *EExternalIdentity, string, error) {
	if _, err := uuid.Parse(challengeID); err != nil {
		return nil, nil, "", newAuthError(http.StatusBadRequest, CodeAppleChallengeInvalid, "Apple 挑战无效或已过期")
	}
	if err := s.runtime.checkRateLimit(ctx, "apple-login", remoteKey, 100, 900); err != nil {
		return nil, nil, "", err
	}

	now := s.now().Unix()
	var ch EAppleChallenge
	claimed := false
	err := s.runtime.db.WithContext(ctx).Transaction(func(tx *gorm.DB) error {
		q := tx.Where("app_id = ? AND id = ? AND purpose = ? AND expires_at > ? AND claimed_at IS NULL",
			s.runtime.appID, challengeID, purpose, now)
		if subject == nil {
			q = q.Where("subject IS NULL")
		} else {
			q = q.Where("subject = ?", *subject)
		}
		if err := q.First(&ch).Error; err != nil {
			if errors.Is(err, gorm.ErrRecordNotFound) {
				return nil
			}
			return err
		}
		res := tx.Model(&EAppleChallenge{}).
			Where("app_id = ? AND id = ? AND claimed_at IS NULL AND expires_at > ?", s.runtime.appID, challengeID, now).
			Update("claimed_at", now)
		if res.Error != nil {
			return res.Error
		}
		claimed = res.RowsAffected == 1
		return nil
	})
	if err != nil {
		return nil, nil, "", err
	}
	if !claimed {
		return nil, nil, "", newAuthError(http.StatusBadRequest, CodeAppleChallengeInvalid, "Apple 挑战无效或已过期")
	}

	nonce, err := DecryptAESGCM(s.encKey, ch.NonceCiphertext)
	if err != nil {
		return nil, nil, "", newAuthError(http.StatusBadRequest, CodeAppleChallengeInvalid, "Apple 挑战无效或已过期")
	}
	nonceHash := digestToken(nonce)
	if subtle.ConstantTimeCompare([]byte(nonceHash), []byte(ch.NonceHash)) != 1 {
		return nil, nil, "", newAuthError(http.StatusBadRequest, CodeAppleChallengeInvalid, "Apple 挑战无效或已过期")
	}

	identity, err := s.upstream.VerifyIDToken(ctx, identityToken, nonce)
	if err != nil {
		return nil, nil, "", err
	}
	if displayName != "" && len(displayName) <= 255 {
		identity.DisplayName = displayName
	}

	exchanged, err := s.upstream.ExchangeCode(ctx, authorizationCode)
	if err != nil {
		return nil, nil, "", err
	}
	exchangedID, err := s.upstream.VerifyIDToken(ctx, exchanged.IDToken, nonce)
	if err != nil || exchangedID.Subject != identity.Subject {
		// 授权码已兑换成功但二次核验失败，尝试立即补偿撤销；撤销失败则入队等待重试。
		if revErr := s.upstream.RevokeToken(ctx, exchanged.RefreshToken, s.cfg.ClientID); revErr != nil {
			_ = s.enqueueRevocation(ctx, exchanged.RefreshToken, s.cfg.ClientID)
			return nil, nil, "", newAuthError(http.StatusServiceUnavailable, CodeAppleRevocationRequired, "Apple 授权未完成，撤销待重试")
		}
		return nil, nil, "", newAuthError(http.StatusUnauthorized, CodeAppleTokenInvalid, "Apple 凭据无效")
	}

	return &ch, identity, exchanged.RefreshToken, nil
}

func (s *EAppleAuthService) checkNotRevokedSinceChallenge(ctx context.Context, tx *gorm.DB, ch *EAppleChallenge, identity *EExternalIdentity) error {
	var count int64
	err := tx.WithContext(ctx).Model(&EAppleNotification{}).
		Where("app_id = ? AND issuer = ? AND external_subject = ? AND event IN ? AND received_at >= ?",
			s.runtime.appID, identity.Issuer, identity.Subject,
			[]string{"consent-revoked", "account-deleted", "local-delete"}, ch.CreatedAt).
		Count(&count).Error
	if err != nil {
		return err
	}
	if count > 0 {
		return newAuthError(http.StatusUnauthorized, CodeAppleAuthRevoked, "Apple 授权已撤销，请重新授权")
	}
	return nil
}

func (s *EAppleAuthService) storeGrantInTx(ctx context.Context, tx *gorm.DB, identity *EExternalIdentity, subject, refreshToken string) error {
	ciphertext, err := EncryptAESGCM(s.encKey, refreshToken)
	if err != nil {
		return err
	}
	grant := EAppleGrant{
		AppID:             s.runtime.appID,
		Issuer:            identity.Issuer,
		ExternalSubject:   identity.Subject,
		Subject:           subject,
		ClientID:          s.cfg.ClientID,
		RefreshCiphertext: ciphertext,
		CreatedAt:         s.now().UnixNano(),
	}
	return tx.WithContext(ctx).Clauses(clause.OnConflict{
		Columns:   []clause.Column{{Name: "app_id"}, {Name: "issuer"}, {Name: "external_subject"}},
		DoUpdates: clause.AssignmentColumns([]string{"subject", "client_id", "refresh_ciphertext", "created_at"}),
	}).Create(&grant).Error
}

func (s *EAppleAuthService) enqueueRevocation(ctx context.Context, refreshToken, clientID string) error {
	ciphertext, err := EncryptAESGCM(s.encKey, refreshToken)
	if err != nil {
		return err
	}
	rev := EAppleRevocation{
		AppID:             s.runtime.appID,
		ID:                uuid.NewString(),
		ClientID:          clientID,
		RefreshCiphertext: ciphertext,
		Attempts:          0,
		NextAttemptAt:     s.now().Unix(),
		LeaseUntil:        0,
	}
	return s.runtime.db.WithContext(ctx).Create(&rev).Error
}

// hashSHA256Hex 计算字符串的 SHA-256 十六进制摘要（供内部标识与频控键复用）。
func hashSHA256Hex(parts ...string) string {
	h := sha256.New()
	for i, part := range parts {
		if i > 0 {
			_, _ = h.Write([]byte{0})
		}
		_, _ = h.Write([]byte(part))
	}
	return hex.EncodeToString(h.Sum(nil))
}
