# Go EAPI 核心（foundations/backend-go）

先按[版本与源码定位](../version-resolution.md)核实项目 Go 工具链与实际模块版本。宿主显式装配配置、日志、数据库、缓存、JWT 管理器、路由与优雅停机，并按初始化逆序释放资源。

## 模块与子包边界

Module 路径：`github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go`

| 子包 | 核心导出 | 关键约束与默认行为 |
| --- | --- | --- |
| `eapi/config` | `EnvDev` / `EnvTest` / `EnvProd`、`EBaseConfig`、`EValidator`、`Load[T]`、`WithEnvFile`、`WithEnvMap` | `ENVIRONMENT` 默认 `"prod"`（安全默认）；加载优先级 `WithEnvMap > os.Environ() > .env`；`.env` 不覆盖进程环境变量，且报错不输出密文原文；支持内嵌 `EBaseConfig` 并实现 `Validate() error` |
| `eapi/logger` | `ELogOptions`、`ELogger`（`Slog()` / `Close()`）、`New`、`ParseLevel` | 基于 `log/slog`；`dev` 输出文本，`test`/`prod` 输出 JSON；配置 `FilePath` 后启用 `lumberjack` 轮转双写；退出前必须 `defer log.Close()` |
| `eapi/errors` | `EError`、`EFieldError`、标准错误码常量、`New`、`NotFound`、`Business`、`Validation`、`Unauthorized`、`Forbidden`、`Internal`、`As` | 不可变构造（`WithCause` / `WithDetails` 返回副本）；与 HTTP 框架解耦，可在 Service 层直接返回 |
| `eapi/response` | `CodeSuccess`、`EResponse[T]`、`EPageData[T]`、`EPagination`、`OK`、`Page`、`Error`、`NewPagination` | `EPageData.Items` 为 `nil` 时规范化为空数组 `[]`；`EPagination.Offset()` 内置溢出钳位 |
| `eapi/database` | `DriverPostgres` / `DriverSQLite`、`EDBConfig`、`ETimestamps`、`EDatabase`（`DB()` / `Ping` / `Close`）、`Open` | 支持 PostgreSQL 与纯 Go SQLite（零 CGO）；按 DSN 自动识别驱动；SQLite `:memory:` 自动强制单连接且关闭默认连接回收防止丢库；启动自动 `Ping`；报错自动剥离 `*url.Error` 中的 DSN 凭据；GORM 日志桥接 `slog` 并过滤绑定参数 |
| `eapi/cache` | `ECacheConfig`、`ECache`（`Client()` / `Ping` / `Close`）、`Open` | 基于 `go-redis/v9`；支持 `URL` 或 `Addr`；启动自动 `Ping` 探活，失败立即关闭连接并剥离 URL 凭据 |
| `eapi/security` | `EJWTConfig`、`EJWTManager`（`SignAccess` / `SignRefresh` / `Verify`）、`EClaims`、`HashPassword`、`VerifyPassword`、`ErrInvalidToken` / `ErrExpiredToken` / `ErrTokenTypeMismatch` | JWT 严格限定 HS256、`Secret >= 32` 字节、区分 `access`/`refresh`、`Verify` 强制校验 `exp`/`iss`/类型且 issuer 错误优先返回 `ErrInvalidToken`；bcrypt 哈希与校验双端均强制 `<= 72` 字节防静默截断 |
| `eapi/server` | `EServerOptions`、`ECORSOptions`、`EServer`（`Engine()` / `Handle` / `Run` / `Serve` / `RunWithSignals`）、`WriteOK` / `WriteCreated` / `WritePage` / `WriteError`、`BindJSON` / `BindQuery`、`AuthMiddleware`、`ClaimsFromContext`、`RequestID` | 中间件固定顺序 `RequestID -> RequestLogger -> Recovery -> CORS`；`Recovery` 放行 `http.ErrAbortHandler` 且生产隐藏 panic 明细；`CORS` 空 `AllowOrigins` 或包含 `*` 且 `AllowCredentials: true` 时一律拒绝放行；内置 `GET /healthz`（仅探活，不探外部依赖）、统一 404/405 信封与 `SIGINT`/`SIGTERM` 优雅停机 |

## 标准装配骨架

业务项目入口应拆出 `run() error` 函数，避免在 `main()` 中调用 `os.Exit` 跳过 `defer Close()`：

```go
package main

import (
	"fmt"
	"os"

	"github.com/gin-gonic/gin"

	"github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/cache"
	"github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/config"
	"github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/database"
	"github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/logger"
	"github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/security"
	"github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/server"
)

type AppConfig struct {
	config.EBaseConfig
	JWTSecret string `env:"JWT_SECRET"`
}

func (c AppConfig) Validate() error {
	if err := c.EBaseConfig.Validate(); err != nil {
		return err
	}
	if len(c.JWTSecret) < security.MinJWTSecretLen {
		return fmt.Errorf("JWT_SECRET 长度不能少于 %d 字节", security.MinJWTSecretLen)
	}
	return nil
}

func main() {
	if err := run(); err != nil {
		fmt.Fprintf(os.Stderr, "service failed: %v\n", err)
		os.Exit(1)
	}
}

func run() error {
	cfg, err := config.Load[AppConfig](config.WithEnvFile(".env"))
	if err != nil {
		return err
	}

	appLog, err := logger.New(logger.ELogOptions{
		Environment: cfg.Environment,
		Level:       cfg.LogLevel,
		FilePath:    cfg.LogFile,
	})
	if err != nil {
		return err
	}
	defer appLog.Close()

	db, err := database.Open(database.EDBConfig{
		DSN:    cfg.DatabaseURL, // 来自环境变量 DATABASE_URL
		Logger: appLog.Slog(),
	})
	if err != nil {
		return err
	}
	defer db.Close()

	var rdb *cache.ECache
	if cfg.RedisURL != "" {
		rdb, err = cache.Open(cache.ECacheConfig{URL: cfg.RedisURL}) // 来自环境变量 REDIS_URL
		if err != nil {
			return err
		}
		defer rdb.Close()
	}

	jwtMgr, err := security.NewJWTManager(security.EJWTConfig{
		Secret: cfg.JWTSecret,
		Issuer: cfg.AppName,
	})
	if err != nil {
		return err
	}

	srv := server.New(server.EServerOptions{
		Addr:        cfg.Addr(),
		Environment: cfg.Environment,
		Logger:      appLog.Slog(),
	})

	api := srv.Engine().Group("/api/v1")
	protected := api.Group("", server.AuthMiddleware(jwtMgr))
	protected.GET("/me", srv.Handle(func(c *gin.Context) error {
		claims, ok := server.ClaimsFromContext(c)
		if !ok {
			return nil
		}
		server.WriteOK(c, gin.H{"user_id": claims.Subject})
		return nil
	}))

	return srv.RunWithSignals()
}
```

## 常用接入约定

- **配置来源**：连接串一律走环境变量（`DATABASE_URL`、`REDIS_URL`）或 `.env` 文件，禁止硬编码。示例配置仅使用占位符（如 `postgres://USER:PASSWORD@localhost:5432/DBNAME?sslmode=disable`）。
- **底层访问**：复杂 SQL、事务和模型迁移直接通过 `db.DB().WithContext(ctx)` 操作 GORM；Redis 高级命令通过 `rdb.Client()` 操作 `go-redis/v9`；路由分组通过 `srv.Engine()` 挂载。
- **扩展阅读**：
  - [响应信封](shared/response-envelope.md) — HTTP 响应、分页、校验错误与状态码映射。
  - [防腐层](shared/anticorruption.md) — 已接入基础库时的禁止模式与替换入口。
  - 可运行完整示例参考模块仓库内 `foundations/backend-go/cmd/example/main.go`。
