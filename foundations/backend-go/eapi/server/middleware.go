package server

import (
	"errors"
	"fmt"
	"log/slog"
	"net/http"
	"runtime/debug"
	"strings"
	"time"

	"github.com/gin-gonic/gin"
	"github.com/google/uuid"

	eapierrors "github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/errors"
	"github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/security"
)

const (
	ctxKeyRequestID = "eapi.request_id"
	ctxKeyLogger    = "eapi.logger"
	ctxKeyClaims    = "eapi.claims"

	maxRequestIDLen = 128
)

// RequestIDMiddleware 优先透传合法的 X-Request-ID（长度 <=128 且为可见 ASCII），
// 缺失或非法时自动生成 UUID，并写入 gin.Context 与响应头。
func RequestIDMiddleware() gin.HandlerFunc {
	return func(c *gin.Context) {
		rid := c.GetHeader(HeaderRequestID)
		if !isValidRequestID(rid) {
			rid = uuid.NewString()
		}
		c.Set(ctxKeyRequestID, rid)
		c.Header(HeaderRequestID, rid)
		c.Next()
	}
}

// RequestID 从 gin.Context 读取当前请求的追踪 ID；未经过中间件时返回空字符串。
func RequestID(c *gin.Context) string {
	if c == nil {
		return ""
	}
	if v, ok := c.Get(ctxKeyRequestID); ok {
		if rid, ok := v.(string); ok {
			return rid
		}
	}
	return ""
}

// RecoveryMiddleware 捕获处理链中的 panic，记录堆栈日志并输出统一 500 错误信封。
// 生产环境对外仅返回“服务器内部错误”，开发环境附带 panic 摘要。
// 对标准库哨兵 http.ErrAbortHandler 原样重新 panic，保留 net/http 连接中止语义。
func RecoveryMiddleware(log *slog.Logger, isDev bool) gin.HandlerFunc {
	if log == nil {
		log = slog.Default()
	}
	return func(c *gin.Context) {
		c.Set(ctxKeyLogger, log)
		defer func() {
			if rec := recover(); rec != nil {
				if rec == http.ErrAbortHandler {
					panic(rec)
				}
				log.Error("http handler panic recovered",
					"panic", fmt.Sprint(rec),
					"stack", string(debug.Stack()),
					"request_id", RequestID(c),
					"method", c.Request.Method,
					"path", c.Request.URL.Path,
				)
				if !c.Writer.Written() {
					WriteError(c, eapierrors.Internal(fmt.Errorf("panic: %v", rec)), isDev)
				}
				c.Abort()
			}
		}()
		c.Next()
	}
}

// RequestLoggerMiddleware 记录每个 HTTP 请求的结构化访问日志。
// 5xx 使用 Error 级别，4xx 使用 Warn 级别，其余使用 Info 级别。
func RequestLoggerMiddleware(log *slog.Logger) gin.HandlerFunc {
	if log == nil {
		log = slog.Default()
	}
	return func(c *gin.Context) {
		c.Set(ctxKeyLogger, log)
		start := time.Now()
		path := c.Request.URL.Path
		method := c.Request.Method

		c.Next()

		status := c.Writer.Status()
		latencyMs := float64(time.Since(start).Microseconds()) / 1000.0
		attrs := []any{
			"request_id", RequestID(c),
			"method", method,
			"path", path,
			"status", status,
			"latency_ms", latencyMs,
			"client_ip", c.ClientIP(),
			"user_agent", c.Request.UserAgent(),
		}

		switch {
		case status >= http.StatusInternalServerError:
			log.Error("http request", attrs...)
		case status >= http.StatusBadRequest:
			log.Warn("http request", attrs...)
		default:
			log.Info("http request", attrs...)
		}
	}
}

// AuthMiddleware 校验 Authorization: Bearer <token> 访问令牌，
// 成功后将 *security.EClaims 写入上下文，失败统一返回 401 信封并终止后续处理。
func AuthMiddleware(jwtMgr *security.EJWTManager) gin.HandlerFunc {
	return func(c *gin.Context) {
		if jwtMgr == nil {
			WriteError(c, eapierrors.Unauthorized("认证失败"), false)
			c.Abort()
			return
		}

		token, ok := extractBearerToken(c.GetHeader("Authorization"))
		if !ok {
			WriteError(c, eapierrors.Unauthorized("缺少或无效的认证凭据"), false)
			c.Abort()
			return
		}

		claims, err := jwtMgr.Verify(token, security.TokenTypeAccess)
		if err != nil {
			if errors.Is(err, security.ErrExpiredToken) {
				WriteError(c, eapierrors.Unauthorized("登录已过期，请重新登录"), false)
			} else {
				WriteError(c, eapierrors.Unauthorized("认证失败"), false)
			}
			c.Abort()
			return
		}

		c.Set(ctxKeyClaims, claims)
		c.Next()
	}
}

// ClaimsFromContext 从 gin.Context 提取 AuthMiddleware 写入的 JWT 声明。
func ClaimsFromContext(c *gin.Context) (*security.EClaims, bool) {
	if c == nil {
		return nil, false
	}
	v, ok := c.Get(ctxKeyClaims)
	if !ok {
		return nil, false
	}
	claims, ok := v.(*security.EClaims)
	return claims, ok && claims != nil
}

func isValidRequestID(id string) bool {
	if id == "" || len(id) > maxRequestIDLen {
		return false
	}
	// 拒绝空白字符（含空格与控制字符）及非 ASCII 字符，防止日志注入与头污染。
	for i := 0; i < len(id); i++ {
		ch := id[i]
		if ch <= 0x20 || ch > 0x7e {
			return false
		}
	}
	return true
}

func extractBearerToken(header string) (string, bool) {
	scheme, rest, ok := strings.Cut(strings.TrimSpace(header), " ")
	if !ok || !strings.EqualFold(scheme, "Bearer") {
		return "", false
	}
	token := strings.TrimSpace(rest)
	if token == "" {
		return "", false
	}
	return token, true
}

func loggerFromContext(c *gin.Context) *slog.Logger {
	if c != nil {
		if v, ok := c.Get(ctxKeyLogger); ok {
			if log, ok := v.(*slog.Logger); ok && log != nil {
				return log
			}
		}
	}
	return slog.Default()
}
