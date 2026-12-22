package auth

import (
	"context"
	"net/http"
	"strings"

	"github.com/gin-gonic/gin"

	"github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/server"
)

const (
	principalContextKey      = "eapi.auth.principal"
	defaultMaxAuthBodyBytes  = 163840
	defaultAuthHeaderMaxSize = 8192
)

// ProfileLoader 将已认证主体加载为返回给客户端的业务资料（不包含内部证明字段）。
type ProfileLoader func(ctx context.Context, principal EAuthPrincipal) (any, error)

type routeConfig struct {
	profileLoader    ProfileLoader
	isDev            bool
	maxBodyBytes     int64
	maxAuthHeaderLen int
}

// RouteOption 配置 InstallRuntimeRoutes 的行为选项。
type RouteOption func(*routeConfig)

// WithProfileLoader 设置登录、注册、刷新与换绑邮箱响应中的 user 资料加载回调。
func WithProfileLoader(loader ProfileLoader) RouteOption {
	return func(c *routeConfig) {
		c.profileLoader = loader
	}
}

// WithDevMode 控制 5xx 错误是否附带底层错误摘要（生产环境默认 false）。
func WithDevMode(isDev bool) RouteOption {
	return func(c *routeConfig) {
		c.isDev = isDev
	}
}

// WithMaxAuthBodyBytes 覆盖认证路由请求体字节上限（默认 160 KiB）。
func WithMaxAuthBodyBytes(n int64) RouteOption {
	return func(c *routeConfig) {
		if n > 0 {
			c.maxBodyBytes = n
		}
	}
}

// EAuthBinding 暴露供业务路由复用的 Gin 鉴权中间件。
type EAuthBinding struct {
	Runtime          *EAuthRuntime
	RequirePrincipal gin.HandlerFunc
	OptionalAuth     gin.HandlerFunc
}

// PrincipalFromContext 从 Gin 上下文读取 RequirePrincipal 或 OptionalAuth 注入的认证主体。
func PrincipalFromContext(c *gin.Context) (*EAuthPrincipal, bool) {
	v, ok := c.Get(principalContextKey)
	if !ok {
		return nil, false
	}
	p, ok := v.(*EAuthPrincipal)
	return p, ok && p != nil
}

// RequirePrincipal 返回强制校验 Bearer Access Token 的 Gin 中间件。
func RequirePrincipal(rt *EAuthRuntime, isDev bool) gin.HandlerFunc {
	return buildPrincipalMiddleware(rt, false, defaultAuthHeaderMaxSize, isDev)
}

// OptionalPrincipal 返回允许匿名访问的 Gin 中间件；存在但无效的 Bearer 头仍严格拒绝，绝不静默降级。
func OptionalPrincipal(rt *EAuthRuntime, isDev bool) gin.HandlerFunc {
	return buildPrincipalMiddleware(rt, true, defaultAuthHeaderMaxSize, isDev)
}

func buildPrincipalMiddleware(rt *EAuthRuntime, optional bool, maxHeaderLen int, isDev bool) gin.HandlerFunc {
	return func(c *gin.Context) {
		headers := c.Request.Header.Values("Authorization")
		if len(headers) == 0 {
			if optional {
				c.Next()
				return
			}
			c.Header("Cache-Control", "no-store")
			server.WriteError(c, newAuthError(http.StatusUnauthorized, CodeSessionInvalid, "认证失败"), isDev)
			c.Abort()
			return
		}
		if len(headers) != 1 || len(headers[0]) > maxHeaderLen {
			c.Header("Cache-Control", "no-store")
			server.WriteError(c, newAuthError(http.StatusUnauthorized, CodeSessionInvalid, "认证失败"), isDev)
			c.Abort()
			return
		}
		scheme, token, found := strings.Cut(headers[0], " ")
		if !found || !strings.EqualFold(scheme, "bearer") || token == "" || strings.ContainsAny(token, " \t\r\n") {
			c.Header("Cache-Control", "no-store")
			server.WriteError(c, newAuthError(http.StatusUnauthorized, CodeSessionInvalid, "认证失败"), isDev)
			c.Abort()
			return
		}

		principal, err := rt.Verify(c.Request.Context(), token)
		if err != nil {
			c.Header("Cache-Control", "no-store")
			server.WriteError(c, err, isDev)
			c.Abort()
			return
		}
		c.Set(principalContextKey, principal)
		c.Next()
	}
}

// --- HTTP 请求 DTO ---

type emailCodeReq struct {
	Email   string `json:"email" binding:"required,min=3,max=254"`
	Purpose string `json:"purpose" binding:"required,oneof=register password_reset"`
}

type registerReq struct {
	Email          string  `json:"email" binding:"required,min=3,max=254"`
	Password       string  `json:"password" binding:"required,min=1,max=72"`
	Code           string  `json:"code" binding:"required,len=6"`
	ChallengeID    string  `json:"challenge_id" binding:"required,uuid"`
	DeviceID       *string `json:"device_id,omitempty"`
	AdmissionProof string  `json:"admission_proof,omitempty"`
}

type emailLoginReq struct {
	Email          string  `json:"email" binding:"required,min=3,max=254"`
	Password       string  `json:"password" binding:"required,min=1,max=72"`
	DeviceID       *string `json:"device_id,omitempty"`
	AdmissionProof string  `json:"admission_proof,omitempty"`
}

type usernameLoginReq struct {
	Username       string  `json:"username" binding:"required,min=1,max=64"`
	Password       string  `json:"password" binding:"required,min=1,max=72"`
	DeviceID       *string `json:"device_id,omitempty"`
	AdmissionProof string  `json:"admission_proof,omitempty"`
}

type passwordResetReq struct {
	Email       string `json:"email" binding:"required,min=3,max=254"`
	Password    string `json:"password" binding:"required,min=1,max=72"`
	Code        string `json:"code" binding:"required,len=6"`
	ChallengeID string `json:"challenge_id" binding:"required,uuid"`
}

type passwordChangeReq struct {
	OldPassword string `json:"old_password" binding:"required,min=1,max=72"`
	NewPassword string `json:"new_password" binding:"required,min=1,max=72"`
}

type googleLoginReq struct {
	IDToken        string  `json:"id_token" binding:"required,min=1,max=16384"`
	DeviceID       *string `json:"device_id,omitempty"`
	AdmissionProof string  `json:"admission_proof,omitempty"`
}

type externalLoginReq struct {
	Provider       string  `json:"provider" binding:"required,min=1,max=64"`
	Credential     string  `json:"credential" binding:"required,min=1,max=16384"`
	DeviceID       *string `json:"device_id,omitempty"`
	AdmissionProof string  `json:"admission_proof,omitempty"`
}

type reauthReq struct {
	Method     string `json:"method" binding:"required,oneof=email username external"`
	Identifier string `json:"identifier,omitempty"`
	Password   string `json:"password,omitempty"`
	Credential string `json:"credential,omitempty"`
}

type usernameBindReq struct {
	Username string `json:"username" binding:"required,min=1,max=64"`
	Password string `json:"password" binding:"required,min=1,max=72"`
}

type externalBindReq struct {
	Provider         string    `json:"provider" binding:"required,min=1,max=64"`
	Credential       string    `json:"credential" binding:"required,min=1,max=16384"`
	Reauthentication reauthReq `json:"reauthentication" binding:"required"`
}

type unlinkReq struct {
	Kind             string    `json:"kind" binding:"required,oneof=email username external"`
	Value            string    `json:"value" binding:"required,min=1,max=255"`
	Provider         string    `json:"provider,omitempty"`
	Issuer           string    `json:"issuer,omitempty"`
	Reauthentication reauthReq `json:"reauthentication" binding:"required"`
}

type emailUpdateCodeReq struct {
	Email            string    `json:"email" binding:"required,min=3,max=254"`
	Reauthentication reauthReq `json:"reauthentication" binding:"required"`
}

type emailUpdateReq struct {
	Email          string  `json:"email" binding:"required,min=3,max=254"`
	Code           string  `json:"code" binding:"required,len=6"`
	ChallengeID    string  `json:"challenge_id" binding:"required,uuid"`
	NewPassword    *string `json:"new_password,omitempty"`
	AdmissionProof string  `json:"admission_proof,omitempty"`
}

type refreshReq struct {
	RefreshToken   string `json:"refresh_token" binding:"required,min=1,max=8192"`
	AdmissionProof string `json:"admission_proof,omitempty"`
}

// InstallRuntimeRoutes 在指定 Gin 路由组下安装完整的认证端点，返回可供业务路由复用的 EAuthBinding。
// 所有认证响应自动附加 Cache-Control: no-store，错误统一经 server.WriteError 序列化。
func InstallRuntimeRoutes(rg *gin.RouterGroup, rt *EAuthRuntime, opts ...RouteOption) *EAuthBinding {
	cfg := routeConfig{
		maxBodyBytes:     defaultMaxAuthBodyBytes,
		maxAuthHeaderLen: defaultAuthHeaderMaxSize,
	}
	for _, opt := range opts {
		if opt != nil {
			opt(&cfg)
		}
	}

	requireAuth := buildPrincipalMiddleware(rt, false, cfg.maxAuthHeaderLen, cfg.isDev)
	optionalAuth := buildPrincipalMiddleware(rt, true, cfg.maxAuthHeaderLen, cfg.isDev)

	// 认证路由统一强制 no-store 与请求体上限。
	rg.Use(func(c *gin.Context) {
		c.Header("Cache-Control", "no-store")
		if c.Request.Body != nil {
			c.Request.Body = http.MaxBytesReader(c.Writer, c.Request.Body, cfg.maxBodyBytes)
		}
		c.Next()
	})

	writeErr := func(c *gin.Context, err error) {
		server.WriteError(c, err, cfg.isDev)
	}

	writeTokens := func(c *gin.Context, tokens *ESessionTokens) {
		var user any
		if cfg.profileLoader != nil {
			loaded, err := cfg.profileLoader(c.Request.Context(), tokens.Principal)
			if err != nil {
				writeErr(c, err)
				return
			}
			user = loaded
		} else {
			user = map[string]any{"subject": tokens.Principal.Subject}
		}
		server.WriteOK(c, map[string]any{
			"access_token":  tokens.AccessToken,
			"refresh_token": tokens.RefreshToken,
			"token_type":    tokens.TokenType,
			"expires_in":    tokens.ExpiresIn,
			"user":          user,
		})
	}

	reauthenticate := func(c *gin.Context, req reauthReq, purpose string) (*EVerifiedIdentity, error) {
		method := req.Method
		if method == MethodExternal {
			if req.Identifier == "" {
				return nil, newAuthError(http.StatusUnprocessableEntity, CodeInputInvalid, "第三方配置名称缺失")
			}
			method = req.Identifier
		}
		return rt.Authenticate(c.Request.Context(), method, req.Identifier, req.Password, req.Credential, c.ClientIP(), purpose)
	}

	rg.GET("/capabilities", func(c *gin.Context) {
		server.WriteOK(c, rt.Capabilities())
	})

	rg.POST("/email/code", func(c *gin.Context) {
		req, err := server.BindJSON[emailCodeReq](c)
		if err != nil {
			writeErr(c, err)
			return
		}
		lang := ResolveEmailLanguage(c.GetHeader("Accept-Language"))
		ch, err := rt.SendEmailCode(c.Request.Context(), req.Email, req.Purpose, c.ClientIP(), lang)
		if err != nil {
			writeErr(c, err)
			return
		}
		server.WriteOK(c, ch)
	})

	rg.POST("/register", func(c *gin.Context) {
		req, err := server.BindJSON[registerReq](c)
		if err != nil {
			writeErr(c, err)
			return
		}
		tokens, err := rt.RegisterEmail(c.Request.Context(), req.Email, req.Password, req.Code, req.ChallengeID, req.DeviceID, c.ClientIP(), req.AdmissionProof)
		if err != nil {
			writeErr(c, err)
			return
		}
		writeTokens(c, tokens)
	})

	rg.POST("/login", func(c *gin.Context) {
		req, err := server.BindJSON[emailLoginReq](c)
		if err != nil {
			writeErr(c, err)
			return
		}
		tokens, err := rt.Login(c.Request.Context(), MethodEmail, req.Email, req.Password, "", req.DeviceID, c.ClientIP(), req.AdmissionProof)
		if err != nil {
			writeErr(c, err)
			return
		}
		writeTokens(c, tokens)
	})

	rg.POST("/username/login", func(c *gin.Context) {
		req, err := server.BindJSON[usernameLoginReq](c)
		if err != nil {
			writeErr(c, err)
			return
		}
		tokens, err := rt.Login(c.Request.Context(), MethodUsername, req.Username, req.Password, "", req.DeviceID, c.ClientIP(), req.AdmissionProof)
		if err != nil {
			writeErr(c, err)
			return
		}
		writeTokens(c, tokens)
	})

	rg.POST("/password/reset", func(c *gin.Context) {
		req, err := server.BindJSON[passwordResetReq](c)
		if err != nil {
			writeErr(c, err)
			return
		}
		if err := rt.ResetPassword(c.Request.Context(), req.Email, req.Password, req.Code, req.ChallengeID, c.ClientIP()); err != nil {
			writeErr(c, err)
			return
		}
		server.WriteOK(c, map[string]string{"status": "completed"})
	})

	rg.POST("/google", func(c *gin.Context) {
		req, err := server.BindJSON[googleLoginReq](c)
		if err != nil {
			writeErr(c, err)
			return
		}
		if _, ok := rt.providers["google"]; !ok {
			writeErr(c, newAuthError(http.StatusServiceUnavailable, CodeGoogleNotConfigured, "Google 登录未配置"))
			return
		}
		tokens, err := rt.Login(c.Request.Context(), "google", "", "", req.IDToken, req.DeviceID, c.ClientIP(), req.AdmissionProof)
		if err != nil {
			writeErr(c, err)
			return
		}
		writeTokens(c, tokens)
	})

	rg.POST("/external/login", func(c *gin.Context) {
		req, err := server.BindJSON[externalLoginReq](c)
		if err != nil {
			writeErr(c, err)
			return
		}
		tokens, err := rt.Login(c.Request.Context(), req.Provider, "", "", req.Credential, req.DeviceID, c.ClientIP(), req.AdmissionProof)
		if err != nil {
			writeErr(c, err)
			return
		}
		writeTokens(c, tokens)
	})

	rg.POST("/refresh", func(c *gin.Context) {
		req, err := server.BindJSON[refreshReq](c)
		if err != nil {
			writeErr(c, err)
			return
		}
		tokens, err := rt.Refresh(c.Request.Context(), req.RefreshToken, req.AdmissionProof)
		if err != nil {
			writeErr(c, err)
			return
		}
		writeTokens(c, tokens)
	})

	// 以下接口需要有效会话身份。
	rg.POST("/logout", requireAuth, func(c *gin.Context) {
		p, _ := PrincipalFromContext(c)
		if err := rt.Logout(c.Request.Context(), *p); err != nil {
			writeErr(c, err)
			return
		}
		server.WriteOK[any](c, nil)
	})

	rg.GET("/identities", requireAuth, func(c *gin.Context) {
		p, _ := PrincipalFromContext(c)
		list, err := rt.ListIdentities(c.Request.Context(), *p)
		if err != nil {
			writeErr(c, err)
			return
		}
		server.WriteOK(c, list)
	})

	rg.POST("/password/change", requireAuth, func(c *gin.Context) {
		req, err := server.BindJSON[passwordChangeReq](c)
		if err != nil {
			writeErr(c, err)
			return
		}
		p, _ := PrincipalFromContext(c)
		if err := rt.ChangePassword(c.Request.Context(), *p, req.OldPassword, req.NewPassword); err != nil {
			writeErr(c, err)
			return
		}
		server.WriteOK(c, map[string]string{"status": "completed"})
	})

	rg.POST("/username/bind", requireAuth, func(c *gin.Context) {
		req, err := server.BindJSON[usernameBindReq](c)
		if err != nil {
			writeErr(c, err)
			return
		}
		p, _ := PrincipalFromContext(c)
		if err := rt.BindUsername(c.Request.Context(), *p, req.Username, req.Password); err != nil {
			writeErr(c, err)
			return
		}
		server.WriteOK(c, map[string]string{"status": "completed"})
	})

	rg.POST("/external/bind", requireAuth, func(c *gin.Context) {
		req, err := server.BindJSON[externalBindReq](c)
		if err != nil {
			writeErr(c, err)
			return
		}
		p, _ := PrincipalFromContext(c)
		proof, err := reauthenticate(c, req.Reauthentication, AuthPurposeBind)
		if err != nil {
			writeErr(c, err)
			return
		}
		if err := rt.BindExternal(c.Request.Context(), *p, req.Provider, req.Credential, *proof); err != nil {
			writeErr(c, err)
			return
		}
		server.WriteOK(c, map[string]string{"status": "completed"})
	})

	rg.POST("/identity/unlink", requireAuth, func(c *gin.Context) {
		req, err := server.BindJSON[unlinkReq](c)
		if err != nil {
			writeErr(c, err)
			return
		}
		kind := req.Kind
		if kind == IdentityKindExternal {
			if req.Provider == "" {
				writeErr(c, newAuthError(http.StatusUnprocessableEntity, CodeInputInvalid, "第三方配置名称缺失"))
				return
			}
			kind = req.Provider
		}
		p, _ := PrincipalFromContext(c)
		proof, err := reauthenticate(c, req.Reauthentication, AuthPurposeUnlink)
		if err != nil {
			writeErr(c, err)
			return
		}
		if err := rt.UnlinkIdentity(c.Request.Context(), *p, kind, req.Value, req.Issuer, *proof); err != nil {
			writeErr(c, err)
			return
		}
		server.WriteOK(c, map[string]string{"status": "completed"})
	})

	rg.POST("/email/update/code", requireAuth, func(c *gin.Context) {
		req, err := server.BindJSON[emailUpdateCodeReq](c)
		if err != nil {
			writeErr(c, err)
			return
		}
		p, _ := PrincipalFromContext(c)
		proof, err := reauthenticate(c, req.Reauthentication, AuthPurposeEmailUpdate)
		if err != nil {
			writeErr(c, err)
			return
		}
		lang := ResolveEmailLanguage(c.GetHeader("Accept-Language"))
		ch, err := rt.SendEmailUpdateCode(c.Request.Context(), *p, req.Email, *proof, c.ClientIP(), lang)
		if err != nil {
			writeErr(c, err)
			return
		}
		server.WriteOK(c, ch)
	})

	rg.POST("/email/update", requireAuth, func(c *gin.Context) {
		req, err := server.BindJSON[emailUpdateReq](c)
		if err != nil {
			writeErr(c, err)
			return
		}
		p, _ := PrincipalFromContext(c)
		tokens, err := rt.UpdateEmail(c.Request.Context(), *p, req.Email, req.Code, req.ChallengeID, req.NewPassword, c.ClientIP(), req.AdmissionProof)
		if err != nil {
			writeErr(c, err)
			return
		}
		writeTokens(c, tokens)
	})

	return &EAuthBinding{
		Runtime:          rt,
		RequirePrincipal: requireAuth,
		OptionalAuth:     optionalAuth,
	}
}
