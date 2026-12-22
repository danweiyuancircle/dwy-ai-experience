# foundations/backend-go 测试用例清单

> 运行命令：`cd foundations/backend-go && go vet ./... && go test -race -v ./...`
>
> 当前覆盖 26 个 `eapi/*` 子包与 1 个 `cmd/example` 示例服务，共 28 个测试文件、187 个顶层 `Test*` 测试函数（含子测试共 469 项）。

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
| `TestConstructors` | `NotFound`、`Business`、`Unauthorized`、`Forbidden`、`Internal` 状态码、错误码与默认/自定义提示 |
| `TestValidationAndJSONSerialization` | `Validation` 构造 422 校验错误及 `Details` JSON 序列化，`nil` 字段切片归一化为 `{"errors":[]}` |
| `TestUnwrapErrorsIsAndAs` | 多层 `fmt.Errorf("%w")` 包装下的 `Unwrap`、标准库 `errors.Is` / `errors.As` 与 `errors.As` 辅助函数 |

## 4. `foundations/backend-go/eapi/response`

测试文件：`foundations/backend-go/eapi/response/response_test.go`（6 项）

| 测试函数 | 覆盖场景 |
| --- | --- |
| `TestConstants` | `CodeSuccess`、`DefaultMessage`、`DefaultPageSize`、`DefaultMaxPageSize` 常量核对 |
| `TestOKAndJSONEnvelope` | `OK` 信封四字段、Unix 秒时间戳范围及自定义/空 `message` 处理 |
| `TestPageAndNilSliceNormalization` | `Page` 对 `nil` 切片规范化为 JSON 空数组 `[]`，以及非空分页数据 |
| `TestErrorEnvelope` | `Error` 错误信封构造、时间戳及 JSON 序列化 |
| `TestPaginationBoundaries` | `NewPagination` 正常值、零值、负数、上限截断，`Offset()` 与 `Limit()` 计算 |
| `TestPaginationZeroStructDefenseAndJSONTags` | 零值与负值 `EPagination` 防御返回 0 及 JSON 字段名 |

## 5. `foundations/backend-go/eapi/database`

测试文件：`foundations/backend-go/eapi/database/database_test.go`（7 项）

| 测试函数 | 覆盖场景 |
| --- | --- |
| `TestOpen_EmptyDSN` | 空串及纯空白 DSN 拒绝打开 |
| `TestOpen_UnknownDriver` | 显式不支持的驱动名与无法识别的 DSN 返回错误 |
| `TestDetectDriver` | Postgres URL / KV DSN 与 SQLite 各类 DSN 自动识别与非法 DSN 拒绝 |
| `TestEDatabase_SQLiteMemory_CRUDSoftDeletePingClose` | SQLite 内存库 CRUD、`ETimestamps` 软删除、`Ping` 与 `Close` 生命周期 |
| `TestEDatabase_SQLiteMemory_ConcurrentQueriesNoTableLoss` | SQLite `:memory:` 自动单连接保护与 16 并发协程查询 |
| `TestEDatabase_PoolConfig` | 文件 SQLite 连接池参数配置与 `MaxIdleConns <= MaxOpenConns` 约束 |
| `TestEDatabase_SlogLoggerBridge` | 慢查询 `WARN`、跳过 `ErrRecordNotFound`、真实错误 `ERROR` 与参数过滤防泄露 |

## 6. `foundations/backend-go/eapi/cache`

测试文件：`foundations/backend-go/eapi/cache/cache_test.go`（6 项）

| 测试函数 | 覆盖场景 |
| --- | --- |
| `TestOpen_EmptyConfig` | `URL` 与 `Addr` 同时为空时报错 |
| `TestOpen_InvalidURL` | 非法 scheme / DB 索引 / 畸形 URL 报错且不泄露明文密码 |
| `TestOpen_UnreachableAddr` | 不可达地址启动探活失败报错 |
| `TestOpen_WithAddr_Miniredis` | 基于 `miniredis` 使用 `Addr` 打开、读写及 `Close` |
| `TestOpen_WithURL_Miniredis` | 基于 `miniredis` 验证 `URL` 鉴权、DB 索引与读写 |
| `TestOpen_URLOverridesNonZeroOptions` | 使用 `URL` 时显式非零连接池和超时覆盖解析结果 |

## 7. `foundations/backend-go/eapi/security`

### JWT 测试

测试文件：`foundations/backend-go/eapi/security/jwt_test.go`（11 项）

| 测试函数 | 覆盖场景 |
| --- | --- |
| `TestNewJWTManager_RejectsShortSecret` | 拒绝空密钥及不足 `MinJWTSecretLen`（32 字节）的密钥 |
| `TestNewJWTManager_Defaults` | 默认 `Issuer`、access TTL（`30m`）与 refresh TTL（`7d`） |
| `TestJWTManager_RejectsEmptySubject` | `SignAccess` / `SignRefresh` 拒绝空 `subject` |
| `TestJWTManager_SignAccessAndVerifyRoundTrip` | `SignAccess` 携带 `Extra` 往返校验 |
| `TestJWTManager_SignRefreshAndVerify` | `SignRefresh` 签发与校验 |
| `TestJWTManager_Verify_TokenTypeMismatch` | access 与 refresh 混用返回 `ErrTokenTypeMismatch` |
| `TestJWTManager_Verify_ExpiredToken` | 过期令牌返回 `ErrExpiredToken` |
| `TestJWTManager_Verify_SecurityAttacksAndInvalidTokens` | `alg: none`、HS384/RS256 算法混淆、篡改、缺 `exp`、错误 `iss` 拒绝 |
| `TestJWTManager_AudienceKeyIDAndRawClaims` | HS256 可选 `Audience`、`KeyID`、`SignWithClaims` 与 `VerifyRaw` |
| `TestECJWTManager_SignVerifyAndKeyRotation` | ES256（P-256）签发、多公钥 `kid` 轮换验签、拒绝非 ES256 及未知 `kid` |
| `TestParseECKeyPEM` | PKCS#8 / SEC1 EC 私钥与 PKIX 公钥 PEM 解析与非 P-256 拒绝 |

### 密码哈希测试

测试文件：`foundations/backend-go/eapi/security/password_test.go`（3 项）

| 测试函数 | 覆盖场景 |
| --- | --- |
| `TestHashAndVerifyPassword` | bcrypt 哈希、随机盐与正确/错误密码校验 |
| `TestHashPassword_BoundaryAndInvalidInputs` | 拒绝空密码、接受 72 字节、拒绝超 72 字节 ASCII 与多字节 UTF-8 |
| `TestVerifyPassword_InvalidInputs` | 空密码、空哈希与畸形哈希均返回 `false` |

## 8. `foundations/backend-go/eapi/server`

测试文件：`foundations/backend-go/eapi/server/server_test.go`（12 项）

| 测试函数 | 覆盖场景 |
| --- | --- |
| `TestHealthEndpoint` | 默认 `/healthz`、自定义路径与 `"-"` 禁用 |
| `TestRequestIDMiddleware` | 自动生成 UUID、透传合法 `X-Request-ID`、拒绝非法头重生成 |
| `TestWriteHelpers` | `WriteCreated` 201 信封与 `WritePage` 空数组归一化 |
| `TestHandleErrorsDevVsProd` | 各类 `EError` 与普通错误在 `prod` / `dev` 下的脱敏与日志 |
| `TestHandleDoesNotOverwriteWrittenResponse` | 已写响应时不重复覆盖 |
| `TestRecoveryMiddleware` | Panic 捕获、`prod` 脱敏与 `dev` 摘要 |
| `TestNoRouteAndNoMethod` | 404 `NOT_FOUND` 与 405 `HTTP_405` 信封 |
| `TestBindJSONAndBindQuery` | `BindJSON` / `BindQuery` 校验、嵌套 Tag、匿名嵌入、不泄露结构体名以及 `MaxBytesReader` 超限返回 `413 REQUEST_TOO_LARGE` |
| `TestCORSPreflight` | `OPTIONS` 预检与 `Allow-Origin` / `Allow-Credentials` |
| `TestAuthMiddleware` | 各类非法/过期/refresh Bearer 令牌拒绝 401 与有效 access 令牌注入 `EClaims` |
| `TestRunGracefulShutdown` | `Serve` 收到 `ctx` 取消后等待在途请求完成再退出 |
| `TestRunDirectWithRandomPort` | `Run` 绑定随机端口、真实 HTTP 探活与干净停机 |

## 9. `foundations/backend-go/eapi/dt`

测试文件：`foundations/backend-go/eapi/dt/dt_test.go`（3 项）

| 测试函数 | 覆盖场景 |
| --- | --- |
| `TestNowAndLocations` | `ShanghaiTZ`（`Asia/Shanghai` +08:00）与 `UTC` 时区加载及 `Now` / `UTCNow` |
| `TestNowStrAndToday` | `NowStr`、`Today`、`TodayStr` 格式化与零点边界 |
| `TestOffsetsAndTimestamp` | `Timestamp`、`After`、`Before`、`UTCAfter`、`UTCBefore` 偏移计算 |

## 10. `foundations/backend-go/eapi/periodic`

测试文件：`foundations/backend-go/eapi/periodic/periodic_test.go`（3 项）

| 测试函数 | 覆盖场景 |
| --- | --- |
| `TestRunInvalidIntervalNeverInvokesCallback` | `Interval <= 0` 返回 `ErrInvalidInterval` 且不触发回调 |
| `TestRunFixedDelayAndCancel` | `RunImmediately` 固定延迟串行执行与 `ctx` 取消退出 |
| `TestRunDelayedStartAndErrorPropagation` | 延迟首轮启动与回调错误即时中止透传 |

## 11. `foundations/backend-go/eapi/email`

测试文件：`foundations/backend-go/eapi/email/email_test.go`（2 项）

| 测试函数 | 覆盖场景 |
| --- | --- |
| `TestCanonicalizeAndFoldedAlias` | 大小写/空白归一化、Gmail/Googlemail 去点号去 `+` 折叠及 `IsFoldedAlias` 识别 |
| `TestIsCommonDomainAndRequire` | 33 常见域、`.edu`/`.edu.cn`、`ExtraAllow`、子域名拒绝、空本地部分与多 `@` 畸形邮箱拒绝、422 错误不回显用户输入 |

## 12. `foundations/backend-go/eapi/masking`

测试文件：`foundations/backend-go/eapi/masking/masking_test.go`（9 项）

| 测试函数 | 覆盖场景 |
| --- | --- |
| `TestMaskPhone` | 11 位手机号、带区号与异常长度原样返回 |
| `TestMaskEmail` | 常规/短本地部分邮箱脱敏与非法输入原样返回 |
| `TestMaskIDCard` | 18 位/15 位身份证脱敏与短串处理 |
| `TestMaskBankCard` | 银行卡号保留首尾脱敏 |
| `TestMaskName` | 2 字/3 字/多字中文与多字节 UTF-8 姓名码点切片 |
| `TestMaskAddress` | 地址前缀保留与后缀脱敏 |
| `TestMaskIP` | IPv4 / IPv6 脱敏与非法串处理 |
| `TestMaskLicensePlate` | 普通与新能源车牌号脱敏 |
| `TestMaskText` | 自由文本内手机号、身份证、邮箱批量替换脱敏 |

## 13. `foundations/backend-go/eapi/identity`

测试文件：`foundations/backend-go/eapi/identity/identity_test.go`（5 项）

| 测试函数 | 覆盖场景 |
| --- | --- |
| `TestEPrincipal_ValidateAndHasScope` | `app_id`、UUID 主体与 Scope 校验 |
| `TestEDenyIdentityVerifier` | 默认 fail-closed 拒绝并返回 `IDENTITY_NOT_CONFIGURED` |
| `TestNewMiddleware_ConstructorValidation` | `nil` verifier 防御与初始化参数检查 |
| `TestMiddleware_RejectsInvalidAndAcceptsValid` | 缺失/非 Bearer/校验失败返回统一 401 信封与合法请求注入 `EPrincipal` |
| `TestFromContext_Missing` | 未注入上下文时 `FromContext` 返回 `(zero, false)` |

## 14. `foundations/backend-go/eapi/device`

测试文件：`foundations/backend-go/eapi/device/device_test.go`（7 项）

| 测试函数 | 覆盖场景 |
| --- | --- |
| `TestCollect_ParameterValidation` | 空 salt / 非法参数校验 |
| `TestNormalizeMachineID` | 原始机器 ID 去空白、小写与连字符规范化 |
| `TestDeriveFingerprint_MatchesPythonContract` | HMAC-SHA256 派生输出与 `dwyeapi.device` 黄金向量逐字节一致 |
| `TestParsePlatformUUIDFromPlist` | macOS `ioreg` XML plist 解析 `IOPlatformUUID` |
| `TestReadLinuxMachineIDFromPaths` | Linux `/etc/machine-id` 读取、128B 上限与仅 `ENOENT` 回退 D-Bus 路径 |
| `TestFailedInfo_StatusClassification` | 采集失败时的状态码分类与错误元数据 |
| `TestCollect_HostPlatformSmoke` | 当前宿主机平台真实原生采集烟雾验证 |

## 15. `foundations/backend-go/eapi/migrations`

测试文件：`foundations/backend-go/eapi/migrations/migrations_test.go`（2 项）

| 测试函数 | 覆盖场景 |
| --- | --- |
| `TestNew_Validation` | 空 DB、空/非法方言、无效目录与自定义版本表校验 |
| `TestMigrator_FullLifecycleAndIdempotency` | SQLite 内存库 `Up` / 幂等重复 `Up` / `Version` / `Status` / `Down` / `UpTo` / `DownTo` 全生命周期 |

## 16. `foundations/backend-go/eapi/storage`

测试文件：`foundations/backend-go/eapi/storage/storage_test.go`（3 项）

| 测试函数 | 覆盖场景 |
| --- | --- |
| `TestES3ConfigValidate` | S3 配置必填项、URL、寻址风格与校验和模式边界检查 |
| `TestPresignDownload` | SigV4 `qid` 预签名路径/查询参数、SHA-256 摘要与 `ESignedLink.String()` 脱敏 |
| `TestS3StorageOperationsAndErrors` | `UploadFile` / `Stat` / 原子 `DownloadFile` 与失败清理临时文件、404/403 映射、`NoSuchBucket` 不误映射为 `ErrObjectNotFound`、`ListObjects` 翻页与 `ListObjectsIter` 提前终止 |

## 17. `foundations/backend-go/eapi/downloads`

测试文件：`foundations/backend-go/eapi/downloads/downloads_test.go`（7 项）

| 测试函数 | 覆盖场景 |
| --- | --- |
| `TestEDownloadConfigValidate` | 默认 `300s`/`300s`/`3600s` 与非法阈值校验 |
| `TestIssueReplayAndLateCharge` | 签发冻结同事务、重复回执幂等去重、释放后迟到流量触发 `ChargeExtra` |
| `TestSegmentedDownloadTriggersSettleWhenReachingFileSize` | 多段下载字节累计达 `file_size` 立即触发 `Settle` |
| `TestExpireSettlementGraceReleaseAndPartialSettle` | 宽限期到期按 `actual_bytes > 0` 分别走 `Settle` 与 `Release` |
| `TestLogFailureDoesNotPrematurelyRelease` | 访问日志读取异常时不提前释放配额冻结 |
| `TestRunPeriodicAndSanitizedErrorLogging` | `Run` 周期对账调度与日志仅记录错误类型名脱敏 |
| `TestIssueAndEventEdgeCases` | 空文件、不匹配请求、跨桶事件与鉴权拒绝边界 |

## 18. `foundations/backend-go/eapi/apikey`

测试文件：`foundations/backend-go/eapi/apikey/apikey_test.go`（7 项）

| 测试函数 | 覆盖场景 |
| --- | --- |
| `TestConfigValidate` | 配置默认值、`MaxBodyBytes` 与非法参数校验 |
| `TestSigningPureFunctions` | HMAC-SHA256 canonical 串、签名与时间戳窗口校验 |
| `TestIPInWhitelist` | 单 IP、CIDR、IPv4-mapped IPv6（`::ffff:192.0.2.10`）`.Unmap()` 匹配与空/非法 IP 保守拒绝 |
| `TestServiceLifecycle` | Key 创建、明文 secret 仅一次展示、轮换/重置、吊销禁止 reset |
| `TestKeyRoutes` | Gin 管理路由 CRUD 与统一信封 |
| `TestSDKAuthMiddleware` | 完整签名鉴权、Nonce 防重放、每日限流 429 与 IP 白名单拒绝 |
| `TestSDKAuthBodyReadOrderAndSizeLimit` | 无效 Key / IP 拒绝 / 超窗时间戳均不读请求体，超 `MaxBodyBytes` 返回 `413 REQUEST_TOO_LARGE` |

## 19. `foundations/backend-go/eapi/announcements`

测试文件：`foundations/backend-go/eapi/announcements/announcements_test.go`（6 项）

| 测试函数 | 覆盖场景 |
| --- | --- |
| `TestConfigValidate` | 公告配置默认值与参数校验 |
| `TestListActiveWindowAndPriority` | `[published_at, expired_at)` 生效窗口、自定义级别优先级与 `published_at DESC` 排序 |
| `TestServiceValidationAndCRUD` | 参数校验、`bool` 零值 `false` 持久化、创建/更新/删除生命周期 |
| `TestRoutesPublicAndAdmin` | 公开生效列表与管理端 CRUD Gin 路由 |
| `TestTimezoneNormalizationUTCAndShanghai` | UTC RFC3339 与 `+08:00` 混合公告在 SQLite 下准确命中与排序 |
| `TestListAllHugePageOverflowProtection` | 超大 `page`（`math.MaxInt / 2`）偏移量防溢出返回空列表不报 500 |

## 20. `foundations/backend-go/eapi/systemconfig`

测试文件：`foundations/backend-go/eapi/systemconfig/systemconfig_test.go`（9 项）

| 测试函数 | 覆盖场景 |
| --- | --- |
| `TestConfigValidate` | 配置中心初始化参数校验 |
| `TestFormatConfigDisplay` | 脱敏/展示值格式化 |
| `TestValidateItemValue` | 各标量与 JSON 类型严格校验 |
| `TestConfigCacheGetWriteInvalidate` | Redis 缓存读旁路、写穿与失效 |
| `TestServiceGroupsAndPatchAtomicity` | 整组 PATCH 行级/组级校验与事务原子回滚 |
| `TestAdminRoutes` | 管理端分组读取与 PATCH Gin 路由 |
| `TestFloatValueCacheRoundTripAndNoSecondDBQuery` | `ValueTypeFloat` 整值（如 `1`）缓存往返保持 `float64` 且二次不查 DB |
| `TestCorruptedCacheSelfHealsWithCAS` | 损坏缓存经 Lua CAS 自愈且不覆盖并发 PATCH 新值 |
| `TestServiceConcurrencyRegisterFetchAndPatch` | 并发 `RegisterGroup` / `FetchGroups` / `PatchGroupValues` 竞态安全与 DB/Redis 一致 |

## 21. `foundations/backend-go/eapi/tasks`

测试文件：`foundations/backend-go/eapi/tasks/tasks_test.go`（13 项）

| 测试函数 | 覆盖场景 |
| --- | --- |
| `TestRegistryOperations` | 任务类型注册、查询与重复注册保护 |
| `TestCreateExecuteProgressAndLogs` | 创建任务、执行、进度 0..100 裁剪、日志与结果落库 |
| `TestCreateValidation` | 未知任务类型 `INVALID_TASK_TYPE` 等校验 |
| `TestCancelAndRetryLifecycle` | 取消 `pending` 任务前置拦截不调 `handler`、终态拒绝取消、`Retry` 重试生命周期 |
| `TestRecoverPendingAndWorkerMux` | `RecoverPending` 与 `ETaskWorker` 路由分发 |
| `TestTasksHTTPHandlers` | Gin `/tasks` 创建、详情、分页列表、取消与重试路由 |
| `TestExecuteTaskDeduplicationAndConcurrency` | 重复与并发 `ExecuteTask` 原子抢占保证 `handler` 仅执行一次且终态不被覆写 |
| `TestCreateAndRetryEnqueueFailureMarksFailed` | `Create` / `Retry` 入队失败回写 `failed` 不残留孤儿 `pending` |
| `TestConcurrentRetryOnlyOneSucceeds` | 10 并发 `Retry` 仅 1 次成功、其余返回 `422 TASK_NOT_RETRYABLE` |
| `TestConcurrentLogsAtomicAppend` | 单任务内 20 并发 `tc.Log` 原子 SQL 追加零丢行 |
| `TestAsynqWorkerFailureAndRetryEndToEnd` | 真实 `ETaskWorker` + 阻塞 `ErrorHandler` 端到端验证：失败经 `asynq.RevokeTask` 不归档（`Active==0 && Archived==0`），`ErrorHandler` 窗口内立即 `Retry` 不丢单并二次执行成功 |
| `TestAsynqWorkerCrashRecoverPendingEndToEnd` | 模拟 Worker 崩溃残留 Redis `active` + DB `running` 后新 Worker `RecoverPending` 重入队消费成功，且旧僵尸协程退出不覆写 `success` 终态 |
| `TestAsynqWorkerTimeoutAndRetryEndToEnd` | `asynq.Timeout` 超时后使用独立持久化上下文落库 `failed`，立即 `Retry` 不被归档记录阻塞并成功完成 |

## 22. `foundations/backend-go/eapi/emailprovider`

测试文件：`foundations/backend-go/eapi/emailprovider/emailprovider_test.go`（7 项）

| 测试函数 | 覆盖场景 |
| --- | --- |
| `TestResendSendVerifyLockAndUnlock` | Resend 发码、Redis 核销、错误达上限 `CODE_LOCKED` 与重发解锁 |
| `TestVerifyCodeConcurrencyOnlyOneSucceeds` | 并发 `VerifyCode` 基于 Redis `Watch` + `TxPipelined` 仅 1 次成功 |
| `TestDomainRejectionAndUpstreamFailureNoRedisWrite` | 非白名单邮箱拒绝、上游发信失败不写 Redis |
| `TestProviderRegistry` | `RegisterProvider` / `NewEmailProvider` 工厂注册表 |
| `TestVerifyCodeExpiredKeyAttemptsThreshold` | 自然过期下 `attempts < maxAttempts` 返回 `(false, nil)`、达上限返回 `422 CODE_LOCKED` |
| `TestRenderCodeHTMLRejectsUnsafeBrandURL` | `javascript:` / `data:` 等非 `http`/`https` `BrandURL` 不渲染 `<a>` 标签 |
| `TestResendFromHeaderEncodingAndHeaderInjectionRejection` | 特殊字符 `BrandName` RFC 5322 `From` 转义与 `\r`/`\n` 头注入拒绝 |

## 23. `foundations/backend-go/eapi/notify`

测试文件：`foundations/backend-go/eapi/notify/notify_test.go`（7 项）

| 测试函数 | 覆盖场景 |
| --- | --- |
| `TestAppearanceAndFieldsValidationAndRender` | 8 字段展示规则、控制字符过滤与 UTF-8 字节预算截断 `[已省略]` |
| `TestNotifierDiscordWeComAndRedirectRejection` | Discord（禁提及/`flags\|=4`/`?wait=true`）、WeCom（`errcode==0`）与禁止 3xx 重定向 |
| `TestRelayMemoryReceiptStoreAndRetryOnlyFailedTarget` | 内存回执去重与多目标仅重试失败目标 |
| `TestGORMDeliveryQueueLifecycleAndFingerprintGuard` | 幂等入队、租约领取、事务外发送、目标 URL SHA-256 指纹防错群与退避至 `dead` |
| `TestResendWebhookVerificationAndRouting` | Svix HMAC-SHA256 多签名、时间窗与 64KiB 请求体限制 |
| `TestWechatPayWebhookVerificationAndRouting` | 微信支付 V3 签名头必填校验、拒 `WECHATPAY/SIGNTEST/` 与业务去重键 |
| `TestAppleASCAndV2Webhooks` | Apple ASC HMAC-SHA256 验签与 Apple V2 `ES256`、`x5c` 链长/非 CA/双官方 OID（`1.2.840.113635.100.6.11.1`、`1.2.840.113635.100.6.2.1`）校验 |

## 24. `foundations/backend-go/eapi/auth`

测试文件：`foundations/backend-go/eapi/auth/auth_test.go`（8 项）

| 测试函数 | 覆盖场景 |
| --- | --- |
| `TestMigrations_GooseAndAutoMigrate` | 13 张表 `AutoMigrate` 与 goose `Migrate`（独立版本表 `goose_db_version_auth`） |
| `TestJWTSessionBackend_IssueVerifyRotateAndReplayRevokesFamily` | Access JWT 验签回查、Refresh Token CAS 轮换与历史重放触发全家族撤销 |
| `TestOIDCVerifiers_GoogleAndApple` | Google `azp`/`email_verified` 与 Apple `nonce` 常量时间校验 |
| `TestAppleAuthService_ChallengeLoginNotificationAndRevocation` | ES256 `client_secret`、一次性 nonce、AES-256-GCM 授权落库、退避撤销队列与 S2S 去重 |
| `TestAuthRuntime_FullLifecycleAndRoutes` | 邮箱验证码/用户名/OIDC 注册登录绑定、防解绑最后方式、`authentication_proofs`、Gin 路由与超限请求体返回 413 |
| `TestOIDC_UnknownKIDOnlyRefreshWithCooldownAndNoLockIO` | 仅未知 `kid` 触发受冷却保护的锁外 JWKS 刷新，畸形/过期 token 零额外外部请求 |
| `TestAppleUpstream_VerifyNotificationRejectsStaleAndFutureTimestamps` | Apple S2S 通知拒绝超过 7 天或超前未来 > 5 分钟的 `iat`/`event_time` |
| `TestRuntime_ConcurrentCodeAttemptsAndRateLimitErrorCodes` | 10 协程并发猜码不突破 `MaxAttempts`、`OnConflict` 限流与 `AUTH_RATE_LIMITED` / `EMAIL_RATE_LIMITED` 区分 |

## 25. `foundations/backend-go/eapi/auth/admin`

测试文件：`foundations/backend-go/eapi/auth/admin/admin_test.go`（5 项）

| 测试函数 | 覆盖场景 |
| --- | --- |
| `TestAdminAuth_UnconfiguredFailClosed` | 未配置凭据时 fail-closed 返回 `503 ADMIN_NOT_CONFIGURED` |
| `TestAdminAuth_BcryptAndPlaintextLoginRateLimitAndExpiry` | bcrypt 与明文派生 PBKDF2 登录、IP 限流、过期与改密全量撤销会话 |
| `TestAdminAuth_RoutesCSRFAndConcurrency` | 登录/登出/受保护路由、同源 CSRF 与并发会话访问 |
| `TestAdminAuth_SameOriginCSRFHardening` | 拒绝 `Origin: null`、非法/缺失来源、跨站以及 `http` 访问 `CookieSecure` 接口 |
| `TestAdminAuth_UnlockDuringSlowHashAndBoundedRateLimitBuckets` | 慢哈希锁外执行不阻塞并发 `VerifySession`，注入超 4096 IP 后限流桶维持有界 |

## 26. `foundations/backend-go/eapi/payment`

测试文件：`foundations/backend-go/eapi/payment/payment_test.go`（15 项）

| 测试函数 | 覆盖场景 |
| --- | --- |
| `TestPaymentMigrations_GooseAndAutoMigrate` | SQLite/PostgreSQL goose 迁移（`goose_db_version_payment`）与 `AutoMigrate` |
| `TestUnconfiguredGateway_FailClosed` | 未配置网关默认 fail-closed 返回 `503 PAYMENT_NOT_CONFIGURED` |
| `TestPaymentService_IdempotencyNotifyAmountSyncCloseAndRefunds` | 幂等下单、回调金额核对、对账同步、关单与退款全流程 |
| `TestWechatPayGateway_ProtocolSignVerifyDecryptAndSignTestGuard` | 微信 V3 签名/验签/AES-256-GCM 解密与 `WECHATPAY/SIGNTEST/` 探针拒绝 |
| `TestAlipayGateway_ProtocolPrecreateAndNotifyVerification` | 支付宝当面付 RSA2 预下单与异步回调验签 |
| `TestRefundErrorClassification_UncertainKeepsPendingAndDefiniteRejectRollsBack` | 退款超时/5xx 保留 `pending` 与预占待回调收敛；明确 400 业务拒绝立即回滚额度 |
| `TestAlipayRefundErrorClassification_SubCodeVsSystemError` | 支付宝系统错误与明确业务 `sub_code` 分类 |
| `TestConcurrentRefund_FileSQLiteMultiConnPreventsOverRefund` | 文件型 SQLite 多连接 10 并发退款防超退（原子 CAS） |
| `TestConcurrentRefundFailedNotify_PreventsDoubleRollback` | 并发重复失败退款回调防重复回滚额度（`RowsAffected == 1`） |
| `TestPaymentSQLMigration_RefundedCheckConstraint` | SQL `CHECK (refunded_fen >= 0 AND refunded_fen <= amount_fen)` 约束生效 |
| `TestHandleRefundNotify_ValidatesChannelOrderNoAndAmount` | 退款回调事务内强校验渠道、`OrderNo` 与退款金额 |
| `TestWechatPayNotify_StrictIdentityCurrencyAndNonceLengthGuard` | 微信回调严检 `appid`/`mchid`/`CNY` 及非 12 字节 GCM nonce 不 panic |
| `TestParseYuanToFen_ExactDecimalAndRejectsInvalid` | 支付宝纯十进制元转分解析与科学计数法/3 位小数/负数/溢出拒绝 |
| `TestPaymentMigrate_RejectsEmptyDriverAndNoGooseStatementBlock` | 拒绝空 `driver` 且两份 SQL 迁移不含 `StatementBegin`/`StatementEnd` |
| `TestCreatePayment_ConcurrentSameIdempotencyKeyNeverReturnsEmptyCodeURL` | 并发同幂等键下单不返回空 `CodeURL` 半成品订单 |

## 27. `foundations/backend-go/cmd/example`

测试文件：`foundations/backend-go/cmd/example/main_test.go`（4 项）

| 测试函数 | 覆盖场景 |
| --- | --- |
| `TestConfigValidation_JWTSecretRequired` | `dev` / `test` / `prod` 环境下缺失或不足 32 字节 `JWT_SECRET` 时拒绝启动 |
| `TestEndToEndFlowWithRedisCache` | 完整 HTTP 闭环：`/healthz`、注册/登录/刷新、鉴权、Item CRUD、`miniredis` 旁路缓存、跨用户 403、软删除与 422/404 信封 |
| `TestAppWithoutRedisWorks` | 未配置 `REDIS_URL` 时自动跳过缓存并正常闭环 |
| `TestAppServerRunAndGracefulShutdown` | 随机端口监听、真实 HTTP `/healthz` 探活及取消 `ctx` 优雅停机 |
