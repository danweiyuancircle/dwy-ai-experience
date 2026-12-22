package identity

import (
	"context"
	"errors"
	"net/http"
	"regexp"
	"slices"
	"strings"
	"unicode"

	"github.com/gin-gonic/gin"
	"github.com/google/uuid"

	eapierrors "github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/errors"
	"github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/response"
)

const (
	// CodeIdentityNotConfigured 标识尚未装配身份验证器时的拒绝错误码。
	CodeIdentityNotConfigured = "IDENTITY_NOT_CONFIGURED"

	defaultAuthorizationLimit = 4096
	maxScopeCount             = 64
	maxScopeByteLen           = 64
	principalContextKey       = "eapi.identity.principal"
)

var appIDPattern = regexp.MustCompile(`^[a-z][a-z0-9-]{0,31}$`)

// ErrIdentityNotConfigured 构造身份验证尚未配置的 401 错误，不泄露配置或凭据细节。
func ErrIdentityNotConfigured() *eapierrors.EError {
	return eapierrors.New(http.StatusUnauthorized, CodeIdentityNotConfigured, "身份验证尚未配置")
}

// EPrincipal 表示经应用验证器确认后的可信身份。
// UUID 字段均须为非零值，且必须来源于验证器已校验的账户、会话与设备。
type EPrincipal struct {
	AppID     string
	UserID    uuid.UUID
	SessionID uuid.UUID
	DeviceID  uuid.UUID
	Scopes    []string
}

// Validate 校验身份字段边界，确保应用标识、非零 UUID 及权限集合均合法。
func (p *EPrincipal) Validate() error {
	if p == nil {
		return errors.New("principal is nil")
	}
	if !appIDPattern.MatchString(p.AppID) {
		return errors.New("invalid app_id")
	}
	if p.UserID == uuid.Nil || p.SessionID == uuid.Nil || p.DeviceID == uuid.Nil {
		return errors.New("principal uuid fields must be non-nil")
	}
	if len(p.Scopes) > maxScopeCount {
		return errors.New("scopes count exceeds limit")
	}
	for _, s := range p.Scopes {
		if len(s) < 1 || len(s) > maxScopeByteLen {
			return errors.New("invalid scope length")
		}
	}
	return nil
}

// HasScope 判断当前身份是否拥有指定权限标识。
func (p *EPrincipal) HasScope(scope string) bool {
	if p == nil {
		return false
	}
	return slices.Contains(p.Scopes, scope)
}

// IdentityVerifier 定义应用独立的凭据验证契约；实现方须校验签名、目标应用及会话/设备状态。
type IdentityVerifier interface {
	Verify(ctx context.Context, token string) (*EPrincipal, error)
}

// EDenyIdentityVerifier 为 fail-closed 默认验证器，拒绝所有凭据并返回 ErrIdentityNotConfigured。
type EDenyIdentityVerifier struct{}

// Verify 始终返回身份验证未配置错误。
func (EDenyIdentityVerifier) Verify(context.Context, string) (*EPrincipal, error) {
	return nil, ErrIdentityNotConfigured()
}

// NewMiddleware 创建显式绑定应用与验证器的 Gin Bearer 鉴权中间件。
// 构造期校验 appID 格式、verifier 非空及 authLimit>=1（默认 4096 字节）。
// 鉴权失败时写入 401 统一错误信封并中止后续处理链；成功后将 *EPrincipal 存入上下文。
func NewMiddleware(appID string, verifier IdentityVerifier, authLimit ...int) (gin.HandlerFunc, error) {
	limit := defaultAuthorizationLimit
	if len(authLimit) > 0 {
		limit = authLimit[0]
	}
	if !appIDPattern.MatchString(appID) || verifier == nil || limit < 1 {
		return nil, errors.New("invalid identity boundary")
	}

	return func(c *gin.Context) {
		raw := c.GetHeader("Authorization")
		if len(raw) > limit {
			abortUnauthorized(c, eapierrors.Unauthorized(""))
			return
		}
		scheme, token, ok := strings.Cut(raw, " ")
		if !ok || !strings.EqualFold(scheme, "bearer") || token == "" || strings.IndexFunc(token, unicode.IsSpace) >= 0 {
			abortUnauthorized(c, eapierrors.Unauthorized(""))
			return
		}

		principal, err := verifier.Verify(c.Request.Context(), token)
		if err != nil {
			abortUnauthorized(c, resolveAuthError(err))
			return
		}
		if err := principal.Validate(); err != nil || principal.AppID != appID {
			abortUnauthorized(c, eapierrors.Unauthorized(""))
			return
		}

		c.Set(principalContextKey, principal)
		c.Next()
	}, nil
}

// FromContext 从 Gin 请求上下文提取已校验的可信身份。
func FromContext(c *gin.Context) (*EPrincipal, bool) {
	if c == nil {
		return nil, false
	}
	val, exists := c.Get(principalContextKey)
	if !exists {
		return nil, false
	}
	p, ok := val.(*EPrincipal)
	return p, ok && p != nil
}

func resolveAuthError(err error) *eapierrors.EError {
	if e, ok := eapierrors.As(err); ok && e.HTTPStatus == http.StatusUnauthorized {
		return e
	}
	return eapierrors.Unauthorized("")
}

func abortUnauthorized(c *gin.Context, err *eapierrors.EError) {
	c.AbortWithStatusJSON(http.StatusUnauthorized, response.Error(err.Code, err.Message, err.Details))
}
