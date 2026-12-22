package apikey

import (
	"bytes"
	"context"
	"errors"
	"fmt"
	"io"
	"net/http"
	"regexp"
	"time"

	"github.com/gin-gonic/gin"
	"github.com/redis/go-redis/v9"
	"gorm.io/gorm"

	"github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/dt"
	eapierrors "github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/errors"
	"github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/server"
)

const (
	ctxKeySDKUser = "eapi.apikey.sdk_user"

	headerAPIKey    = "X-Api-Key"
	headerTimestamp = "X-Timestamp"
	headerNonce     = "X-Nonce"
	headerSignature = "X-Signature"

	dailyCounterTTLSeconds = 86400
)

var (
	errRequestTooLarge = errors.New("apikey: request body exceeds max allowed size")

	timestampHeaderPattern = regexp.MustCompile(`^[0-9]{1,12}$`)
	signatureHeaderPattern = regexp.MustCompile(`^[a-f0-9]{64}$`)

	incrWithTTLScript = redis.NewScript(`
local count = redis.call("INCR", KEYS[1])
if count == 1 then
	redis.call("EXPIRE", KEYS[1], ARGV[1])
end
return count
`)
)

// RegisterKeyRoutes 在路由组 rg 上挂载自助 API Key 管理接口：
// GET ""、POST "" (201)、POST "/reset"、DELETE "" (204)。
// 所有响应均附带 Cache-Control: private, no-store；requireOwnerID 负责鉴权并返回当前用户 ID。
func RegisterKeyRoutes(
	rg *gin.RouterGroup,
	svc *EAPIKeyService,
	cfg EAPIKeyConfig,
	requireOwnerID func(*gin.Context) (int64, error),
) {
	resolved := cfg.WithDefaults()
	noStore := func(c *gin.Context) {
		c.Header("Cache-Control", "private, no-store")
		c.Next()
	}

	rg.GET("", noStore, func(c *gin.Context) {
		ownerID, err := requireOwnerID(c)
		if err != nil {
			server.WriteError(c, err, false)
			return
		}
		key, err := svc.GetKey(c.Request.Context(), ownerID, resolved.Client)
		if err != nil {
			server.WriteError(c, err, false)
			return
		}
		if key == nil {
			server.WriteOK[*EAPIKeyResponse](c, nil)
			return
		}
		server.WriteOK(c, toKeyResponse(key))
	})

	rg.POST("", noStore, func(c *gin.Context) {
		ownerID, err := requireOwnerID(c)
		if err != nil {
			server.WriteError(c, err, false)
			return
		}
		key, err := svc.CreateKey(c.Request.Context(), ownerID, resolved.Client)
		if err != nil {
			server.WriteError(c, err, false)
			return
		}
		server.WriteCreated(c, toCreatedResponse(key))
	})

	rg.POST("/reset", noStore, func(c *gin.Context) {
		ownerID, err := requireOwnerID(c)
		if err != nil {
			server.WriteError(c, err, false)
			return
		}
		key, err := svc.ResetKey(c.Request.Context(), ownerID, resolved.Client)
		if err != nil {
			server.WriteError(c, err, false)
			return
		}
		server.WriteOK(c, toCreatedResponse(key))
	})

	rg.DELETE("", noStore, func(c *gin.Context) {
		ownerID, err := requireOwnerID(c)
		if err != nil {
			server.WriteError(c, err, false)
			return
		}
		if err := svc.RevokeKey(c.Request.Context(), ownerID, resolved.Client); err != nil {
			server.WriteError(c, err, false)
			return
		}
		c.Status(http.StatusNoContent)
	})
}

// NewSDKAuthMiddleware 构造 SDK 签名鉴权中间件：
// 校验请求头格式（422）、密钥与吊销状态、IP 白名单、时间戳窗口、请求体大小上限（413 REQUEST_TOO_LARGE）、
// HMAC-SHA256 签名、Redis Nonce 防重放（401）、宿主用户解析、日调用次数限流（429 HTTP_429），
// 并节流更新 last_used_at / last_used_ip，成功后将用户写入 gin.Context。
//
// 安全约束：白名单校验依赖 c.ClientIP()，宿主必须在 Gin Engine 上显式配置
// engine.SetTrustedProxies(...)（仅信任实际反向代理网段或传 nil 禁用转发头），
// 否则客户端可伪造 X-Forwarded-For 绕过 IP 白名单。
func NewSDKAuthMiddleware(
	db *gorm.DB,
	rdb redis.Cmdable,
	cfg EAPIKeyConfig,
	resolveUser func(context.Context, int64) (any, error),
) gin.HandlerFunc {
	resolved := cfg.WithDefaults()
	maxBodyBytes := resolved.MaxBodyBytes
	if maxBodyBytes <= 0 {
		maxBodyBytes = DefaultMaxBodyBytes
	}
	prefix := fmt.Sprintf("%s:sdk:%s", resolved.Namespace, resolved.Client)

	return func(c *gin.Context) {
		apiKey := c.GetHeader(headerAPIKey)
		timestamp := c.GetHeader(headerTimestamp)
		nonce := c.GetHeader(headerNonce)
		signature := c.GetHeader(headerSignature)

		if fieldErrs := validateAuthHeaders(apiKey, timestamp, nonce, signature); len(fieldErrs) > 0 {
			server.WriteError(c, eapierrors.Validation(fieldErrs), false)
			c.Abort()
			return
		}

		ctx := c.Request.Context()
		var key EAPIKey
		err := db.WithContext(ctx).
			Where("access_key = ? AND client = ?", apiKey, resolved.Client).
			First(&key).Error
		if errors.Is(err, gorm.ErrRecordNotFound) {
			server.WriteError(c, eapierrors.Unauthorized("认证失败"), false)
			c.Abort()
			return
		}
		if err != nil {
			server.WriteError(c, eapierrors.Internal(err), false)
			c.Abort()
			return
		}

		clientIP := c.ClientIP()
		if key.RevokedAt != nil || !IPInWhitelist(clientIP, key.IPWhitelist) {
			server.WriteError(c, eapierrors.Unauthorized("认证失败"), false)
			c.Abort()
			return
		}

		nowUnix := time.Now().Unix()
		if !verifyTimestampAt(timestamp, resolved.TimestampDriftSeconds, nowUnix) {
			server.WriteError(c, eapierrors.Unauthorized("认证失败"), false)
			c.Abort()
			return
		}

		body, err := readAndRestoreBody(c.Request, maxBodyBytes)
		if errors.Is(err, errRequestTooLarge) {
			server.WriteError(c, eapierrors.New(http.StatusRequestEntityTooLarge, CodeRequestTooLarge, "请求体超出允许大小限制"), false)
			c.Abort()
			return
		}
		if err != nil {
			server.WriteError(c, eapierrors.Internal(err), false)
			c.Abort()
			return
		}

		if !verifySignatureAt(
			key.SignSecret,
			c.Request.Method,
			c.Request.URL.Path,
			NormalizeQuery(c.Request.URL.RawQuery),
			timestamp,
			nonce,
			body,
			signature,
			resolved.TimestampDriftSeconds,
			nowUnix,
		) {
			server.WriteError(c, eapierrors.Unauthorized("认证失败"), false)
			c.Abort()
			return
		}

		nonceKey := fmt.Sprintf("%s:nonce:%s:%s", prefix, apiKey, nonce)
		nonceTTL := time.Duration(NonceWindowSeconds(resolved.TimestampDriftSeconds)) * time.Second
		acquired, err := rdb.SetNX(ctx, nonceKey, "1", nonceTTL).Result()
		if err != nil {
			server.WriteError(c, eapierrors.Internal(err), false)
			c.Abort()
			return
		}
		if !acquired {
			server.WriteError(c, eapierrors.Unauthorized("认证失败"), false)
			c.Abort()
			return
		}

		user, err := resolveUser(ctx, key.UserID)
		if err != nil {
			if _, ok := eapierrors.As(err); ok {
				server.WriteError(c, err, false)
			} else {
				server.WriteError(c, eapierrors.Unauthorized("认证失败"), false)
			}
			c.Abort()
			return
		}
		if user == nil {
			server.WriteError(c, eapierrors.Unauthorized("认证失败"), false)
			c.Abort()
			return
		}

		now := dt.Now()
		limit := key.DailyCallLimit
		if limit == nil {
			limit = resolved.DailyCallLimit
		}
		if limit != nil {
			counterKey := fmt.Sprintf("%s:daily:%s:%s", prefix, apiKey, now.Format(dt.DateLayout))
			count, err := incrWithTTLScript.Run(ctx, rdb, []string{counterKey}, dailyCounterTTLSeconds).Int64()
			if err != nil {
				server.WriteError(c, eapierrors.Internal(err), false)
				c.Abort()
				return
			}
			if count > int64(*limit) {
				server.WriteError(c, eapierrors.New(http.StatusTooManyRequests, CodeTooManyRequests, "API Key 已达到每日调用上限"), false)
				c.Abort()
				return
			}
		}

		if key.LastUsedAt == nil || now.Sub(*key.LastUsedAt) >= time.Duration(resolved.UsageUpdateSeconds)*time.Second {
			_ = db.WithContext(ctx).
				Model(&EAPIKey{}).
				Where("id = ?", key.ID).
				Updates(map[string]any{
					"last_used_at": now,
					"last_used_ip": clientIP,
					"updated_at":   now,
				}).Error
		}

		c.Set(ctxKeySDKUser, user)
		c.Next()
	}
}

// SDKUserFromContext 从 gin.Context 提取 NewSDKAuthMiddleware 写入的宿主用户对象。
func SDKUserFromContext(c *gin.Context) (any, bool) {
	if c == nil {
		return nil, false
	}
	v, ok := c.Get(ctxKeySDKUser)
	return v, ok && v != nil
}

func validateAuthHeaders(apiKey, timestamp, nonce, signature string) []eapierrors.EFieldError {
	var errs []eapierrors.EFieldError
	if len(apiKey) < 1 || len(apiKey) > 64 {
		errs = append(errs, eapierrors.EFieldError{Field: "x-api-key", Message: "长度必须在 1 到 64 之间"})
	}
	if !timestampHeaderPattern.MatchString(timestamp) {
		errs = append(errs, eapierrors.EFieldError{Field: "x-timestamp", Message: "必须为 1 到 12 位数字时间戳"})
	}
	if len(nonce) < 1 || len(nonce) > 64 {
		errs = append(errs, eapierrors.EFieldError{Field: "x-nonce", Message: "长度必须在 1 到 64 之间"})
	}
	if !signatureHeaderPattern.MatchString(signature) {
		errs = append(errs, eapierrors.EFieldError{Field: "x-signature", Message: "必须为 64 位小写十六进制签名"})
	}
	return errs
}

func readAndRestoreBody(req *http.Request, maxBytes int64) ([]byte, error) {
	if req.Body == nil {
		return nil, nil
	}
	if maxBytes > 0 && req.ContentLength > maxBytes {
		return nil, errRequestTooLarge
	}
	origBody := req.Body
	defer func() { _ = origBody.Close() }()

	body, err := io.ReadAll(io.LimitReader(origBody, maxBytes+1))
	if err != nil {
		return nil, err
	}
	if int64(len(body)) > maxBytes {
		return nil, errRequestTooLarge
	}
	req.Body = io.NopCloser(bytes.NewReader(body))
	return body, nil
}

func toKeyResponse(key *EAPIKey) EAPIKeyResponse {
	return EAPIKeyResponse{
		UUID:             key.UUID,
		AccessKey:        key.AccessKey,
		SignSecretMasked: MaskSignSecret(key.SignSecret),
		CreatedAt:        key.CreatedAt,
		LastUsedAt:       key.LastUsedAt,
	}
}

func toCreatedResponse(key *EAPIKey) EAPIKeyCreatedResponse {
	return EAPIKeyCreatedResponse{
		UUID:       key.UUID,
		AccessKey:  key.AccessKey,
		SignSecret: key.SignSecret,
		CreatedAt:  key.CreatedAt,
	}
}
