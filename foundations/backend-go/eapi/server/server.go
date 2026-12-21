package server

import (
	"context"
	"errors"
	"fmt"
	"log/slog"
	"net"
	"net/http"
	"os/signal"
	"strings"
	"sync"
	"syscall"
	"time"

	"github.com/gin-contrib/cors"
	"github.com/gin-gonic/gin"

	"github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/config"
	eapierrors "github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/errors"
	"github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/response"
)

const (
	// HeaderRequestID 定义透传和响应链路追踪 ID 的 HTTP 请求头名称。
	HeaderRequestID = "X-Request-ID"

	defaultAddr              = "0.0.0.0:8080"
	defaultHealthPath        = "/healthz"
	defaultReadTimeout       = 15 * time.Second
	defaultWriteTimeout      = 30 * time.Second
	defaultIdleTimeout       = 60 * time.Second
	defaultShutdownTimeout   = 10 * time.Second
	defaultReadHeaderTimeout = 5 * time.Second
	defaultCORSMaxAge        = 12 * time.Hour

	codeMethodNotAllowed = "HTTP_405"
)

// ECORSOptions 定义跨域访问控制中间件的可配置项。
// AllowOrigins 需显式指定带协议的完整来源（如 "https://app.example.com"）；
// 留空时默认不放行任何跨域来源，禁止与 AllowCredentials=true 同时使用通配符 "*"。
type ECORSOptions struct {
	AllowOrigins     []string
	AllowMethods     []string
	AllowHeaders     []string
	ExposeHeaders    []string
	AllowCredentials bool
	MaxAge           time.Duration
}

// EServerOptions 定义 EServer 的运行环境、监听地址、超时、CORS 与健康检查选项。
type EServerOptions struct {
	Environment     string        // "dev" 保留 gin.DebugMode，其余设置 gin.ReleaseMode
	Addr            string        // 默认 "0.0.0.0:8080"
	Logger          *slog.Logger  // 为空则使用 slog.Default()
	ReadTimeout     time.Duration // <=0 默认 15s
	WriteTimeout    time.Duration // <=0 默认 30s
	IdleTimeout     time.Duration // <=0 默认 60s
	ShutdownTimeout time.Duration // <=0 默认 10s
	CORS            *ECORSOptions // 非 nil 时挂载 github.com/gin-contrib/cors
	HealthPath      string        // 为空默认 "/healthz"；传 "-" 禁用默认健康检查路由
}

// EHandlerFunc 是返回错误的业务处理函数签名，配合 EServer.Handle 自动完成统一错误映射。
type EHandlerFunc func(c *gin.Context) error

// EServer 封装 Gin 引擎、标准中间件链、统一错误信封与 HTTP 生命周期管理。
type EServer struct {
	engine          *gin.Engine
	logger          *slog.Logger
	isDev           bool
	addr            string
	readTimeout     time.Duration
	writeTimeout    time.Duration
	idleTimeout     time.Duration
	shutdownTimeout time.Duration

	mu        sync.RWMutex
	boundAddr string
}

// New 根据选项初始化 EServer，配置运行模式、默认中间件链、统一 404/405 信封与存活探针路由。
// 注意：会根据 Environment 调用进程全局的 gin.SetMode（非 dev 固定为 ReleaseMode）。
func New(opts EServerOptions) *EServer {
	isDev := (config.EBaseConfig{Environment: opts.Environment}).IsDev()
	if isDev {
		gin.SetMode(gin.DebugMode)
	} else {
		gin.SetMode(gin.ReleaseMode)
	}

	log := opts.Logger
	if log == nil {
		log = slog.Default()
	}

	addr := strings.TrimSpace(opts.Addr)
	if addr == "" {
		addr = defaultAddr
	}
	readTimeout := opts.ReadTimeout
	if readTimeout <= 0 {
		readTimeout = defaultReadTimeout
	}
	writeTimeout := opts.WriteTimeout
	if writeTimeout <= 0 {
		writeTimeout = defaultWriteTimeout
	}
	idleTimeout := opts.IdleTimeout
	if idleTimeout <= 0 {
		idleTimeout = defaultIdleTimeout
	}
	shutdownTimeout := opts.ShutdownTimeout
	if shutdownTimeout <= 0 {
		shutdownTimeout = defaultShutdownTimeout
	}

	engine := gin.New()
	engine.HandleMethodNotAllowed = true

	engine.Use(
		RequestIDMiddleware(),
		RequestLoggerMiddleware(log),
		RecoveryMiddleware(log, isDev),
	)
	if opts.CORS != nil {
		engine.Use(buildCORSMiddleware(opts.CORS))
	}

	engine.NoRoute(func(c *gin.Context) {
		c.JSON(http.StatusNotFound, response.Error(eapierrors.CodeNotFound, "接口不存在", nil))
	})
	engine.NoMethod(func(c *gin.Context) {
		c.JSON(http.StatusMethodNotAllowed, response.Error(codeMethodNotAllowed, "请求方法不支持", nil))
	})

	healthPath := strings.TrimSpace(opts.HealthPath)
	if healthPath == "" {
		healthPath = defaultHealthPath
	}
	if healthPath != "-" {
		engine.GET(healthPath, func(c *gin.Context) {
			WriteOK(c, map[string]string{"status": "ok"})
		})
	}

	return &EServer{
		engine:          engine,
		logger:          log,
		isDev:           isDev,
		addr:            addr,
		readTimeout:     readTimeout,
		writeTimeout:    writeTimeout,
		idleTimeout:     idleTimeout,
		shutdownTimeout: shutdownTimeout,
		boundAddr:       addr,
	}
}

// Engine 返回底层 *gin.Engine，供业务注册路由与分组。
func (s *EServer) Engine() *gin.Engine {
	return s.engine
}

// Addr 返回当前服务监听地址；Run 或 Serve 绑定随机端口后返回实际监听的 host:port。
func (s *EServer) Addr() string {
	s.mu.RLock()
	defer s.mu.RUnlock()
	return s.boundAddr
}

// Handle 将返回错误的 EHandlerFunc 包装为 gin.HandlerFunc。
// 当 fn 返回非 nil 错误且响应尚未写入时，统一交由 WriteError 输出标准错误信封；
// 若响应已写入后再返回错误，则记录错误日志而不覆盖已发出的响应。
func (s *EServer) Handle(fn EHandlerFunc) gin.HandlerFunc {
	return func(c *gin.Context) {
		err := fn(c)
		if err == nil {
			return
		}
		if !c.Writer.Written() {
			WriteError(c, err, s.isDev)
			return
		}
		s.logger.Error("handler returned error after response written",
			"error", err.Error(),
			"request_id", RequestID(c),
			"method", c.Request.Method,
			"path", c.Request.URL.Path,
		)
	}
}

// Run 监听配置地址并启动 HTTP 服务，在 ctx 取消时执行带超时的优雅停机。
func (s *EServer) Run(ctx context.Context) error {
	ln, err := net.Listen("tcp", s.addr)
	if err != nil {
		return fmt.Errorf("listen %s: %w", s.addr, err)
	}
	return s.Serve(ctx, ln)
}

// Serve 在给定 net.Listener 上启动 HTTP 服务并在 ctx 取消时优雅停机，便于随机端口测试。
func (s *EServer) Serve(ctx context.Context, ln net.Listener) error {
	s.mu.Lock()
	s.boundAddr = ln.Addr().String()
	s.mu.Unlock()

	srv := &http.Server{
		Handler:           s.engine,
		ReadTimeout:       s.readTimeout,
		WriteTimeout:      s.writeTimeout,
		IdleTimeout:       s.idleTimeout,
		ReadHeaderTimeout: defaultReadHeaderTimeout,
	}

	serveErr := make(chan error, 1)
	go func() {
		err := srv.Serve(ln)
		if err != nil && !errors.Is(err, http.ErrServerClosed) {
			serveErr <- err
			return
		}
		serveErr <- nil
	}()

	s.logger.Info("http server started", "addr", ln.Addr().String())

	select {
	case err := <-serveErr:
		return err
	case <-ctx.Done():
		s.logger.Info("http server shutting down", "addr", ln.Addr().String())
		shutdownCtx, cancel := context.WithTimeout(context.Background(), s.shutdownTimeout)
		defer cancel()
		if err := srv.Shutdown(shutdownCtx); err != nil {
			_ = srv.Close()
			return fmt.Errorf("http server shutdown: %w", err)
		}
		return <-serveErr
	}
}

// RunWithSignals 启动服务并监听 SIGINT 与 SIGTERM 信号，收到信号后优雅停机。
func (s *EServer) RunWithSignals() error {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	return s.Run(ctx)
}

func buildCORSMiddleware(opts *ECORSOptions) gin.HandlerFunc {
	cfg := cors.DefaultConfig()
	origins := make([]string, 0, len(opts.AllowOrigins))
	hasWildcard := false
	for _, raw := range opts.AllowOrigins {
		origin := strings.TrimSpace(raw)
		if origin == "" {
			continue
		}
		if origin == "*" {
			hasWildcard = true
		}
		origins = append(origins, origin)
	}
	switch {
	case len(origins) == 0:
		// 安全默认：未声明允许来源时不静默放行全部跨域请求。
		cfg.AllowOriginFunc = func(string) bool { return false }
	case hasWildcard:
		if opts.AllowCredentials {
			// 规范禁止 *（含与其他来源混配）与 AllowCredentials 同时启用，拒绝放行以避免 cors.New panic 或越权。
			cfg.AllowOriginFunc = func(string) bool { return false }
		} else {
			cfg.AllowAllOrigins = true
		}
	default:
		cfg.AllowOrigins = origins
	}
	if len(opts.AllowMethods) > 0 {
		cfg.AllowMethods = opts.AllowMethods
	}
	if len(opts.AllowHeaders) > 0 {
		cfg.AllowHeaders = opts.AllowHeaders
	} else {
		cfg.AllowHeaders = []string{"Origin", "Content-Length", "Content-Type", "Authorization", HeaderRequestID}
	}
	if len(opts.ExposeHeaders) > 0 {
		cfg.ExposeHeaders = opts.ExposeHeaders
	} else {
		cfg.ExposeHeaders = []string{HeaderRequestID}
	}
	cfg.AllowCredentials = opts.AllowCredentials
	if opts.MaxAge > 0 {
		cfg.MaxAge = opts.MaxAge
	} else {
		cfg.MaxAge = defaultCORSMaxAge
	}
	return cors.New(cfg)
}
