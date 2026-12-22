package admin

import (
	"crypto/rand"
	"crypto/sha256"
	"crypto/subtle"
	"encoding/base64"
	"errors"
	"net"
	"net/http"
	"net/url"
	"regexp"
	"strings"
	"sync"
	"time"

	"github.com/gin-gonic/gin"
	"golang.org/x/crypto/pbkdf2"

	eapierrors "github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/errors"
	"github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/security"
	"github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/server"
)

const (
	// DefaultCookieName 是独立的管理员会话 Cookie 名称，避免与业务端凭证混淆。
	DefaultCookieName = "dwy_admin_session"
	// DefaultSessionTTL 是管理员会话默认有效期（12 小时）。
	DefaultSessionTTL = 12 * time.Hour
	// DefaultRateLimitWindow 是登录失败限流滑动窗口（5 分钟）。
	DefaultRateLimitWindow = 5 * time.Minute
	// DefaultRateLimitMaxAttempts 是滑动窗口内每来源最大登录失败次数。
	DefaultRateLimitMaxAttempts = 5

	pbkdf2Iterations    = 200_000
	pbkdf2KeyLen        = 32
	pbkdf2SaltLen       = 16
	maxAdminSessions    = 1024
	maxRateLimitBuckets = 4096
	maxPasswordBytes    = 72
	maxBodyBytes        = 16384
	adminContextKey     = "eapi.auth.admin.session"
)

const (
	CodeAdminNotConfigured      = "ADMIN_NOT_CONFIGURED"
	CodeAdminInvalidCredentials = "ADMIN_INVALID_CREDENTIALS"
	CodeAdminRateLimited        = "ADMIN_RATE_LIMITED"
	CodeAdminUnauthorized       = "ADMIN_UNAUTHORIZED"
	CodeAdminCSRFRejected       = "ADMIN_CSRF_REJECTED"
)

var cookieNamePattern = regexp.MustCompile(`^[A-Za-z0-9._-]{1,64}$`)

// EAdminAuthConfig 定义独立管理员会话认证的配置。
// PasswordHash（bcrypt）与 Password（明文，初始化时立即转为加盐 PBKDF2-SHA256 摘要，不留存明文）二选一；
// 若均为空则默认 fail-closed，拒绝所有登录。
type EAdminAuthConfig struct {
	Username       string
	PasswordHash   string
	Password       string
	CookieName     string
	CookiePath     string
	CookieDomain   string
	CookieSecure   bool
	CookieSameSite http.SameSite
	SessionTTL     time.Duration
	// AllowedOrigins 允许发起带状态变更请求（登录/登出/写操作）的 Origin 白名单（不含末尾斜杠）。
	// 为空时校验 Origin/Referer 与请求 Host 同源。
	AllowedOrigins []string
	// RateLimitWindow 与 RateLimitMaxAttempts 控制按客户端来源 IP 的失败登录限流。
	RateLimitWindow      time.Duration
	RateLimitMaxAttempts int
	IsDev                bool
	Now                  func() time.Time
}

// EAdminSession 表示一个活跃的管理员内存会话元数据（不含原始 token）。
type EAdminSession struct {
	Username  string    `json:"username"`
	CreatedAt time.Time `json:"created_at"`
	ExpiresAt time.Time `json:"expires_at"`
}

type adminSessionRecord struct {
	tokenHash [32]byte
	session   EAdminSession
}

type passwordVerifier struct {
	isBcrypt   bool
	bcryptHash string
	pbkdf2Salt []byte
	pbkdf2Key  []byte
}

func newPasswordVerifier(hash, plain string) (*passwordVerifier, error) {
	hash = strings.TrimSpace(hash)
	if hash != "" {
		if !strings.HasPrefix(hash, "$2") {
			return nil, errors.New("admin: password_hash must be a valid bcrypt hash")
		}
		return &passwordVerifier{isBcrypt: true, bcryptHash: hash}, nil
	}
	if plain == "" {
		return nil, nil
	}
	if len(plain) > maxPasswordBytes {
		return nil, errors.New("admin: password exceeds 72 bytes")
	}
	salt := make([]byte, pbkdf2SaltLen)
	if _, err := rand.Read(salt); err != nil {
		return nil, err
	}
	derived := pbkdf2.Key([]byte(plain), salt, pbkdf2Iterations, pbkdf2KeyLen, sha256.New)
	return &passwordVerifier{
		isBcrypt:   false,
		pbkdf2Salt: salt,
		pbkdf2Key:  derived,
	}, nil
}

func (v *passwordVerifier) Verify(candidate string) bool {
	if v == nil || len(candidate) == 0 || len(candidate) > maxPasswordBytes {
		return false
	}
	if v.isBcrypt {
		return security.VerifyPassword(candidate, v.bcryptHash)
	}
	derived := pbkdf2.Key([]byte(candidate), v.pbkdf2Salt, pbkdf2Iterations, pbkdf2KeyLen, sha256.New)
	return subtle.ConstantTimeCompare(derived, v.pbkdf2Key) == 1
}

// EAdminAuth 管理独立于业务用户 JWT 的管理员 Cookie 会话、登录失败限流与同源 CSRF 防护。
// 所有方法均并发安全。
type EAdminAuth struct {
	cfg            EAdminAuthConfig
	username       string
	allowedOrigins map[string]struct{}
	now            func() time.Time

	mu       sync.RWMutex
	verifier *passwordVerifier
	sessions map[[32]byte]adminSessionRecord
	failures map[string][]time.Time
}

// NewAdminAuth 校验配置并创建管理员认证器。
func NewAdminAuth(cfg EAdminAuthConfig) (*EAdminAuth, error) {
	if cfg.CookieName == "" {
		cfg.CookieName = DefaultCookieName
	}
	if !cookieNamePattern.MatchString(cfg.CookieName) {
		return nil, errors.New("admin: invalid cookie name")
	}
	if cfg.CookiePath == "" {
		cfg.CookiePath = "/"
	}
	if cfg.CookieSameSite == 0 {
		cfg.CookieSameSite = http.SameSiteLaxMode
	}
	if cfg.SessionTTL <= 0 {
		cfg.SessionTTL = DefaultSessionTTL
	}
	if cfg.RateLimitWindow <= 0 {
		cfg.RateLimitWindow = DefaultRateLimitWindow
	}
	if cfg.RateLimitMaxAttempts <= 0 {
		cfg.RateLimitMaxAttempts = DefaultRateLimitMaxAttempts
	}
	if cfg.Now == nil {
		cfg.Now = time.Now
	}

	username := strings.TrimSpace(cfg.Username)
	if username == "" {
		username = "admin"
	}

	verifier, err := newPasswordVerifier(cfg.PasswordHash, cfg.Password)
	if err != nil {
		return nil, err
	}

	origins := make(map[string]struct{}, len(cfg.AllowedOrigins))
	for _, raw := range cfg.AllowedOrigins {
		norm := normalizeOrigin(raw)
		if norm == "" {
			return nil, errors.New("admin: invalid allowed origin")
		}
		origins[norm] = struct{}{}
	}

	return &EAdminAuth{
		cfg:            cfg,
		username:       username,
		allowedOrigins: origins,
		now:            cfg.Now,
		verifier:       verifier,
		sessions:       make(map[[32]byte]adminSessionRecord),
		failures:       make(map[string][]time.Time),
	}, nil
}

// Configured 返回管理员密码是否已配置；未配置时始终 fail-closed。
func (a *EAdminAuth) Configured() bool {
	a.mu.RLock()
	defer a.mu.RUnlock()
	return a.verifier != nil
}

// Login 校验管理员凭据并在通过后签发随机高熵会话 token（仅以 SHA-256 摘要保存在内存表中）。
// 校验失败时计入按来源 IP 的滑动窗口限流；密码慢哈希在锁外执行，避免阻塞并发 VerifySession。
func (a *EAdminAuth) Login(username, password, remoteIP string) (string, EAdminSession, error) {
	now := a.now().UTC()
	ipKey := normalizeRemoteKey(remoteIP)

	// 第一段短锁：读取不可变 verifier 引用并检查限流。
	a.mu.Lock()
	verifier := a.verifier
	if verifier == nil {
		a.mu.Unlock()
		return "", EAdminSession{}, eapierrors.New(http.StatusServiceUnavailable, CodeAdminNotConfigured, "管理员认证未配置")
	}
	if a.isRateLimitedLocked(ipKey, now) {
		a.mu.Unlock()
		return "", EAdminSession{}, eapierrors.New(http.StatusTooManyRequests, CodeAdminRateLimited, "登录尝试过于频繁，请稍后再试")
	}
	expectedUsername := a.username
	a.mu.Unlock()

	// 锁外执行常量时间用户名比对与慢哈希校验（bcrypt / PBKDF2）。
	userOK := subtle.ConstantTimeCompare([]byte(strings.TrimSpace(username)), []byte(expectedUsername)) == 1
	passOK := verifier.Verify(password)

	// 第二段短锁：确认 verifier 未在校验期间被替换，再记录失败或写入新会话。
	nowAfter := a.now().UTC()
	a.mu.Lock()
	defer a.mu.Unlock()

	if a.verifier != verifier {
		return "", EAdminSession{}, eapierrors.New(http.StatusUnauthorized, CodeAdminInvalidCredentials, "管理员用户名或密码错误")
	}
	if a.isRateLimitedLocked(ipKey, nowAfter) {
		return "", EAdminSession{}, eapierrors.New(http.StatusTooManyRequests, CodeAdminRateLimited, "登录尝试过于频繁，请稍后再试")
	}
	if !userOK || !passOK {
		a.recordFailureLocked(ipKey, nowAfter)
		return "", EAdminSession{}, eapierrors.New(http.StatusUnauthorized, CodeAdminInvalidCredentials, "管理员用户名或密码错误")
	}

	delete(a.failures, ipKey)
	a.pruneExpiredSessionsLocked(nowAfter)

	// 超出最大并发会话数时淘汰最早过期的会话，防止内存无界增长。
	if len(a.sessions) >= maxAdminSessions {
		var oldestKey [32]byte
		var oldestExp time.Time
		first := true
		for k, rec := range a.sessions {
			if first || rec.session.ExpiresAt.Before(oldestExp) {
				oldestKey = k
				oldestExp = rec.session.ExpiresAt
				first = false
			}
		}
		delete(a.sessions, oldestKey)
	}

	raw := make([]byte, 32)
	if _, err := rand.Read(raw); err != nil {
		return "", EAdminSession{}, eapierrors.Internal(err)
	}
	token := base64.RawURLEncoding.EncodeToString(raw)
	hash := sha256.Sum256([]byte(token))

	sess := EAdminSession{
		Username:  a.username,
		CreatedAt: nowAfter,
		ExpiresAt: nowAfter.Add(a.cfg.SessionTTL),
	}
	a.sessions[hash] = adminSessionRecord{
		tokenHash: hash,
		session:   sess,
	}
	return token, sess, nil
}

// VerifySession 校验会话 token 是否存在且未过期。
func (a *EAdminAuth) VerifySession(token string) (*EAdminSession, error) {
	if token == "" || len(token) > 256 {
		return nil, eapierrors.New(http.StatusUnauthorized, CodeAdminUnauthorized, "管理员未登录或会话已失效")
	}
	hash := sha256.Sum256([]byte(token))
	now := a.now().UTC()

	a.mu.RLock()
	rec, ok := a.sessions[hash]
	a.mu.RUnlock()

	if !ok || !rec.session.ExpiresAt.After(now) {
		if ok {
			a.mu.Lock()
			delete(a.sessions, hash)
			a.mu.Unlock()
		}
		return nil, eapierrors.New(http.StatusUnauthorized, CodeAdminUnauthorized, "管理员未登录或会话已失效")
	}
	cp := rec.session
	return &cp, nil
}

// Logout 撤销指定会话 token。
func (a *EAdminAuth) Logout(token string) {
	if token == "" {
		return
	}
	hash := sha256.Sum256([]byte(token))
	a.mu.Lock()
	delete(a.sessions, hash)
	a.mu.Unlock()
}

// RevokeAll 撤销全部活跃管理员会话。
func (a *EAdminAuth) RevokeAll() {
	a.mu.Lock()
	clear(a.sessions)
	a.mu.Unlock()
}

// UpdatePassword 替换管理员密码（bcrypt 哈希或明文）并立即撤销全部既有会话。
func (a *EAdminAuth) UpdatePassword(newHash, newPlain string) error {
	v, err := newPasswordVerifier(newHash, newPlain)
	if err != nil {
		return err
	}
	if v == nil {
		return errors.New("admin: new password or hash is required")
	}
	a.mu.Lock()
	a.verifier = v
	clear(a.sessions)
	a.mu.Unlock()
	return nil
}

// VerifySameOrigin 校验状态变更请求的 Origin / Referer 是否满足同源或 AllowedOrigins 白名单。
func (a *EAdminAuth) VerifySameOrigin(r *http.Request) error {
	rawOrigin := strings.TrimSpace(r.Header.Get("Origin"))
	rawReferer := strings.TrimSpace(r.Header.Get("Referer"))

	var origin string
	if rawOrigin != "" {
		origin = normalizeOrigin(rawOrigin)
		if origin == "" {
			return eapierrors.New(http.StatusForbidden, CodeAdminCSRFRejected, "跨站请求被拒绝")
		}
	} else if rawReferer != "" {
		origin = normalizeOrigin(rawReferer)
		if origin == "" {
			return eapierrors.New(http.StatusForbidden, CodeAdminCSRFRejected, "跨站请求被拒绝")
		}
	}

	// 无论是否配置白名单，状态变更请求均必须携带合法的 Origin 或 Referer。
	if origin == "" {
		return eapierrors.New(http.StatusForbidden, CodeAdminCSRFRejected, "跨站请求被拒绝")
	}

	// 若明确配置了 AllowedOrigins，严格匹配白名单。
	if len(a.allowedOrigins) > 0 {
		if _, ok := a.allowedOrigins[origin]; !ok {
			return eapierrors.New(http.StatusForbidden, CodeAdminCSRFRejected, "跨站请求被拒绝")
		}
		return nil
	}

	expectedHost := strings.ToLower(strings.TrimSpace(r.Host))
	u, err := url.Parse(origin)
	if err != nil || expectedHost == "" || strings.ToLower(u.Host) != expectedHost {
		return eapierrors.New(http.StatusForbidden, CodeAdminCSRFRejected, "跨站请求被拒绝")
	}
	if (a.cfg.CookieSecure || r.TLS != nil) && u.Scheme != "https" {
		return eapierrors.New(http.StatusForbidden, CodeAdminCSRFRejected, "跨站请求被拒绝")
	}
	return nil
}

// RequireAdmin 返回保护管理端路由的 Gin 中间件。
// 对非安全 HTTP 方法（非 GET/HEAD/OPTIONS）自动强制执行同源 CSRF 校验。
func (a *EAdminAuth) RequireAdmin() gin.HandlerFunc {
	return func(c *gin.Context) {
		c.Header("Cache-Control", "no-store")
		switch c.Request.Method {
		case http.MethodGet, http.MethodHead, http.MethodOptions:
		default:
			if err := a.VerifySameOrigin(c.Request); err != nil {
				server.WriteError(c, err, a.cfg.IsDev)
				c.Abort()
				return
			}
		}

		token, err := c.Cookie(a.cfg.CookieName)
		if err != nil || token == "" {
			server.WriteError(c, eapierrors.New(http.StatusUnauthorized, CodeAdminUnauthorized, "管理员未登录或会话已失效"), a.cfg.IsDev)
			c.Abort()
			return
		}
		sess, err := a.VerifySession(token)
		if err != nil {
			a.clearCookie(c)
			server.WriteError(c, err, a.cfg.IsDev)
			c.Abort()
			return
		}
		c.Set(adminContextKey, sess)
		c.Next()
	}
}

// SessionFromContext 从 Gin 上下文读取 RequireAdmin 注入的管理员会话信息。
func SessionFromContext(c *gin.Context) (*EAdminSession, bool) {
	v, ok := c.Get(adminContextKey)
	if !ok {
		return nil, false
	}
	s, ok := v.(*EAdminSession)
	return s, ok && s != nil
}

type adminLoginReq struct {
	Username string `json:"username" binding:"max=128"`
	Password string `json:"password" binding:"required,min=1,max=72"`
}

// InstallRoutes 在指定 Gin 路由组安装管理员登录、登出与当前会话查询端点：
//   - POST /login  校验凭据并下发 HttpOnly Cookie
//   - POST /logout 撤销当前会话并清除 Cookie
//   - GET  /me     校验并返回当前管理员会话元数据
func (a *EAdminAuth) InstallRoutes(rg *gin.RouterGroup) {
	rg.Use(func(c *gin.Context) {
		c.Header("Cache-Control", "no-store")
		if c.Request.Body != nil {
			c.Request.Body = http.MaxBytesReader(c.Writer, c.Request.Body, maxBodyBytes)
		}
		c.Next()
	})

	rg.POST("/login", func(c *gin.Context) {
		if err := a.VerifySameOrigin(c.Request); err != nil {
			server.WriteError(c, err, a.cfg.IsDev)
			return
		}
		req, err := server.BindJSON[adminLoginReq](c)
		if err != nil {
			server.WriteError(c, err, a.cfg.IsDev)
			return
		}
		username := req.Username
		if strings.TrimSpace(username) == "" {
			username = a.username
		}
		token, sess, err := a.Login(username, req.Password, c.ClientIP())
		if err != nil {
			server.WriteError(c, err, a.cfg.IsDev)
			return
		}
		a.setCookie(c, token)
		server.WriteOK(c, sess)
	})

	rg.POST("/logout", func(c *gin.Context) {
		if err := a.VerifySameOrigin(c.Request); err != nil {
			server.WriteError(c, err, a.cfg.IsDev)
			return
		}
		if token, err := c.Cookie(a.cfg.CookieName); err == nil && token != "" {
			a.Logout(token)
		}
		a.clearCookie(c)
		server.WriteOK[any](c, nil)
	})

	rg.GET("/me", a.RequireAdmin(), func(c *gin.Context) {
		sess, _ := SessionFromContext(c)
		server.WriteOK(c, sess)
	})
}

func (a *EAdminAuth) setCookie(c *gin.Context, token string) {
	c.SetSameSite(a.cfg.CookieSameSite)
	c.SetCookie(
		a.cfg.CookieName,
		token,
		int(a.cfg.SessionTTL.Seconds()),
		a.cfg.CookiePath,
		a.cfg.CookieDomain,
		a.cfg.CookieSecure,
		true,
	)
}

func (a *EAdminAuth) clearCookie(c *gin.Context) {
	c.SetSameSite(a.cfg.CookieSameSite)
	c.SetCookie(
		a.cfg.CookieName,
		"",
		-1,
		a.cfg.CookiePath,
		a.cfg.CookieDomain,
		a.cfg.CookieSecure,
		true,
	)
}

func (a *EAdminAuth) isRateLimitedLocked(ipKey string, now time.Time) bool {
	cutoff := now.Add(-a.cfg.RateLimitWindow)
	stamps := a.failures[ipKey]
	kept := stamps[:0]
	for _, ts := range stamps {
		if ts.After(cutoff) {
			kept = append(kept, ts)
		}
	}
	if len(kept) == 0 {
		delete(a.failures, ipKey)
		return false
	}
	a.failures[ipKey] = kept
	return len(kept) >= a.cfg.RateLimitMaxAttempts
}

func (a *EAdminAuth) recordFailureLocked(ipKey string, now time.Time) {
	if _, exists := a.failures[ipKey]; !exists && len(a.failures) >= maxRateLimitBuckets {
		cutoff := now.Add(-a.cfg.RateLimitWindow)
		for k, list := range a.failures {
			if len(list) == 0 || !list[len(list)-1].After(cutoff) {
				delete(a.failures, k)
			}
		}
		// 清理过期桶后仍满时淘汰最近一次失败时间最早的桶，确保内存严格有界。
		if len(a.failures) >= maxRateLimitBuckets {
			var oldestKey string
			var oldestTime time.Time
			first := true
			for k, list := range a.failures {
				var ts time.Time
				if len(list) > 0 {
					ts = list[len(list)-1]
				}
				if first || ts.Before(oldestTime) {
					oldestKey = k
					oldestTime = ts
					first = false
				}
			}
			delete(a.failures, oldestKey)
		}
	}
	a.failures[ipKey] = append(a.failures[ipKey], now)
}

func (a *EAdminAuth) pruneExpiredSessionsLocked(now time.Time) {
	for k, rec := range a.sessions {
		if !rec.session.ExpiresAt.After(now) {
			delete(a.sessions, k)
		}
	}
}

func normalizeOrigin(raw string) string {
	u, err := url.Parse(strings.TrimSpace(raw))
	if err != nil || (u.Scheme != "http" && u.Scheme != "https") || u.Host == "" {
		return ""
	}
	return strings.ToLower(u.Scheme) + "://" + strings.ToLower(u.Host)
}

func normalizeRemoteKey(remoteIP string) string {
	trimmed := strings.TrimSpace(remoteIP)
	if trimmed == "" {
		return "unknown"
	}
	if host, _, err := net.SplitHostPort(trimmed); err == nil {
		trimmed = host
	}
	if ip := net.ParseIP(trimmed); ip != nil {
		return ip.String()
	}
	if len(trimmed) > 64 {
		return trimmed[:64]
	}
	return trimmed
}
