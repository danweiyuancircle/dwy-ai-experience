---
name: dwy-go-appkit
description: 使用或排查 DWY 自有 Go 后台基础库（foundations/backend-go / eapi/*），包括配置、日志、错误、统一响应、GORM 数据库、Redis 缓存、JWT/ES256 鉴权、Gin 服务、时间/脱敏/设备指纹/迁移、对象存储与下载对账、异步任务、邮件验证码、运营通知与 Webhook、API Key、公告、配置中心、应用认证与支付时使用。
---

# Go 自有基础库

## foundations/backend-go 统一接入

Go 1.27 及以上通过单一 Go Module 接入 `github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go`。全部 `eapi/*` 子包共享同一个发布版本（Git 标签格式 `foundations/backend-go/vMAJOR.MINOR.PATCH`），业务按需 `import` 所需子包即可，不拆独立仓库或独立模块。

```bash
go get github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go@<version>
```

先按[版本与源码定位](references/version-resolution.md)确认项目的 Go 版本、`go.mod` / `go.sum`、`replace` 覆盖和实际解析的模块版本，匹配对应版本后再查模块资料。下文通用约定与项目实际版本有差异时，以实际版本的公开接口、实现和测试为准。

**项目接入自有基础库后，新增和修改的代码必须直接复用实际版本中满足需求的公开能力。** 配置、日志、错误码、响应信封、分页、GORM 数据库连接、Redis 缓存、JWT/ES256、Gin 服务、时间、脱敏、邮箱白名单、周期调度、设备指纹、数据库迁移、S3 存储、下载对账、异步任务、邮件验证码、运营通知/Webhook、API Key、公告、配置中心、应用认证、管理员认证与支付等已有能力，禁止手写、复制、另接入第三方等价实现或再套同功能包装。只有核实能力缺失或接口确实无法满足需求时，才补具体缺口，优先组合已有能力。开发和评审时检查本次涉及的模块。

## Gin 接入与检查

通过 `srv.Handle(...)` 注册业务 Handler，使用 `BindJSON[T]` / `BindQuery[T]` 绑定入参，`WriteOK` / `WriteCreated` / `WritePage` 输出成功响应，返回 `*errors.EError` 表达业务失败。

检查 `eapi/security` 的 bcrypt 双端长度限制、`eapi/database` 的 SQLite 内存库单连接设置、`response.Page` 与 `server.WritePage` 的空数组归一化，以及 `eapi/server` 对空来源和携带凭据的通配来源的拒绝策略。

## 按需求读取资料

| 需求 | 子包入口 | 接入资料 |
| --- | --- | --- |
| 配置、日志、数据库、Redis、JWT/ES256、Gin 服务及全部 `eapi/*` 扩展子包速查 | `eapi/config`、`eapi/logger`、`eapi/database`、`eapi/cache`、`eapi/security`、`eapi/server` 及 `dt`/`periodic`/`email`/`masking`/`identity`/`device`/`migrations`/`storage`/`downloads`/`tasks`/`emailprovider`/`notify`/`apikey`/`announcements`/`systemconfig`/`auth`/`auth/admin`/`payment` | [Go EAPI 核心与模块总览](references/eapi/guide.md) |
| 统一 HTTP 响应信封、分页与标准错误码映射 | `eapi/errors`、`eapi/response`、`eapi/server` | [响应信封](references/eapi/shared/response-envelope.md) |
| 避免绕过基础库直调底层 API | 全部 `eapi/*` | [防腐层](references/eapi/shared/anticorruption.md) |
| 核对接入版本、本地 `replace` 与上游更新 | `go.mod` / `go.sum` | [版本与源码定位](references/version-resolution.md) |

只读本次任务涉及的资料，不加载无关文档或擅自升级依赖。底层成熟库能力通过公开访问器直接使用（`EServer.Engine()`、`EDatabase.DB()`、`ECache.Client()`、`ELogger.Slog()`）；业务领域模型、权限策略与 HTTP 路由编排由宿主项目承担。Go 语言规范与测试使用 `dwy-go`，包分层与依赖方向使用 `dwy-go-architecture`，Gin + GORM 接口开发使用 `dwy-gin`。

## 后续迭代

以 `foundations/backend-go/v0.1.0` 为统一发行起点。新增基础能力沿用 `foundations/backend-go/go.mod` 下新增或扩展 `eapi/*` 子包，只维护一个版本、一份变更记录和统一回归测试（`go test -race ./...`），不为单个子能力另建发行模块或独立 Skill。兼容更新同步维护本 Skill 资料并注明能力下限；破坏性变更（含 `0.x` 次版本不兼容调整）在本 Skill 中明确版本范围、差异与迁移步骤。

发版前与上一 `foundations/backend-go/v*` 标签比较公开 API、默认行为、配置项、生命周期与迁移说明，在 `foundations/backend-go/CHANGELOG.md` 本版下记录 Skill 同步检查并通过 `scripts/check_release_skills.py` 核验。更新 Skill 不代表自动升级消费项目。
