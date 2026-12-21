# Go Gin + GORM 应用层开发规范

适用于基于 Gin + GORM 的 Go 后端应用层开发。包分层与依赖方向见 `dwy-go-architecture`，自有基础库 API 见 `dwy-go-appkit`。

## 一、路由与 Handler 职责

- 路由按业务域分组注册（如 `/api/v1/users`、`/api/v1/items`），禁止把全部业务路由堆在 `main.go` 中。
- Handler 只做三件事：**参数解析与校验 → 调用 Service → 输出响应**，不把业务规则或复杂 SQL 写在 Handler 中。
- URL 资源名使用复数 kebab-case（如 `/api/v1/upload-tasks`），查询参数使用 snake_case（如 `?page=1&page_size=20`）；非 CRUD 动作使用 `POST + 动词`（如 `POST /api/v1/orders/:id/cancel`）。
- 已接入 `foundations/backend-go` 时，统一通过 `srv.Handle(...)` 注册业务 Handler，`BindJSON[T]` / `BindQuery[T]` 绑定入参，`WriteOK` / `WriteCreated` / `WritePage` 输出成功响应，返回 `*errors.EError` 表达业务失败。

## 二、请求校验与 DTO 命名

- 请求与响应结构与数据库 ORM 模型分离，避免客户端直接绑定覆盖敏感列（如 `owner_id`、`role`、`status`、`deleted_at`）。
- 推荐按职责命名：`CreateXxxReq`、`UpdateXxxReq`（可选字段用指针区分“未传”与“零值”）、`ListXxxQuery`、`XxxResp`。
- 入参结构体统一写全 `json` / `form` 与 `binding` tag（长度、范围、必填），确保校验报错输出规范字段名而非 Go 结构体字段名。

## 三、GORM 数据访问规范

- 每次数据库调用必须透传请求上下文：`db.WithContext(c.Request.Context())`。
- 查询列表必须分页并限制单页上限（`response.NewPagination`），禁止无 `Limit` 的全表查询；先查 `Count` 再查当前页数据，且显式指定稳定排序（如 `ORDER BY id DESC`）。
- 避免循环内查询（N+1）：关联数据优先 `Preload` 或单次 `IN` 批量查询后在内存映射。
- 多表写操作或状态机流转必须放入 `db.WithContext(ctx).Transaction(func(tx *gorm.DB) error { ... })`，事务内全程使用 `tx` 而非外部 `db`。
- 明确区分 `gorm.ErrRecordNotFound`（映射为 `errors.NotFound(...)`）与其他数据库错误（包装为内部错误记录日志），禁止把数据库连接异常伪装成 404。
- 严禁字符串拼接用户输入到 `Where` / `Order` / `Raw`：条件值一律参数化占位符 `?`，排序字段走白名单映射。

## 四、鉴权、防越权与缓存安全

- 受保护路由统一挂载 `server.AuthMiddleware(jwtMgr)`，从 `server.ClaimsFromContext(c)` 读取当前用户身份，禁止信任客户端传入的 `user_id` / `owner_id`。
- 详情、更新、删除等单资源操作必须校验资源归属（`owner_id == currentUserID` 或角色权限），无权时返回 `errors.Forbidden(...)`（403）或按业务约定返回 `NotFound`（404）。
- 使用 Redis 读穿缓存时：**先校验权限/归属，通过后再回填缓存**；写操作（更新/删除）提交成功后主动失效对应缓存键，防止脏读和未授权探测预热缓存。
- 日志与错误响应不得输出密码、Bearer Token、Refresh Token、密钥或完整凭据。
