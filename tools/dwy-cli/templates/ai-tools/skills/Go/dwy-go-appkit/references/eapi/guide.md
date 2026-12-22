# Go EAPI 核心与模块总览（foundations/backend-go）

先按[版本与源码定位](../version-resolution.md)核实项目 Go 工具链与实际模块版本。宿主显式装配配置、日志、数据库、缓存、鉴权与路由，并按初始化逆序释放资源。

## 模块与子包边界

Module 路径：`github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go`

### 核心基础设施（v0.1.0+）

| 子包 | 核心导出 | 关键约束与默认行为 |
| --- | --- | --- |
| `eapi/config` | `EnvDev` / `EnvTest` / `EnvProd`、`EBaseConfig`、`EValidator`、`Load[T]`、`WithEnvFile`、`WithEnvMap` | `ENVIRONMENT` 默认 `"prod"`；加载优先级 `WithEnvMap > os.Environ() > .env`；报错不输出密文原文；支持内嵌 `EBaseConfig` 并实现 `Validate() error` |
| `eapi/logger` | `ELogOptions`、`ELogger`（`Slog()` / `Close()`）、`New`、`ParseLevel` | 基于 `log/slog`；`dev` 文本、其余 JSON；配置 `FilePath` 启用 `lumberjack` 轮转双写；退出前必须 `defer log.Close()` |
| `eapi/errors` | `EError`、`EFieldError`、标准错误码常量、`New`、`NotFound`、`Business`、`Validation`、`Unauthorized`、`Forbidden`、`Internal`、`As` | 不可变构造（`WithCause` / `WithDetails` 返回副本）；与 HTTP 框架解耦 |
| `eapi/response` | `CodeSuccess`、`EResponse[T]`、`EPageData[T]`、`EPagination`、`OK`、`Page`、`Error`、`NewPagination` | `EPageData.Items` 为 `nil` 时规范化为 `[]`；`EPagination.Offset()` 内置溢出钳位 |
| `eapi/database` | `DriverPostgres` / `DriverSQLite`、`EDBConfig`、`ETimestamps`、`EDatabase`（`DB()` / `Ping` / `Close`）、`Open` | 支持 PostgreSQL 与纯 Go SQLite；SQLite `:memory:` 自动单连接防丢库；启动自动 `Ping`；报错脱敏 DSN 凭据；GORM 日志桥接 `slog` 并过滤参数 |
| `eapi/cache` | `ECacheConfig`、`ECache`（`Client()` / `Ping` / `Close`）、`Open` | 基于 `go-redis/v9`；支持 `URL` 或 `Addr`；启动自动 `Ping` 探活，失败立即关闭并剥离 URL 凭据 |
| `eapi/security` | `EJWTConfig`、`EJWTManager`（`SignAccess` / `SignRefresh` / `SignWithClaims` / `Verify` / `VerifyRaw`）、`EECJWTConfig`、`EECJWTManager`、`ParseECPrivateKeyPEM` / `ParseECPublicKeyPEM`、`HashPassword`、`VerifyPassword` | HS256（`Secret >= 32` 字节，支持可选 `Audience`/`KeyID`）与 ES256 P-256（多公钥 `kid` 轮换）均严格锁定算法防混淆；bcrypt 双端强制 `<= 72` 字节 |
| `eapi/server` | `EServerOptions`、`ECORSOptions`、`EServer`、`WriteOK` / `WriteCreated` / `WritePage` / `WriteError`、`BindJSON` / `BindQuery`、`AuthMiddleware`、`ClaimsFromContext`、`RequestID` | 固定中间件顺序 `RequestID -> RequestLogger -> Recovery -> CORS`；`BindJSON` 命中 `*http.MaxBytesError` 返回 `413 REQUEST_TOO_LARGE`；内置 `GET /healthz` 与优雅停机 |

### 扩展基础设施、工具与共享业务模块（后续未发版迭代，接入前核对实际模块版本）

| 子包 | 核心导出 | 关键约束与默认行为 |
| --- | --- | --- |
| `eapi/dt` | `ShanghaiTZ`、`UTC`、`Now`、`NowStr`、`Today`、`TodayStr`、`Timestamp`、`After`、`Before`、`UTCNow` | 内嵌 `time/tzdata`，不依赖容器 tzdata 包 |
| `eapi/periodic` | `ErrInvalidInterval`、`EPeriodicOptions`、`Run` | 固定延迟串行执行；`Interval <= 0` 立即报错且不调回调 |
| `eapi/email` | `CodeEmailDomainNotAllowed`、`EDomainPolicy`、`DefaultDomainPolicy`、`Canonicalize`、`IsFoldedAlias`、`IsCommonDomain`、`RequireCommonDomain` | 33 常见个人邮箱精确匹配 + 可选 `.edu`/`.edu.cn`；Gmail/Googlemail 折叠；拒绝空本地部分与多 `@`；422 不回显输入 |
| `eapi/masking` | `MaskPhone`、`MaskEmail`、`MaskIDCard`、`MaskBankCard`、`MaskName`、`MaskAddress`、`MaskIP`、`MaskLicensePlate`、`MaskText` | 按 UTF-8 码点切片，与 `dwyeapi.masking` 规则一致 |
| `eapi/identity` | `EPrincipal`、`IdentityVerifier`、`EDenyIdentityVerifier`、`NewMiddleware`、`FromContext` | 默认 fail-closed；统一输出 401 `EResponse` 信封 |
| `eapi/device` | `EDeviceInfo`、`EDeviceOptions`、`Collect`、`NormalizeMachineID`、`DeriveFingerprint` | macOS/Linux/Windows 原生采集与 HMAC-SHA256 派生（与 `dwyeapi.device` 一致） |
| `eapi/migrations` | `EMigrator`、`EMigrationStatus`、`WithTableName`、`New`、`NewFromDatabase` | 基于 `goose/v3` `Provider`；支持独立版本表与 `postgres`/`sqlite` 方言 |
| `eapi/storage` | `ES3Config`、`ES3Storage`、`EObjectInfo`、`ESignedLink`、`EStorageError`、`ErrAccessDenied`、`ErrObjectNotFound` | 基于 AWS SDK v2 S3；原子落盘下载；SigV4 带 `qid` 预签名与 `String()` 脱敏；区分 `NoSuchBucket` 与 `ErrObjectNotFound` |
| `eapi/downloads` | `EDownloadConfig`、`EGORMDownloadRepository`、`EDownloadManager`、`AutoMigrate` | 配额同事务冻结、`(bucket, request_id)` 幂等回执对账、宽限期结算/释放、迟到流量追扣 |
| `eapi/tasks` | `ETask`、`ETaskRegistry`、`ETaskContext`、`ETaskService`、`EAsynqEnqueuer`、`ETaskWorker`、`RegisterRoutes` | 基于 `asynq` + GORM + Redis；`ExecuteTask` 原子抢占 + 取消前置检查 + 原子日志追加；`RecoverPending` 重置 `running` 仅限单 Worker 重启恢复 |
| `eapi/emailprovider` | `EEmailSettings`、`EResendConfig`、`EEmailProviderBase`、`EResendEmailProvider`、`RegisterProvider`、`NewEmailProvider` | Resend v4 + Redis 原子 `WATCH/MULTI` 核销；仅支持单节点或哨兵 Redis（不支持 Cluster 跨槽）；`BrandURL` 仅放行 `http`/`https` |
| `eapi/notify` | `ENotifier`、`ENotificationRelay`、`EGORMDeliveryQueue`、`RegisterResendWebhookRoutes`、`RegisterWechatPayWebhookRoutes`、`RegisterAppleASCWebhookRoutes`、`RegisterAppleV2WebhookRoutes` | 禁 3xx 重定向；GORM 租约投递防错群指纹；Resend Svix、微信 V3、Apple ASC 及 Apple V2（`ES256` + `x5c` 双官方 OID）验签 |
| `eapi/apikey` | `EAPIKeyConfig`、`EAPIKeyService`、`RegisterKeyRoutes`、`NewSDKAuthMiddleware`、`SignRequest`、`IPInWhitelist` | 先验 Key/吊销/白名单（支持 IPv4-mapped IPv6 `.Unmap()`）/时间窗再限长读体（413）；宿主必须配置 `engine.SetTrustedProxies` |
| `eapi/announcements` | `EAnnouncementConfig`、`EAnnouncementService`、`RegisterPublicRoutes`、`RegisterAdminRoutes` | 统一归一化到 `dt.ShanghaiTZ`；`[published_at, expired_at)` 窗口与自定义级别排序；分页复用防溢出 `response.NewPagination` |
| `eapi/systemconfig` | `ESystemConfigConfig`、`EConfigCache`、`ESystemConfigService`、`RegisterAdminRoutes` | 行级/整组事务原子 PATCH、组锁有序写穿、`ValueTypeFloat` 缓存类型保真与 Lua CAS 损坏缓存自愈 |
| `eapi/auth` | `EAuthRuntime`、`EJWTSessionBackend`、`EGoogleOIDCVerifier`、`EAppleOIDCVerifier`、`EAppleAuthService`、`AutoMigrate`、`Migrate`、`InstallRuntimeRoutes` | 13 张表 + `goose_db_version_auth`；Refresh CAS 轮换与重放全族吊销；OIDC 仅未知 `kid` 锁外冷却刷新；Apple Sign-In AES-256-GCM 与 S2S `iat` 防重放 |
| `eapi/auth/admin` | `EAdminAuthConfig`、`EAdminAuth`、`New` | 未配置 fail-closed 503；锁外 bcrypt/PBKDF2 校验；有界 IP 限流桶；默认拒绝 `Origin: null`/缺失头与非 HTTPS 访问 `CookieSecure` 接口 |
| `eapi/payment` | `EPaymentService`、`EWechatPayGateway`、`EAlipayGateway`、`EUnconfiguredGateway`、`AutoMigrate`、`Migrate` | 微信支付 V3 + 支付宝当面付；幂等下单；退款不确定错误保留 `pending`、仅明确渠道拒绝回滚；数据库原子 CAS 防超退与防双回滚；SQLite/PostgreSQL `goose_db_version_payment` |

## 标准装配骨架

业务项目入口应拆出 `run() error` 函数，避免在 `main()` 中调用 `os.Exit` 跳过 `defer Close()`：

```go
package main

import (
	"context"
	"fmt"
	"os"
	"time"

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
		ctx, cancel := context.WithTimeout(context.Background(), 5*time.Second)
		rdb, err = cache.Open(ctx, cache.ECacheConfig{URL: cfg.RedisURL}) // 来自环境变量 REDIS_URL
		cancel()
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
- **底层访问**：复杂 SQL、事务和模型迁移直接通过 `db.DB().WithContext(ctx)` 或 `eapi/migrations` 操作；Redis 高级命令通过 `rdb.Client()` 操作 `go-redis/v9`；路由分组通过 `srv.Engine()` 挂载。
- **反代与 IP 安全**：启用 `eapi/apikey` 白名单或 `eapi/auth/admin` 限流时，宿主必须显式调用 `srv.Engine().SetTrustedProxies(...)`，禁止保留 Gin 默认的全网信任代理。
- **扩展阅读**：
  - [响应信封](shared/response-envelope.md) — HTTP 响应、分页、校验错误与状态码映射。
  - [防腐层](shared/anticorruption.md) — 已接入基础库时的禁止模式与替换入口。
  - 可运行完整示例参考模块仓库内 `foundations/backend-go/cmd/example/main.go`。
