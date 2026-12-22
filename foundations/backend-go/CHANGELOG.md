# Changelog

本文件遵循 [Keep a Changelog](https://keepachangelog.com/zh-CN/1.1.0/) 风格，版本遵循语义化版本规范，发布标签格式为 `foundations/backend-go/vMAJOR.MINOR.PATCH`。

## 0.2.0 - 2026-12-22

- Skill 同步检查：已更新 tools/dwy-cli/templates/ai-tools/skills/Go/dwy-go-appkit/SKILL.md、tools/dwy-cli/templates/ai-tools/skills/Go/dwy-go-appkit/references/version-resolution.md、tools/dwy-cli/templates/ai-tools/skills/Go/dwy-go-appkit/references/eapi/guide.md、tools/dwy-cli/templates/ai-tools/skills/Go/dwy-go-appkit/references/eapi/shared/response-envelope.md 和 tools/dwy-cli/templates/ai-tools/skills/Go/dwy-go-appkit/references/eapi/shared/anticorruption.md。

### Added

- 全面补齐对标 Python `dwyeapi` 的 18 个新增子包（总计 26 个 `eapi/*` 子包）并增强 `eapi/security` 与 `eapi/server`：
  - **工具与运维（7 个）**：
    - `foundations/backend-go/eapi/dt`：内嵌 `time/tzdata` 的 `Asia/Shanghai` / UTC 时间工具。
    - `foundations/backend-go/eapi/periodic`：固定延迟串行周期调度器 `Run`。
    - `foundations/backend-go/eapi/email`：33 个常见个人邮箱白名单、`.edu`/`.edu.cn` 扩展策略与 Gmail/Googlemail 别名折叠规范化。
    - `foundations/backend-go/eapi/masking`：9 个按 UTF-8 码点切片的敏感信息脱敏函数。
    - `foundations/backend-go/eapi/identity`：统一身份主体 `EPrincipal`、默认 fail-closed `EDenyIdentityVerifier` 与 Gin Bearer 鉴权中间件。
    - `foundations/backend-go/eapi/device`：跨平台（macOS / Linux / Windows / Other）原生设备指纹采集与与 `dwyeapi.device` 逐字节一致的 HMAC-SHA256 派生。
    - `foundations/backend-go/eapi/migrations`：基于 `pressly/goose/v3` `Provider` 的版本化迁移器 `EMigrator`，支持独立版本表。
  - **对象存储与流量对账（2 个）**：
    - `foundations/backend-go/eapi/storage`：基于 AWS SDK v2 的 `ES3Storage`，支持原子落盘下载、SigV4 带 `qid` 预签名与分页/流式列举。
    - `foundations/backend-go/eapi/downloads`：配额同事务冻结、S3 访问日志幂等回执对账、宽限期结算/释放与迟到流量追扣。
  - **异步任务、邮件与通知（3 个）**：
    - `foundations/backend-go/eapi/tasks`：基于 `asynq` + GORM + Redis 的持久化任务框架，含原子抢占、取消协作、进度上报、原子日志追加与 Gin `/tasks` 路由。
    - `foundations/backend-go/eapi/emailprovider`：基于 Resend v4 + Redis 原子 `WATCH/MULTI` 的验证码发送/核销、锁定/重发解锁与双语转义模板。
    - `foundations/backend-go/eapi/notify`：Discord / 企业微信通知出站、内存回执中继、GORM 租约投递队列与 Resend / 微信支付 V3 / Apple ASC / Apple V2（`ES256` + `x5c` 双官方 OID）Webhook 路由。
  - **通用业务与认证支付（6 个）**：
    - `foundations/backend-go/eapi/apikey`：SDK Key 管理、HMAC-SHA256 签名验签、Nonce 防重放、CIDR/IPv4-mapped IPv6 白名单、每日限流与 Gin 中间件/路由。
    - `foundations/backend-go/eapi/announcements`：公开生效公告查询（时区归一化、`[published_at, expired_at)` 窗口、级别排序）与管理端 CRUD 路由。
    - `foundations/backend-go/eapi/systemconfig`：数据库配置中心、行级/整组事务校验、防乱序写穿与 Lua CAS 损坏自愈 Redis 缓存及管理端路由。
    - `foundations/backend-go/eapi/auth`：应用认证运行时（13 张表 + goose 迁移）、可轮换 JWT 会话与重放全族吊销、Google/Apple OIDC（未知 `kid` 冷却刷新与锁外 IO）、Apple Sign-In（AES-256-GCM 授权/退避撤销/S2S 防重放）与全套 Gin 路由。
    - `foundations/backend-go/eapi/auth/admin`：独立管理员 Cookie 会话认证（锁外慢哈希校验、有界 IP 限流、严格同源/HTTPS CSRF 防护、改密全量撤销）。
    - `foundations/backend-go/eapi/payment`：微信支付 V3 + 支付宝当面付网关、幂等下单占坑、金额精确校验、数据库原子 CAS 退款额度预占与状态机、SQLite/PostgreSQL goose 迁移。
- **已有核心子包增强**：
  - `foundations/backend-go/eapi/security`：为 `EJWTManager` 补充可选 `Audience`、`KeyID`、`SignWithClaims`、`VerifyRaw`；新增 ES256（P-256）多公钥轮换 `EECJWTManager` 与 PEM 解析函数。
  - `foundations/backend-go/eapi/server`：`BindJSON` 命中 `*http.MaxBytesError` 时统一映射为 `413 REQUEST_TOO_LARGE`。

### 新增锁定直接依赖

- `github.com/aws/aws-sdk-go-v2 v1.51.0`（含 `credentials v1.22.1`、`service/s3 v1.119.1`）
- `github.com/hibiken/asynq v0.26.0`
- `github.com/pressly/goose/v3 v3.30.2`
- `github.com/resend/resend-go/v4 v4.17.0`

## 0.1.0 - 2026-12-21

- Skill 同步检查：已更新 tools/dwy-cli/templates/ai-tools/skills/Go/dwy-go-appkit/SKILL.md、tools/dwy-cli/templates/ai-tools/skills/Go/dwy-go-appkit/references/eapi/guide.md 和 tools/dwy-cli/templates/ai-tools/skills/Go/dwy-go-appkit/references/version-resolution.md。

### Added

- 初始化单 Go Module 基础库 `github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go`（Go `1.27.5`）。
- **核心子包（8 个）**：
  - `foundations/backend-go/eapi/config`：环境常量（`dev` / `test` / `prod`，安全默认 `prod`）、`EBaseConfig`、`EValidator`、泛型 `Load[T]` 及 `.env` / 进程环境变量 / `WithEnvMap` 优先级加载与校验。
  - `foundations/backend-go/eapi/logger`：基于 `log/slog` 的 `ELogger`，开发态使用 `TextHandler`、非开发态使用 `JSONHandler`，支持 `lumberjack` 轮转文件双写与级别解析。
  - `foundations/backend-go/eapi/errors`：统一业务错误 `EError`、字段错误 `EFieldError`、标准错误码常量及 `NotFound` / `Business` / `Validation` / `Unauthorized` / `Forbidden` / `Internal` / `As` 辅助函数。
  - `foundations/backend-go/eapi/response`：与 `@dwydev/eui/kit` `unwrapPlugin` 和 `dwyeapi` 对齐的 `EResponse[T]`、`EPageData[T]`（自动归一化 `nil` 切片为空数组）与 `EPagination`。
  - `foundations/backend-go/eapi/database`：基于 GORM 的 `EDatabase`（支持 PostgreSQL 与纯 Go SQLite、自动识别 DSN、SQLite 内存库单连接保护）、`ETimestamps` 软删除基类及过滤绑定参数的 `slog` 慢查询/错误日志桥接。
  - `foundations/backend-go/eapi/cache`：基于 `go-redis/v9` 的 `ECache`，支持 `URL` / `Addr` 配置、启动 `Ping` 探活、失败自动释放与 URL 凭据脱敏。
  - `foundations/backend-go/eapi/security`：严格限定 HS256 的 `EJWTManager`（支持 access / refresh 令牌、`exp` / `iss` / 类型校验与算法混淆防护）与限制 72 字节上限的 bcrypt 密码哈希工具。
  - `foundations/backend-go/eapi/server`：Gin 启动器 `EServer`，内置 `RequestID`、`Recovery`（生产脱敏、开发附带摘要）、结构化 `RequestLogger`、可选 `CORS`、统一 404 / 405 信封、`GET /healthz`、`BindJSON` / `BindQuery` 422 校验适配、`AuthMiddleware` 与 `SIGINT` / `SIGTERM` 优雅停机。
- **示例服务**：`foundations/backend-go/cmd/example` 最小可运行示例入口，串联各核心子包。
- **文档与测试清单**：新增 `foundations/backend-go/README.md`、`foundations/backend-go/CHANGELOG.md`、`foundations/backend-go/TEST_CASES.md`。

### 锁定依赖基线

- Go：`1.27.5`
- `github.com/gin-gonic/gin v1.12.0`
- `github.com/gin-contrib/cors v1.7.11`
- `github.com/go-playground/validator/v10 v10.30.3`
- `github.com/caarlos0/env/v11 v11.4.2`
- `gopkg.in/natefinch/lumberjack.v2 v2.2.1`
- `gorm.io/gorm v1.31.2`
- `gorm.io/driver/postgres v1.6.3`
- `github.com/glebarez/sqlite v1.11.0`
- `github.com/redis/go-redis/v9 v9.24.1`
- `github.com/golang-jwt/jwt/v5 v5.4.0`
- `golang.org/x/crypto v0.61.0`
- `github.com/google/uuid v1.6.0`
- `github.com/alicebob/miniredis/v2 v2.41.0`（仅测试）
