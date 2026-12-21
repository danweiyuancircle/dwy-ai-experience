# foundations/backend-go 测试用例清单

> 运行命令：`cd foundations/backend-go && go vet ./... && go test -race -v ./...`
>
> 当前覆盖 8 个 `eapi/*` 核心子包与 1 个 `cmd/example` 示例服务，共 10 个测试文件、66 个顶层 `Test*` 测试函数。

## 1. `foundations/backend-go/eapi/config`

测试文件：`foundations/backend-go/eapi/config/config_test.go`（8 项）

| 测试函数 | 覆盖场景 |
| --- | --- |
| `TestLoadDefaultsSafeProd` | 默认字段值（`prod`、`dwy-service`、`0.0.0.0`、`8080`、`info`）、`Addr()` 与 `IsDev` / `IsTest` / `IsProd` |
| `TestLoadWithoutEnvironmentVarDefaultsToProd` | 进程未设置 `ENVIRONMENT` 时安全默认回退为 `prod` |
| `TestEnvironmentHelpersAndAddr` | `IsDev` / `IsTest` / `IsProd` 大小写与空白处理、未知环境按 `prod` 安全兜底，以及 IPv4 / IPv6 `Addr()` 格式化 |
| `TestValidateNormalizationAndErrors` | `ENVIRONMENT` 归一化为小写、拒绝非法环境值、空 `ENVIRONMENT` 环境变量走 `envDefault` 回退与直接调用 `Validate()` 报错、端口 `1..65535` 边界校验 |
| `TestEnvFileParsingAndPriority` | `.env` 注释 / `export` / 单双引号 / 行内注释 / 转义换行 / URL 含 `#` 解析，以及 `WithEnvMap` > 进程环境变量 > `.env` 优先级 |
| `TestWithEnvFileMissingIsIgnored` | 指定不存在的 `.env` 文件时静默忽略不报错 |
| `TestWithEnvFileSyntaxError` | `.env` 缺少 `=`、空键名、未闭合双引号、未闭合单引号语法报错 |
| `TestEmbeddedBaseConfigAutoValidation` | 业务结构体嵌入 `EBaseConfig` 自动触发校验，以及实现自定义 `EValidator` 时的联合校验 |

## 2. `foundations/backend-go/eapi/logger`

测试文件：`foundations/backend-go/eapi/logger/logger_test.go`（6 项）

| 测试函数 | 覆盖场景 |
| --- | --- |
| `TestParseLevel` | 空串/空白默认 `info`、`debug` / `info` / `warn` / `error` 大小写解析及未知级别报错 |
| `TestDevUsesTextHandlerAndRespectsLevel` | `dev` 环境使用 `TextHandler`、过滤低于设定级别的日志且 `Close()` 无文件句柄时不报错 |
| `TestProdAndNonDevUseJSONHandler` | `prod` / `test` / 空环境统一输出合法 JSON 日志并保留级别与结构化字段 |
| `TestNewInvalidLevelReturnsError` | 传入非法日志级别时 `New` 返回错误 |
| `TestFileOutputWritesBothOutputAndFile` | 指定 `FilePath` 自动创建嵌套目录、同时写入 `Output` 与日志文件并可正常 `Close()` |
| `TestFileOutputDefaultsAndInvalidParentDir` | 轮转参数零值与 `Compress == nil` 走默认值；父路径为普通文件无法建目录时返回错误 |

## 3. `foundations/backend-go/eapi/errors`

测试文件：`foundations/backend-go/eapi/errors/errors_test.go`（6 项）

| 测试函数 | 覆盖场景 |
| --- | --- |
| `TestErrorConstants` | 7 个标准错误码常量取值核对 |
| `TestNewAndErrorFormatting` | `New` 构造、`Error()` 文本格式，以及 `WithCause` 返回副本不修改原对象 |
| `TestWithDetails` | `WithDetails` 附加结构化详情且返回新副本不污染原错误 |
| `TestConstructors` | `NotFound`（含空资源名）、`Business`（含空 code 兜底）、`Unauthorized`、`Forbidden`、`Internal`（含根因保留）状态码、错误码与默认/自定义提示 |
| `TestValidationAndJSONSerialization` | `Validation` 构造 422 校验错误及 `Details` JSON 序列化，`nil` 字段切片归一化为 `{"errors":[]}` |
| `TestUnwrapErrorsIsAndAs` | 多层 `fmt.Errorf("%w")` 包装下的 `Unwrap`、标准库 `errors.Is` / `errors.As` 与 `errors.As` 辅助函数（含普通错误和 `nil`） |

## 4. `foundations/backend-go/eapi/response`

测试文件：`foundations/backend-go/eapi/response/response_test.go`（6 项）

| 测试函数 | 覆盖场景 |
| --- | --- |
| `TestConstants` | `CodeSuccess`、`DefaultMessage`、`DefaultPageSize`、`DefaultMaxPageSize` 常量核对 |
| `TestOKAndJSONEnvelope` | `OK` 信封仅含 `code` / `message` / `data` / `timestamp` 四个 JSON 字段、Unix 秒时间戳范围及自定义/空 `message` 处理 |
| `TestPageAndNilSliceNormalization` | `Page` 对 `nil` 切片规范化为 JSON 空数组 `[]`，以及非空分页数据与自定义 `message` |
| `TestErrorEnvelope` | `Error` 错误信封构造、时间戳及 JSON 序列化 |
| `TestPaginationBoundaries` | `NewPagination` 对正常值、零值、负数、超过默认/自定义上限及小上限截断默认页大小的边界处理，`Offset()` 与 `Limit()` 计算 |
| `TestPaginationZeroStructDefenseAndJSONTags` | 零值与负值 `EPagination` 直接调用 `Offset()` / `Limit()` 防御返回 0，及 `page` / `page_size` JSON 字段名 |

## 5. `foundations/backend-go/eapi/database`

测试文件：`foundations/backend-go/eapi/database/database_test.go`（7 项）

| 测试函数 | 覆盖场景 |
| --- | --- |
| `TestOpen_EmptyDSN` | 空串及纯空白 DSN 拒绝打开 |
| `TestOpen_UnknownDriver` | 显式不支持的驱动名与无法识别的 DSN 返回错误 |
| `TestDetectDriver` | 显式驱动归一化（`postgres` / `sqlite`）及 Postgres URL / KV DSN、SQLite `:memory:` / `file:` / `.db` / `.sqlite` / `.sqlite3` 自动识别与非法 DSN 拒绝 |
| `TestEDatabase_SQLiteMemory_CRUDSoftDeletePingClose` | SQLite 内存库 `Open` / `Ping` / `AutoMigrate` / CRUD / `ETimestamps` JSON 字段（隐藏 `DeletedAt`）/ 软删除与 `Unscoped` 查询 / `Close` 后 `Ping` 失败 |
| `TestEDatabase_SQLiteMemory_ConcurrentQueriesNoTableLoss` | SQLite `:memory:` 自动固定单连接（`MaxOpenConnections == 1`），16 并发协程查询不丢表 |
| `TestEDatabase_PoolConfig` | 文件 SQLite 默认 `MaxOpenConns=25`、自定义连接池参数以及 `MaxIdleConns > MaxOpenConns` 约束 |
| `TestEDatabase_SlogLoggerBridge` | 慢查询输出 `WARN` 且不泄露绑定参数、`gorm.ErrRecordNotFound` 不记 `ERROR`、真实 SQL 错误输出 `ERROR` 且通过参数过滤防敏感值泄露 |

## 6. `foundations/backend-go/eapi/cache`

测试文件：`foundations/backend-go/eapi/cache/cache_test.go`（6 项）

| 测试函数 | 覆盖场景 |
| --- | --- |
| `TestOpen_EmptyConfig` | `URL` 与 `Addr` 同时为空或空白时返回错误 |
| `TestOpen_InvalidURL` | 非法 scheme、非法 DB 索引、畸形 URL 解析报错，且错误信息不泄露 URL 中的明文密码 |
| `TestOpen_UnreachableAddr` | 不可达 TCP 地址启动探活失败返回错误 |
| `TestOpen_WithAddr_Miniredis` | 基于 `miniredis` 使用 `Addr` + 自定义连接池与超时打开、`Ping`、`Set` / `Get` 及 `Close` 后 `Ping` 失败 |
| `TestOpen_WithURL_Miniredis` | 基于 `miniredis`（启用密码鉴权）验证 `URL` 优先于 `Addr`、默认连接池与超时、DB 索引生效与读写 |
| `TestOpen_URLOverridesNonZeroOptions` | 使用 `URL` 时显式非零 `PoolSize` 与各项超时参数覆盖解析结果 |

## 7. `foundations/backend-go/eapi/security`

### JWT 测试

测试文件：`foundations/backend-go/eapi/security/jwt_test.go`（8 项）

| 测试函数 | 覆盖场景 |
| --- | --- |
| `TestNewJWTManager_RejectsShortSecret` | 拒绝空密钥及长度小于 `MinJWTSecretLen`（32 字节）的密钥 |
| `TestNewJWTManager_Defaults` | 默认 `Issuer`（`dwyeapi`）、默认 access TTL（`30m`）与 refresh TTL（`7d`） |
| `TestJWTManager_RejectsEmptySubject` | `SignAccess` 与 `SignRefresh` 拒绝空 `subject` |
| `TestJWTManager_SignAccessAndVerifyRoundTrip` | `SignAccess` 携带自定义 `Issuer`、`AccessTokenTTL`、`Extra` 往返校验，以及省略或传入空 `expectedType` |
| `TestJWTManager_SignRefreshAndVerify` | `SignRefresh` 签发与校验刷新令牌（`TokenTypeRefresh`、`Extra == nil`） |
| `TestJWTManager_Verify_TokenTypeMismatch` | access 与 refresh 令牌混用时返回 `ErrTokenTypeMismatch` |
| `TestJWTManager_Verify_ExpiredToken` | 已过期令牌返回 `ErrExpiredToken` |
| `TestJWTManager_Verify_SecurityAttacksAndInvalidTokens` | 空令牌、畸形令牌、错误密钥、签名篡改、`alg: none`、HS384 算法混淆、RS256 非对称算法、缺失 `exp`、错误 `iss` 均返回 `ErrInvalidToken` |

### 密码哈希测试

测试文件：`foundations/backend-go/eapi/security/password_test.go`（3 项）

| 测试函数 | 覆盖场景 |
| --- | --- |
| `TestHashAndVerifyPassword` | bcrypt 哈希生成与正确/错误密码校验，验证同密码两次哈希盐值不同 |
| `TestHashPassword_BoundaryAndInvalidInputs` | 拒绝空密码、接受恰好 72 字节密码、拒绝 73 字节 ASCII 及超 72 字节多字节 UTF-8 密码 |
| `TestVerifyPassword_InvalidInputs` | 空密码、空哈希、双空及畸形哈希字符串均返回 `false` |

## 8. `foundations/backend-go/eapi/server`

测试文件：`foundations/backend-go/eapi/server/server_test.go`（12 项）

| 测试函数 | 覆盖场景 |
| --- | --- |
| `TestHealthEndpoint` | 默认 `GET /healthz` 返回 200 信封、自定义 `HealthPath`、`HealthPath: "-"` 禁用健康路由并返回 404 信封 |
| `TestRequestIDMiddleware` | 缺失头自动生成 UUID 并写入上下文与响应头、透传合法 `X-Request-ID`、拒绝超长/含换行/非 ASCII/空白非法头并重生成 |
| `TestWriteHelpers` | `WriteCreated` 返回 201 信封、`WritePage` 返回 200 且归一化 `nil` 切片为 `"items":[]` |
| `TestHandleErrorsDevVsProd` | 404 / 422 / 401 / 403 / 500 `EError`、包装错误与普通 `error` 在 `prod`（脱敏）与 `dev`（附带原因）下的状态码、信封与 5xx `ERROR` 日志 |
| `TestHandleDoesNotOverwriteWrittenResponse` | Handler 已写入响应后再返回 error 时不覆盖原响应 |
| `TestRecoveryMiddleware` | Panic 捕获：`prod` 返回脱敏 500 信封并记录带 `request_id` 与堆栈的 `ERROR` 日志；`dev` 响应附带 panic 摘要 |
| `TestNoRouteAndNoMethod` | 未匹配路由返回 404 `NOT_FOUND` 信封、方法不允许返回 405 `HTTP_405` 信封及 4xx `WARN` 访问日志 |
| `TestBindJSONAndBindQuery` | `BindJSON` / `BindQuery` 成功路径、字段校验失败 422 `data.errors`、畸形 JSON、空体、错误字段类型、嵌套结构体 `json` Tag 点分路径及非数字查询参数，确认不泄露 Go 结构体名 |
| `TestCORSPreflight` | 启用 `ECORSOptions` 时 `OPTIONS` 预检返回 204 及正确的 `Allow-Origin` / `Allow-Credentials` / `Allow-Headers` |
| `TestAuthMiddleware` | 缺失/非 Bearer/空 Bearer/无效/过期/refresh 令牌拒绝 401、小写 `bearer` 有效 access 令牌通过并写入 `EClaims`、`nil` `EJWTManager` 返回 401 |
| `TestRunGracefulShutdown` | `Serve` 收到 `ctx` 取消后等待在途慢请求完成再正常退出返回 `nil` |
| `TestRunDirectWithRandomPort` | `Run` 绑定 `127.0.0.1:0` 随机端口、`Addr()` 反映真实监听地址、`/healthz` 可访问且取消 `ctx` 后干净退出 |

## 9. `foundations/backend-go/cmd/example`

测试文件：`foundations/backend-go/cmd/example/main_test.go`（4 项）

| 测试函数 | 覆盖场景 |
| --- | --- |
| `TestConfigValidation_JWTSecretRequired` | `dev` / `test` / `prod` 环境下缺失或不足 32 字节 `JWT_SECRET` 时配置校验拒绝启动 |
| `TestEndToEndFlowWithRedisCache` | 完整 HTTP 闭环：`/healthz`、注册/重复注册 422/错密码 401/登录/刷新令牌、无令牌及 refresh 令牌访受保护接口 401、Item 创建/分页/`miniredis` 读旁路缓存写入与命中/跨用户 403/软删除与缓存失效/删除后 404、参数校验 422 与未知路由 404 信封 |
| `TestAppWithoutRedisWorks` | 未配置 `REDIS_URL` 时自动跳过缓存，鉴权与 Item 读写正常闭环 |
| `TestAppServerRunAndGracefulShutdown` | `app.srv.Run(ctx)` 监听随机端口、真实 HTTP `/healthz` 探活及取消 `ctx` 优雅停机返回 `nil` |
