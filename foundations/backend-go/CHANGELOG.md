# Changelog

本文件遵循 [Keep a Changelog](https://keepachangelog.com/zh-CN/1.1.0/) 风格，版本遵循语义化版本规范，发布标签格式为 `foundations/backend-go/vMAJOR.MINOR.PATCH`。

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
