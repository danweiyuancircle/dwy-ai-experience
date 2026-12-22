# 响应信封与错误码映射

`foundations/backend-go` 与 Python `dwyeapi` 及前端 `@dwydev/eui/kit`（`unwrapPlugin`）共享同一套 HTTP 响应契约。

## 统一信封结构

```json
{
  "code": "SUCCESS",
  "message": "success",
  "data": {},
  "timestamp": 1766275200
}
```

- **成功响应**：使用 `server.WriteOK(c, data)`（200）、`server.WriteCreated(c, data)`（201）或 `server.WritePage(c, items, total, pg)`（200）。
- **分页载荷**：`response.EPageData[T]`（`items`、`total`、`page`、`page_size`）。`items` 为 `nil` 时自动归一化为空数组 `[]`，不输出 `null`。分页参数使用 `response.NewPagination(page, pageSize, maxPageSize)` 规范化，调用 `pg.Offset()` / `pg.Limit()`。
- **失败响应**：业务 Handler 配合 `srv.Handle(func(c *gin.Context) error { ... })` 直接返回 `eapi/errors` 构造的 `*EError`（或标准 `error`），由框架统一映射并输出信封，不在业务层手动拼错误 JSON。

## 错误码与 HTTP 状态码映射

| HTTP 状态 | 错误码常量 / 值 | 构造或触发方式 | 说明 |
| --- | --- | --- | --- |
| `200` / `201` | `response.CodeSuccess`（`SUCCESS`） | `server.WriteOK` / `WriteCreated` / `WritePage` | 成功响应；`GET /healthz` 返回 `{"status":"ok"}` |
| `401` | `errors.CodeAuthFailed`（`AUTHENTICATION_FAILED`） | `errors.Unauthorized(msg)` / `server.AuthMiddleware` | 缺失或无效 Bearer 令牌、过期令牌、误用 refresh token |
| `403` | `errors.CodePermission`（`PERMISSION_DENIED`） | `errors.Forbidden(msg)` | 已认证但无权限访问目标资源 |
| `404` | `errors.CodeNotFound`（`NOT_FOUND`） | `errors.NotFound(resource)` / Gin `NoRoute` | 资源不存在或未匹配路由 |
| `405` | `HTTP_405` | Gin `NoMethod` | 路由存在但方法不支持 |
| `413` | `REQUEST_TOO_LARGE` | `server.BindJSON`（命中 `*http.MaxBytesError`）/ `apikey` 请求体超限 | 请求体大小超过限制（`v0.2.0` 起） |
| `422` | `errors.CodeValidation`（`VALIDATION_ERROR`） | `errors.Validation(fields)` / `server.BindJSON` / `server.BindQuery` | 请求体/查询参数校验失败，`data.errors` 为 `[{field, message}]`，字段名取 `json`/`form` tag |
| `422` | `errors.CodeBusiness`（`BUSINESS_ERROR`）或自定义 code | `errors.Business(code, msg)` | 业务规则不满足 |
| `500` | `errors.CodeInternal`（`INTERNAL_ERROR`） | `errors.Internal(err)` / 普通 `error` / `RecoveryMiddleware` | 服务端记录 `ERROR` 日志；生产环境固定返回 `"服务器内部错误"`，不泄露内部明细 |
