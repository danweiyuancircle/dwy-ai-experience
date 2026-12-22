# foundations/backend-go

面向高并发与容器化部署的 Go + Gin 后台基础库，全面对标 Python `dwyeapi` 的核心基础设施、实用工具、可选扩展与共享业务模块，并与前端 `@dwydev/eui/kit`（`unwrapPlugin`）保持一致的响应信封、错误码契约与安全默认行为。

## 架构与发版策略

- **Module 路径**：`github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go`
- **Go 工具链基线**：`go 1.27.5`（见 `foundations/backend-go/go.mod`）
- **单 Module 分包**：仓库内维护单一 `foundations/backend-go/go.mod`、单一版本与统一回归测试（`go test -race ./...`），业务按需 `import` 所需 `eapi/*` 子包，编译器按需裁剪未引用依赖。
- **Tag 约定**：子目录 Go Module 语义化标签格式为 `foundations/backend-go/vMAJOR.MINOR.PATCH`。
- **命名与透出原则**：自有封装公开类型统一使用 `E` + PascalCase（如 `EBaseConfig`、`ELogger`、`EError`、`EResponse`、`EDatabase`、`ECache`、`EJWTManager`、`EECJWTManager`、`EServer`、`ES3Storage`、`EAuthRuntime`、`EPaymentService`）；底层成熟库直接暴露实例（`EServer.Engine()`、`EDatabase.DB()`、`ECache.Client()`、`ELogger.Slog()`），不做无意义透传壳。
- **单向无环依赖**：全部 26 个 `eapi/*` 子包保持严格无环 DAG，核心层不反向依赖业务模块。

### 引入方式

```bash
go get github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go@v0.2.0
```

## 子包速查表（26 个 `eapi/*` 子包）

### 一、核心基础设施（8 个）

| 子包路径 | 用途 | 主要导出类型与函数 |
| --- | --- | --- |
| `foundations/backend-go/eapi/config` | 环境判定（默认 `prod`）、`.env` 解析与环境变量结构体加载校验 | `EnvDev`、`EnvTest`、`EnvProd`；`EBaseConfig`、`EValidator`、`LoadOption`；`Load[T]`、`WithEnvFile`、`WithEnvMap` |
| `foundations/backend-go/eapi/logger` | 基于 `log/slog` 的结构化日志（`dev` 文本、其余 JSON）与 `lumberjack` 轮转双写 | `ELogOptions`、`ELogger`（`Slog` / `Close`）；`New`、`ParseLevel` |
| `foundations/backend-go/eapi/errors` | 与 HTTP 框架解耦的统一业务错误与标准错误码 | `CodeUnknown` / `CodeNotFound` / `CodeBusiness` / `CodeValidation` / `CodeAuthFailed` / `CodePermission` / `CodeInternal`；`EFieldError`、`EError`；`New`、`NotFound`、`Business`、`Validation`、`Unauthorized`、`Forbidden`、`Internal`、`As` |
| `foundations/backend-go/eapi/response` | 统一 API 响应信封与分页参数规范化（含溢出保护） | `CodeSuccess`、`DefaultMessage`、`DefaultPageSize`、`DefaultMaxPageSize`；`EResponse[T]`、`EPageData[T]`、`EPagination`；`OK[T]`、`Page[T]`、`Error`、`NewPagination` |
| `foundations/backend-go/eapi/database` | GORM 连接池管理（PostgreSQL + 纯 Go SQLite）、时间戳软删除基类与脱敏 `slog` 日志桥接 | `DriverPostgres`、`DriverSQLite`；`EDBConfig`、`ETimestamps`、`EDatabase`（`DB` / `Ping` / `Close`）；`Open` |
| `foundations/backend-go/eapi/cache` | `go-redis/v9` 客户端初始化、启动探活与凭据脱敏错误处理 | `ECacheConfig`、`ECache`（`Client` / `Ping` / `Close`）；`Open` |
| `foundations/backend-go/eapi/security` | 严格限定 HS256 的 `EJWTManager`（支持 `aud` / `kid` / `VerifyRaw`）、ES256（P-256）多公钥轮换 `EECJWTManager` 与 72 字节上限 bcrypt 密码哈希 | `EClaims`、`EJWTConfig`、`EJWTManager`、`EECJWTConfig`、`EECJWTManager`；`NewJWTManager`、`NewECJWTManager`、`ParseECPrivateKeyPEM`、`ParseECPublicKeyPEM`、`HashPassword`、`VerifyPassword` |
| `foundations/backend-go/eapi/server` | Gin 启动器、默认中间件链、参数绑定校验（含 `MaxBytesError` → 413）、JWT 鉴权、统一错误映射与优雅停机 | `ECORSOptions`、`EServerOptions`、`EHandlerFunc`、`EServer`；`New`、`WriteOK`、`WriteCreated`、`WritePage`、`WriteError`、`BindJSON[T]`、`BindQuery[T]`、`AuthMiddleware`、`ClaimsFromContext` |

### 二、基础工具与运维能力（7 个）

| 子包路径 | 用途 | 主要导出类型与函数 |
| --- | --- | --- |
| `foundations/backend-go/eapi/dt` | 内嵌 `time/tzdata` 的 `Asia/Shanghai` 与 UTC 统一时间工具 | `ShanghaiTZ`、`UTC`、`DefaultLayout`、`DateLayout`；`Now`、`NowStr`、`Today`、`TodayStr`、`Timestamp`、`After`、`Before`、`UTCNow`、`UTCAfter`、`UTCBefore` |
| `foundations/backend-go/eapi/periodic` | 固定延迟串行周期调度（支持 `context.Context` 取消与错误透传） | `ErrInvalidInterval`、`EPeriodicOptions`；`Run` |
| `foundations/backend-go/eapi/email` | 常用个人邮箱白名单（33 个精确域 + 可选 `.edu`/`.edu.cn`）、Gmail/Googlemail 别名折叠规范化 | `CodeEmailDomainNotAllowed`、`GmailDomains`、`CommonEmailDomains`、`EDomainPolicy`；`DefaultDomainPolicy`、`Canonicalize`、`IsFoldedAlias`、`IsCommonDomain`、`RequireCommonDomain` |
| `foundations/backend-go/eapi/masking` | 敏感信息脱敏（按 UTF-8 码点切片，与 `dwyeapi.masking` 1:1 对齐） | `MaskPhone`、`MaskEmail`、`MaskIDCard`、`MaskBankCard`、`MaskName`、`MaskAddress`、`MaskIP`、`MaskLicensePlate`、`MaskText` |
| `foundations/backend-go/eapi/identity` | 与认证实现解耦的统一身份主体、fail-closed 校验器与 Gin Bearer 鉴权中间件 | `CodeIdentityNotConfigured`、`ErrIdentityNotConfigured`、`EPrincipal`、`IdentityVerifier`、`EDenyIdentityVerifier`；`NewMiddleware`、`FromContext` |
| `foundations/backend-go/eapi/device` | 跨平台原生设备指纹采集（macOS `ioreg` / Linux `/etc/machine-id` / Windows `MachineGuid`）与 HMAC-SHA256 派生（与 `dwyeapi.device` 逐字节一致） | `EDeviceInfo`、`EDeviceOptions`；`Collect`、`NormalizeMachineID`、`DeriveFingerprint` |
| `foundations/backend-go/eapi/migrations` | 基于 `pressly/goose/v3` `Provider` 的版本化 SQL/Go 数据库迁移器（支持独立版本表） | `EMigrator`、`EMigrationStatus`、`Option`；`WithTableName`、`New`、`NewFromDatabase` |

### 三、对象存储与流量对账（2 个）

| 子包路径 | 用途 | 主要导出类型与函数 |
| --- | --- | --- |
| `foundations/backend-go/eapi/storage` | 基于 AWS SDK v2 的 S3 兼容存储封装，支持原子落盘下载、SigV4 带 `qid` 预签名（含 SHA-256 摘要与脱敏）与分页列举 | `ES3Config`、`EObjectInfo`、`ESignedLink`、`EStorageError`、`ErrAccessDenied`、`ErrObjectNotFound`、`ES3Storage`；`NewS3Storage`、`WithHTTPClient` |
| `foundations/backend-go/eapi/downloads` | 对象下载配额冻结、基于 S3 访问日志的幂等回执对账、宽限期到期结算/释放与迟到流量追扣 | `EDownloadEvent`、`EDownloadConfig`、`EDownload`、`EDownloadReceipt`、`EDownloadProcessedLog`、`EGORMDownloadRepository`、`EDownloadManager`；`AutoMigrate`、`NewGORMDownloadRepository`、`NewDownloadManager` |

### 四、异步任务、邮件与通知（3 个）

| 子包路径 | 用途 | 主要导出类型与函数 |
| --- | --- | --- |
| `foundations/backend-go/eapi/tasks` | 基于 `asynq` + GORM + Redis 的持久化异步任务框架，支持原子抢占、取消协作、进度上报、原子日志追加与 Gin `/tasks` 路由 | `ETask`、`ETaskRegistry`、`ETaskContext`、`ETaskService`、`EAsynqEnqueuer`、`ETaskWorker`；`AutoMigrate`、`RegisterRoutes` |
| `foundations/backend-go/eapi/emailprovider` | 基于 Resend v4 + Redis 原子 `WATCH/MULTI` 的邮箱验证码发信与核销（含防爆破锁定、重发解锁、双语转义 HTML/纯文本模板） | `EEmailSettings`、`EResendConfig`、`EEmailProviderBase`、`EResendEmailProvider`、`EmailProvider`；`RegisterProvider`、`NewEmailProvider` |
| `foundations/backend-go/eapi/notify` | 运营通知出站（Discord / 企业微信）、内存回执中继、GORM 租约投递队列与 Webhook 入口（Resend Svix / 微信支付 V3 / Apple ASC / Apple App Store Server V2 `x5c` 证书链校验） | `ENotifier`、`EDiscordTarget`、`EWeComTarget`、`ENotificationRelay`、`EGORMDeliveryQueue`；`RegisterResendWebhookRoutes`、`RegisterWechatPayWebhookRoutes`、`RegisterAppleASCWebhookRoutes`、`RegisterAppleV2WebhookRoutes` |

### 五、通用业务与认证支付模块（6 个）

| 子包路径 | 用途 | 主要导出类型与函数 |
| --- | --- | --- |
| `foundations/backend-go/eapi/apikey` | SDK API Key 生命周期管理、HMAC-SHA256 签名验签、Nonce 防重放、CIDR/IPv4-mapped IPv6 白名单、每日限流与 Gin 中间件/路由 | `EAPIKeyConfig`、`EAPIKey`、`EAPIKeyService`；`NewService`、`RegisterKeyRoutes`、`NewSDKAuthMiddleware`、`SignRequest`、`IPInWhitelist` |
| `foundations/backend-go/eapi/announcements` | 公开生效公告查询（`[published_at, expired_at)` 时区归一化、级别优先级排序）与管理端 CRUD Gin 路由 | `EAnnouncementConfig`、`EAnnouncement`、`EAnnouncementService`；`NewService`、`RegisterPublicRoutes`、`RegisterAdminRoutes` |
| `foundations/backend-go/eapi/systemconfig` | 数据库配置中心、行级/整组事务校验、防乱序写穿与 Lua CAS 损坏自愈 Redis 缓存、管理端 Gin 路由 | `ESystemConfigConfig`、`ESystemConfig`、`EConfigCache`、`ESystemConfigService`；`NewService`、`NewConfigCache`、`RegisterAdminRoutes` |
| `foundations/backend-go/eapi/auth` | 应用认证运行时（13 张表 + goose 迁移）、可轮换 JWT 会话与重放全族吊销、Google/Apple OIDC（未知 `kid` 冷却刷新与锁外 IO）、Apple Sign-In（AES-256-GCM 授权/退避撤销/S2S 防重放）、邮箱与用户名全套 Gin 路由 | `EAuthRuntime`、`EJWTSessionBackend`、`EGoogleOIDCVerifier`、`EAppleOIDCVerifier`、`EAppleAuthService`；`AutoMigrate`、`Migrate`、`InstallRuntimeRoutes` |
| `foundations/backend-go/eapi/auth/admin` | 独立管理员 Cookie 会话认证（bcrypt / PBKDF2-SHA256 锁外校验、有界 IP 滑动限流、严格同源/HTTPS CSRF 保护、改密全量吊销） | `EAdminAuthConfig`、`EAdminAuth`；`New` |
| `foundations/backend-go/eapi/payment` | 微信支付 V3 + 支付宝当面付网关、幂等下单占坑、金额精确校验、数据库原子 CAS 退款额度预占与状态机、SQLite/PostgreSQL goose 迁移 | `EPaymentOrder`、`EPaymentRefund`、`EWechatPayGateway`、`EAlipayGateway`、`EUnconfiguredGateway`、`EPaymentService`；`AutoMigrate`、`Migrate`、`NewService` |

## 统一响应信封与错误码映射

所有 HTTP 响应均使用 `response.EResponse[T]`，与 `@dwydev/eui/kit` 的 `unwrapPlugin` 及 `dwyeapi` 保持一致：

```json
{
  "code": "SUCCESS",
  "message": "success",
  "data": {},
  "timestamp": 1766275200
}
```

- **分页响应**：`data` 为 `response.EPageData[T]`（`items`、`total`、`page`、`page_size`）；`items` 为 `nil` 时自动规范化为空数组 `[]`，不输出 `null`。
- **校验失败响应**：`data` 为 `{"errors": [{"field": "...", "message": "..."}]}`，`BindJSON` / `BindQuery` 使用 `json` / `form` Tag 路径输出字段名，不泄露 Go 结构体名。

### 错误码映射表

| HTTP 状态码 | 错误码常量 / 值 | 构造或触发来源 | 说明 |
| --- | --- | --- | --- |
| `200` / `201` | `response.CodeSuccess` (`SUCCESS`) | `server.WriteOK` / `WriteCreated` / `WritePage` | 成功响应；`GET /healthz` 返回 `{"status":"ok"}` |
| `401` | `errors.CodeAuthFailed` (`AUTHENTICATION_FAILED`) | `errors.Unauthorized(...)` / `server.AuthMiddleware` / `identity.NewMiddleware` | 缺失或非法 Bearer 凭据、过期令牌、使用 refresh token 访问受保护接口 |
| `403` | `errors.CodePermission` (`PERMISSION_DENIED`) | `errors.Forbidden(...)` | 权限不足 |
| `404` | `errors.CodeNotFound` (`NOT_FOUND`) | `errors.NotFound(resource)` / Gin `NoRoute` | 业务资源不存在或路由未匹配（`NoRoute` 提示 `"接口不存在"`） |
| `405` | `HTTP_405` | Gin `NoMethod`（`HandleMethodNotAllowed = true`） | 路由存在但请求方法不支持（提示 `"请求方法不支持"`） |
| `413` | `REQUEST_TOO_LARGE` | `server.BindJSON`（命中 `*http.MaxBytesError`）/ `apikey` 请求体超限 | 请求体大小超过限制 |
| `422` | `errors.CodeValidation` (`VALIDATION_ERROR`) | `errors.Validation(fields)` / `server.BindJSON` / `server.BindQuery` | 参数校验、空请求体、JSON 语法或字段类型错误 |
| `422` | `errors.CodeBusiness` (`BUSINESS_ERROR`) 或领域自定义 code | `errors.Business(code, msg)` | 业务规则不满足；`code` 为空时默认 `BUSINESS_ERROR` |
| `500` | `errors.CodeInternal` (`INTERNAL_ERROR`) | `errors.Internal(err)` / 普通 `error` / `RecoveryMiddleware` | 服务端记录 `ERROR` 日志（panic 含堆栈）；生产环境固定返回 `"服务器内部错误"`，开发环境附带底层错误或 panic 摘要 |
| — | `errors.CodeUnknown` (`UNKNOWN_ERROR`) | `errors.New(...)` 自定义兜底 | 通用未知错误码常量 |

## 快速开始

以下示例展示核心配置加载、日志初始化、数据库连接、可选 Redis 探活、JWT 鉴权中间件、分页查询与信号优雅停机：

```go
package main

import (
	"context"
	"log"
	"time"

	"github.com/gin-gonic/gin"

	"github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/cache"
	"github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/config"
	"github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/database"
	eapierrors "github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/errors"
	"github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/logger"
	"github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/response"
	"github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/security"
	"github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go/eapi/server"
)

type itemModel struct {
	ID    uint   `gorm:"primaryKey" json:"id"`
	Title string `gorm:"not null" json:"title"`
	database.ETimestamps
}

type createItemReq struct {
	Title string `json:"title" binding:"required,min=1,max=100"`
}

func main() {
	cfg, err := config.Load[config.EBaseConfig](config.WithEnvFile(".env"))
	if err != nil {
		log.Fatal(err)
	}

	appLog, err := logger.New(logger.ELogOptions{
		Environment: cfg.Environment,
		Level:       cfg.LogLevel,
		FilePath:    cfg.LogFile,
	})
	if err != nil {
		log.Fatal(err)
	}
	defer appLog.Close()

	db, err := database.Open(database.EDBConfig{
		DSN:    cfg.DatabaseURL, // 如 ":memory:" 或 postgres://USER:PASSWORD@localhost:5432/DBNAME?sslmode=disable
		Logger: appLog.Slog(),
	})
	if err != nil {
		log.Fatal(err)
	}
	defer db.Close()
	if err := db.DB().AutoMigrate(&itemModel{}); err != nil {
		log.Fatal(err)
	}

	if cfg.RedisURL != "" {
		ctx, cancel := context.WithTimeout(context.Background(), 5*time.Second)
		rdb, err := cache.Open(ctx, cache.ECacheConfig{URL: cfg.RedisURL})
		cancel()
		if err != nil {
			log.Fatal(err)
		}
		defer rdb.Close()
	}

	jwtMgr, err := security.NewJWTManager(security.EJWTConfig{
		Secret: cfg.JWTSecret, // 必填，长度 >= 32 字节
	})
	if err != nil {
		log.Fatal(err)
	}

	srv := server.New(server.EServerOptions{
		Environment: cfg.Environment,
		Addr:        cfg.Addr(),
		Logger:      appLog.Slog(),
	})

	api := srv.Engine().Group("/api", server.AuthMiddleware(jwtMgr))
	api.GET("/me", func(c *gin.Context) {
		claims, ok := server.ClaimsFromContext(c)
		if !ok {
			server.WriteError(c, eapierrors.Unauthorized(""), cfg.IsDev())
			return
		}
		server.WriteOK(c, map[string]any{"subject": claims.Subject, "extra": claims.Extra})
	})

	api.POST("/items", srv.Handle(func(c *gin.Context) error {
		req, err := server.BindJSON[createItemReq](c)
		if err != nil {
			return err
		}
		item := itemModel{Title: req.Title}
		if err := db.DB().Create(&item).Error; err != nil {
			return eapierrors.Internal(err)
		}
		server.WriteCreated(c, item, "创建成功")
		return nil
	}))

	api.GET("/items", srv.Handle(func(c *gin.Context) error {
		q, err := server.BindQuery[response.EPagination](c)
		if err != nil {
			return err
		}
		p := response.NewPagination(q.Page, q.PageSize, 0)
		var (
			items []itemModel
			total int64
		)
		if err := db.DB().Model(&itemModel{}).Count(&total).Error; err != nil {
			return eapierrors.Internal(err)
		}
		if err := db.DB().Offset(p.Offset()).Limit(p.Limit()).Find(&items).Error; err != nil {
			return eapierrors.Internal(err)
		}
		server.WritePage(c, items, total, p.Page, p.PageSize)
		return nil
	}))

	if err := srv.RunWithSignals(); err != nil {
		log.Printf("server exited with error: %v", err)
		return
	}
}
```

## 环境变量说明

基础配置由 `config.EBaseConfig` 通过环境变量 Tag 加载，合并优先级为 `WithEnvMap` > 进程环境变量 > `.env` 文件（`.env` 不存在时自动忽略）：

| 环境变量 | 对应字段 | 默认值 | 说明 |
| --- | --- | --- | --- |
| `ENVIRONMENT` | `Environment` | `prod` | 仅允许 `dev`、`test`、`prod`（大小写不敏感）；`dev` 输出文本日志并启用 Gin Debug 模式，其余均为 JSON 日志与 Release 模式 |
| `APP_NAME` | `AppName` | `dwy-service` | 服务名称 |
| `HOST` | `Host` | `0.0.0.0` | HTTP 监听主机（支持 IPv6） |
| `PORT` | `Port` | `8080` | HTTP 监听端口，合法范围 `1..65535` |
| `LOG_LEVEL` | `LogLevel` | `info` | `debug` / `info` / `warn` / `error` |
| `LOG_FILE` | `LogFile` | 空 | 非空时在输出到 `Output`（默认 stdout）的同时双写到 `lumberjack` 轮转文件 |
| `DATABASE_URL` | `DatabaseURL` | 空 | 数据库连接串，例如 `postgres://USER:PASSWORD@localhost:5432/DBNAME?sslmode=disable` 或 `:memory:` |
| `REDIS_URL` | `RedisURL` | 空 | Redis 连接串，例如 `redis://:PASSWORD@localhost:6379/0` |
| `JWT_SECRET` | `JWTSecret` | 空 | HS256 签名密钥，传入 `security.NewJWTManager` 时长度必须 `>= 32` 字节 |

## 运行测试与示例服务

在 `foundations/backend-go` 目录下执行：

```bash
# 静态检查
cd foundations/backend-go && go vet ./...

# 全量竞态测试
cd foundations/backend-go && go test -race -v ./...

# 启动示例服务（示例使用 SQLite 内存库与占位密钥）
cd foundations/backend-go && \
  ENVIRONMENT=dev \
  HOST=127.0.0.1 \
  PORT=8080 \
  DATABASE_URL=":memory:" \
  JWT_SECRET="REPLACE_WITH_AT_LEAST_32_BYTE_SECRET" \
  go run ./cmd/example
```

接入 PostgreSQL 与 Redis 时，通过环境变量传入实际地址（以下为占位格式）：

```bash
DATABASE_URL="postgres://USER:PASSWORD@localhost:5432/DBNAME?sslmode=disable"
REDIS_URL="redis://:PASSWORD@localhost:6379/0"
```

启动后可访问存活探针 `http://127.0.0.1:8080/healthz` 验证服务状态。测试用例清单见 `foundations/backend-go/TEST_CASES.md`，版本记录见 `foundations/backend-go/CHANGELOG.md`。
