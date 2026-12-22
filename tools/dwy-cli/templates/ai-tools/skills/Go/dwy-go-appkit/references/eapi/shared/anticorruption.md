# 防腐层（已接入 foundations/backend-go）

业务项目接入 `foundations/backend-go` 后，实际版本已提供的公开能力必须直接复用，禁止在业务代码中绕过基础库重造轮子或直调底层裸 API：

| 禁止做法 | 统一改用 |
| --- | --- |
| 手写 `c.JSON(200, gin.H{"code": ..., "data": ...})` 拼装响应信封 | `server.WriteOK` / `server.WriteCreated` / `server.WritePage` / `server.WriteError` |
| 手写 `c.ShouldBindJSON` 并自己格式化字段报错 | `server.BindJSON[T](c)` / `server.BindQuery[T](c)` |
| 手写分页边界计算（`offset := (page - 1) * pageSize`） | `response.NewPagination(page, pageSize, maxPageSize)` + `pg.Offset()` / `pg.Limit()` |
| 直接 `c.AbortWithStatusJSON(404, ...)` 返回业务错误 | Handler 经 `srv.Handle(...)` 返回 `eapi/errors.NotFound` / `Business` / `Forbidden` / `Unauthorized` / `Validation` |
| 业务里散落 `os.Getenv` 或手写 `.env` 解析 | 结构体嵌入 `config.EBaseConfig` + `config.Load[T]` |
| 使用 `log.Printf` / `fmt.Println` 输出运行日志 | 注入 `appLog.Slog()`（`*slog.Logger`）输出结构化日志 |
| 自己调 `gorm.Open` 配连接池或自定义 GORM 日志 | `database.Open(database.EDBConfig{...})` 后通过 `db.DB()` 操作 GORM |
| 自己调 `redis.NewClient` 跳过启动探活与脱敏 | `cache.Open(ctx, cache.ECacheConfig{...})` 后通过 `rdb.Client()` 操作 Redis |
| 业务中直接导入 `golang-jwt/jwt` 或 `x/crypto/bcrypt` 手写签发/验签/密码校验 | `security.NewJWTManager`、`security.NewECJWTManager`、`security.HashPassword`、`security.VerifyPassword`、`server.AuthMiddleware` |
| 自己拼装 `gin.Default()` 并手写 RequestID / Recovery / CORS / 优雅停机 | `server.New(server.EServerOptions{...})` + `srv.RunWithSignals()` |
| 业务中手写上海时区加载、手机号/身份证/邮箱脱敏或常用邮箱域名白名单 | `eapi/dt`、`eapi/masking`、`eapi/email` |
| 业务中直接拼 S3 SDK 下载/预签名、手写 goose Provider 或重复造设备指纹采集 | `eapi/storage`、`eapi/downloads`、`eapi/migrations`、`eapi/device` |
| 业务中重造异步任务状态机、Resend 验证码核销、Discord/WeCom 通知、Webhook 验签或 API Key/公告/配置中心 | `eapi/tasks`、`eapi/emailprovider`、`eapi/notify`、`eapi/apikey`、`eapi/announcements`、`eapi/systemconfig` |
| 业务中手写会话轮换/OIDC/Apple Sign-In、管理员 Cookie CSRF 认证或微信 V3/支付宝下单退款状态机 | `eapi/auth`、`eapi/auth/admin`、`eapi/payment` |

若确认当前版本的公开接口确实无法满足业务需求，先核对最新稳定版本是否已支持；确属能力缺口时记录依据，优先基于已有接口组合，不在项目内复制整套基础能力。
