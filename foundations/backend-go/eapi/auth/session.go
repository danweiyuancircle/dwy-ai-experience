package auth

import (
	"context"
	"crypto/rand"
	"crypto/sha256"
	"encoding/base64"
	"encoding/hex"
	"errors"
	"fmt"
	"net/http"
	"regexp"
	"time"

	"github.com/golang-jwt/jwt/v5"
	"github.com/google/uuid"
	"gorm.io/gorm"

	"github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/security"
)

const (
	// MaxRefreshHistory 限制单条 session family 的历史摘要上限，防止无限存储增长。
	MaxRefreshHistory = 4096

	defaultAccessTTL  = 15 * time.Minute
	defaultRefreshTTL = 30 * 24 * time.Hour
	maxAccessTTL      = time.Hour
	maxRefreshTTL     = 366 * 24 * time.Hour
)

var refreshTokenPattern = regexp.MustCompile(`^rf_[A-Za-z0-9_-]{64}$`)

type sessionAccessClaims struct {
	AppID    string  `json:"app_id"`
	SID      string  `json:"sid"`
	Method   string  `json:"method"`
	DeviceID *string `json:"device_id,omitempty"`
	Type     string  `json:"type"`
	jwt.RegisteredClaims
}

// EJWTSessionConfig 定义 EJWTSessionBackend 的初始化配置。
// Secret 字节长度不得小于 security.MinJWTSecretLen（32 字节）；Issuer 与 Audience 必填。
type EJWTSessionConfig struct {
	AppID          string
	Issuer         string
	Audience       string
	Secret         string
	AccessTTL      time.Duration
	RefreshTTL     time.Duration
	RollingRefresh bool
	Now            func() time.Time
}

// EJWTSessionBackend 基于 HS256 Access JWT + 数据库 Refresh Family 的会话后端。
// 每次 Verify 都回查数据库以保证登出与密码重置立即生效；检测到旧 refresh token 重放立即撤销整条 session 家族。
type EJWTSessionBackend struct {
	appID          string
	issuer         string
	audience       string
	secret         []byte
	db             *gorm.DB
	accessTTL      int64
	refreshTTL     int64
	rollingRefresh bool
	now            func() time.Time
}

// NewJWTSessionBackend 校验配置并创建 EJWTSessionBackend 实例。
func NewJWTSessionBackend(db *gorm.DB, cfg EJWTSessionConfig) (*EJWTSessionBackend, error) {
	if db == nil {
		return nil, errors.New("auth: gorm db is required")
	}
	if !appIDPattern.MatchString(cfg.AppID) {
		return nil, errors.New("auth: invalid app id")
	}
	if len(cfg.Secret) < security.MinJWTSecretLen {
		return nil, fmt.Errorf("auth: session signing secret must contain at least %d bytes", security.MinJWTSecretLen)
	}
	if len(cfg.Issuer) == 0 || len(cfg.Issuer) > 512 || len(cfg.Audience) == 0 || len(cfg.Audience) > 512 {
		return nil, errors.New("auth: session issuer and audience must be bounded nonempty strings")
	}

	accessTTL := cfg.AccessTTL
	if accessTTL == 0 {
		accessTTL = defaultAccessTTL
	}
	if accessTTL < time.Second || accessTTL > maxAccessTTL {
		return nil, errors.New("auth: access TTL must be between 1s and 1h")
	}

	refreshTTL := cfg.RefreshTTL
	if refreshTTL == 0 {
		refreshTTL = defaultRefreshTTL
	}
	if refreshTTL < accessTTL || refreshTTL > maxRefreshTTL {
		return nil, errors.New("auth: refresh TTL must cover access TTL and be at most 366 days")
	}

	nowFn := cfg.Now
	if nowFn == nil {
		nowFn = time.Now
	}

	secret := make([]byte, len(cfg.Secret))
	copy(secret, cfg.Secret)

	return &EJWTSessionBackend{
		appID:          cfg.AppID,
		issuer:         cfg.Issuer,
		audience:       cfg.Audience,
		secret:         secret,
		db:             db,
		accessTTL:      int64(accessTTL / time.Second),
		refreshTTL:     int64(refreshTTL / time.Second),
		rollingRefresh: cfg.RollingRefresh,
		now:            nowFn,
	}, nil
}

// Issue 在调用方事务 tx 中创建新 session 并签发 HS256 access JWT 与随机 refresh token。
// 事务由调用方统一提交或回滚，保证主体建号、凭据消费与会话签发原子一致。
func (b *EJWTSessionBackend) Issue(ctx context.Context, tx *gorm.DB, identity EVerifiedIdentity, deviceID *string) (*ESessionTokens, error) {
	if tx == nil {
		return nil, errors.New("auth: transaction db is required for Issue")
	}
	if identity.AppID != b.appID {
		return nil, errSessionInvalid()
	}
	if !subjectPattern.MatchString(identity.Subject) {
		return nil, errors.New("auth: invalid session subject")
	}
	if !methodPattern.MatchString(identity.Method) {
		return nil, errors.New("auth: invalid authentication method")
	}
	if deviceID != nil {
		if _, err := uuid.Parse(*deviceID); err != nil {
			return nil, newAuthError(http.StatusUnprocessableEntity, CodeInputInvalid, "设备标识格式无效")
		}
	}

	now := b.now().Unix()
	sessionID := uuid.NewString()
	jti := uuid.NewString()
	refresh, err := generateRefreshToken()
	if err != nil {
		return nil, err
	}
	familyExpiresAt := now + b.refreshTTL

	row := EAuthSession{
		AppID:       b.appID,
		ID:          sessionID,
		Subject:     identity.Subject,
		Method:      identity.Method,
		DeviceID:    deviceID,
		AccessJTI:   jti,
		RefreshHash: digestToken(refresh),
		CreatedAt:   now,
		ExpiresAt:   familyExpiresAt,
	}
	if err := tx.WithContext(ctx).Create(&row).Error; err != nil {
		return nil, err
	}

	principal := EAuthPrincipal{
		AppID:     b.appID,
		Subject:   identity.Subject,
		SessionID: sessionID,
		Method:    identity.Method,
		DeviceID:  deviceID,
	}
	return b.signTokens(principal, now, jti, refresh, familyExpiresAt)
}

// Verify 校验 HS256 JWT 签名、签发者、受众与有效期，并查询数据库确认 session 未撤销且 access_jti 匹配。
func (b *EJWTSessionBackend) Verify(ctx context.Context, accessToken string) (*EAuthPrincipal, error) {
	if len(accessToken) == 0 || len(accessToken) > 8192 {
		return nil, errSessionInvalid()
	}

	claims := &sessionAccessClaims{}
	token, err := jwt.ParseWithClaims(
		accessToken,
		claims,
		func(*jwt.Token) (any, error) { return b.secret, nil },
		jwt.WithValidMethods([]string{jwt.SigningMethodHS256.Alg()}),
		jwt.WithIssuer(b.issuer),
		jwt.WithAudience(b.audience),
		jwt.WithExpirationRequired(),
		jwt.WithIssuedAt(),
		jwt.WithTimeFunc(b.now),
	)
	if err != nil || !token.Valid {
		return nil, errSessionInvalid()
	}

	now := b.now().Unix()
	if claims.AppID != b.appID ||
		claims.Type != security.TokenTypeAccess ||
		claims.IssuedAt == nil ||
		claims.ExpiresAt == nil ||
		claims.ID == "" ||
		claims.Subject == "" ||
		len(claims.Subject) > 255 ||
		claims.Method == "" {
		return nil, errSessionInvalid()
	}

	iat := claims.IssuedAt.Unix()
	exp := claims.ExpiresAt.Unix()
	if iat > now || exp-iat <= 0 || exp-iat > b.accessTTL {
		return nil, errSessionInvalid()
	}
	if _, err := uuid.Parse(claims.SID); err != nil {
		return nil, errSessionInvalid()
	}
	if claims.DeviceID != nil {
		if _, err := uuid.Parse(*claims.DeviceID); err != nil {
			return nil, errSessionInvalid()
		}
	}

	q := b.db.WithContext(ctx).Model(&EAuthSession{}).Where(
		"app_id = ? AND id = ? AND subject = ? AND method = ? AND access_jti = ? AND revoked_at IS NULL AND expires_at > ?",
		b.appID, claims.SID, claims.Subject, claims.Method, claims.ID, now,
	)
	if claims.DeviceID == nil {
		q = q.Where("device_id IS NULL")
	} else {
		q = q.Where("device_id = ?", *claims.DeviceID)
	}

	var count int64
	if err := q.Count(&count).Error; err != nil {
		return nil, err
	}
	if count != 1 {
		return nil, errSessionInvalid()
	}

	return &EAuthPrincipal{
		AppID:     b.appID,
		Subject:   claims.Subject,
		SessionID: claims.SID,
		Method:    claims.Method,
		DeviceID:  claims.DeviceID,
	}, nil
}

// Refresh 原子轮换 refresh token 并将旧摘要写入 auth_runtime_refresh_history。
// 若检测到历史已使用 refresh token 重放，先在事务内提交整条 session family 的撤销，再拒绝本次刷新。
// beforeRotate 在 CAS 成功且配额未满后执行；若返回错误，整次轮换事务回滚，旧 refresh 不被消费。
func (b *EJWTSessionBackend) Refresh(ctx context.Context, refreshToken string, beforeRotate RefreshHookFunc) (*ESessionTokens, error) {
	if !refreshTokenPattern.MatchString(refreshToken) {
		return nil, errSessionInvalid()
	}

	oldHash := digestToken(refreshToken)
	now := b.now().Unix()

	var (
		tokens        *ESessionTokens
		quotaExceeded bool
		hookErr       error
	)

	txErr := b.db.WithContext(ctx).Transaction(func(tx *gorm.DB) error {
		var row EAuthSession
		err := tx.Where(
			"app_id = ? AND refresh_hash = ? AND revoked_at IS NULL AND expires_at > ?",
			b.appID, oldHash, now,
		).First(&row).Error

		if err == nil {
			principal := EAuthPrincipal{
				AppID:     b.appID,
				Subject:   row.Subject,
				SessionID: row.ID,
				Method:    row.Method,
				DeviceID:  row.DeviceID,
			}

			newRefresh, genErr := generateRefreshToken()
			if genErr != nil {
				return genErr
			}
			newJTI := uuid.NewString()
			expiresAt := row.ExpiresAt
			if b.rollingRefresh {
				expiresAt = now + b.refreshTTL
			}

			// CAS 消费旧 refresh_hash，并发重复请求只有一笔能命中。
			res := tx.Model(&EAuthSession{}).Where(
				"app_id = ? AND id = ? AND refresh_hash = ? AND revoked_at IS NULL AND expires_at > ?",
				b.appID, row.ID, oldHash, now,
			).Updates(map[string]any{
				"refresh_hash": digestToken(newRefresh),
				"access_jti":   newJTI,
				"expires_at":   expiresAt,
			})
			if res.Error != nil {
				return res.Error
			}

			if res.RowsAffected == 1 {
				if b.rollingRefresh {
					if err := tx.Where("app_id = ? AND session_id = ? AND expires_at <= ?", b.appID, row.ID, now).
						Delete(&EAuthRefreshHistory{}).Error; err != nil {
						return err
					}
				}

				var historyCount int64
				if err := tx.Model(&EAuthRefreshHistory{}).
					Where("app_id = ? AND session_id = ?", b.appID, row.ID).
					Count(&historyCount).Error; err != nil {
					return err
				}
				if historyCount >= MaxRefreshHistory {
					quotaExceeded = true
					return tx.Model(&EAuthSession{}).
						Where("app_id = ? AND id = ?", b.appID, row.ID).
						Update("revoked_at", now).Error
				}

				if beforeRotate != nil {
					if err := beforeRotate(ctx, tx, principal); err != nil {
						hookErr = err
						return err
					}
				}

				history := EAuthRefreshHistory{
					AppID:       b.appID,
					RefreshHash: oldHash,
					SessionID:   row.ID,
					ExpiresAt:   expiresAt,
				}
				if err := tx.Create(&history).Error; err != nil {
					return err
				}

				signed, signErr := b.signTokens(principal, now, newJTI, newRefresh, expiresAt)
				if signErr != nil {
					return signErr
				}
				tokens = signed
				return nil
			}
		} else if !errors.Is(err, gorm.ErrRecordNotFound) {
			return err
		}

		// 未命中有效活跃 refresh：检查是否属于历史已使用 token 重放，命中则提交整条 family 撤销。
		var replayedSessionIDs []string
		if err := tx.Model(&EAuthRefreshHistory{}).
			Where("app_id = ? AND refresh_hash = ? AND expires_at > ?", b.appID, oldHash, now).
			Pluck("session_id", &replayedSessionIDs).Error; err != nil {
			return err
		}
		if len(replayedSessionIDs) > 0 {
			if err := tx.Model(&EAuthSession{}).
				Where("app_id = ? AND id IN ? AND revoked_at IS NULL", b.appID, replayedSessionIDs).
				Update("revoked_at", now).Error; err != nil {
				return err
			}
		}
		return nil
	})

	if hookErr != nil {
		return nil, hookErr
	}
	if txErr != nil {
		return nil, txErr
	}
	if quotaExceeded {
		return nil, newAuthError(http.StatusTooManyRequests, CodeRefreshQuotaExceeded, "刷新次数已达上限，请重新登录")
	}
	if tokens == nil {
		return nil, errSessionInvalid()
	}
	return tokens, nil
}

// Revoke 撤销当前主体完全匹配的单条会话。
func (b *EJWTSessionBackend) Revoke(ctx context.Context, principal EAuthPrincipal) error {
	if principal.AppID != b.appID {
		return errSessionInvalid()
	}
	q := b.db.WithContext(ctx).Model(&EAuthSession{}).Where(
		"app_id = ? AND id = ? AND subject = ? AND method = ? AND revoked_at IS NULL",
		b.appID, principal.SessionID, principal.Subject, principal.Method,
	)
	if principal.DeviceID == nil {
		q = q.Where("device_id IS NULL")
	} else {
		q = q.Where("device_id = ?", *principal.DeviceID)
	}
	return q.Update("revoked_at", b.now().Unix()).Error
}

// RevokeSubject 在调用方事务 tx 中撤销指定主体在本应用下的全部活跃会话。
func (b *EJWTSessionBackend) RevokeSubject(ctx context.Context, tx *gorm.DB, subject string) error {
	if tx == nil {
		return errors.New("auth: transaction db is required for RevokeSubject")
	}
	return tx.WithContext(ctx).Model(&EAuthSession{}).
		Where("app_id = ? AND subject = ? AND revoked_at IS NULL", b.appID, subject).
		Update("revoked_at", b.now().Unix()).Error
}

func (b *EJWTSessionBackend) signTokens(principal EAuthPrincipal, now int64, jti, refresh string, familyExpiresAt int64) (*ESessionTokens, error) {
	expiresIn := b.accessTTL
	if remaining := familyExpiresAt - now; remaining < expiresIn {
		expiresIn = remaining
	}
	if expiresIn <= 0 {
		return nil, errSessionInvalid()
	}

	claims := sessionAccessClaims{
		AppID:    b.appID,
		SID:      principal.SessionID,
		Method:   principal.Method,
		DeviceID: principal.DeviceID,
		Type:     security.TokenTypeAccess,
		RegisteredClaims: jwt.RegisteredClaims{
			Issuer:    b.issuer,
			Subject:   principal.Subject,
			Audience:  jwt.ClaimStrings{b.audience},
			IssuedAt:  jwt.NewNumericDate(time.Unix(now, 0)),
			ExpiresAt: jwt.NewNumericDate(time.Unix(now+expiresIn, 0)),
			ID:        jti,
		},
	}

	signed, err := jwt.NewWithClaims(jwt.SigningMethodHS256, claims).SignedString(b.secret)
	if err != nil {
		return nil, fmt.Errorf("auth: sign access jwt: %w", err)
	}

	return &ESessionTokens{
		AccessToken:  signed,
		RefreshToken: refresh,
		TokenType:    "Bearer",
		ExpiresIn:    expiresIn,
		Principal:    principal,
	}, nil
}

func digestToken(token string) string {
	sum := sha256.Sum256([]byte(token))
	return hex.EncodeToString(sum[:])
}

func generateRefreshToken() (string, error) {
	buf := make([]byte, 48)
	if _, err := rand.Read(buf); err != nil {
		return "", fmt.Errorf("auth: generate refresh token: %w", err)
	}
	return "rf_" + base64.RawURLEncoding.EncodeToString(buf), nil
}
