# Go + Gin 后台基础库（`foundations/backend-go`）设计规格

- 日期：2026-12-21
- 工作区：`foundations/backend-go`
- Module 路径：`github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go`
- 发版策略：单 Go Module、单版本（Tag：`foundations/backend-go/vMAJOR.MINOR.PATCH`）、按职责分包、统一回归测试（`go test -race ./...`）

## 1. 目标与边界

为高并发、多核并行与轻量容器化部署场景提供可复用的 Go + Gin 基础设施底座，对标 `dwyeapi` 的统一 API 契约与安全默认行为，供各业务服务按需 import。

### v0.1 范围
- `eapi/config`：环境判定（默认 `prod`）与结构体 Tag 环境变量加载（支持可选 `.env` 文件）。
- `eapi/logger`：基于标准库 `log/slog` 的结构化日志，开发态文本、生产态 JSON，支持 `lumberjack` 按大小/天数轮转。
- `eapi/errors`：统一业务错误类型 `EError` 与标准错误码，Service 层不感知 HTTP。
- `eapi/response`：统一 API 响应信封 `EResponse[T]` 与分页 `EPageData[T]` / `EPagination`，直接兼容前端 `@dwydev/eui/kit` 的 `unwrapPlugin`。
- `eapi/database`：基于 GORM 的 `EDatabase` 连接管理（PostgreSQL + 纯 Go SQLite 驱动）、基础时间戳模型 `ETimestamps` 与健康检查/关闭。
- `eapi/cache`：基于 `go-redis/v9` 的 `ECache` 客户端管理、健康探活与统一关闭。
- `eapi/security`：无状态 JWT 工具 `EJWTManager`（HS256，支持 access/refresh token 与自定义 claims）与 bcrypt 密码哈希。
- `eapi/server`：Gin 启动器 `EServer`，内置 RequestID、结构化请求日志、Panic 恢复、CORS、统一错误映射、`GET /healthz`、JWT 鉴权中间件与 `SIGINT/SIGTERM` 优雅停机。
- `cmd/example`：串联全部核心子包的最小可运行示例服务与集成测试。

### 非目标（留待二期子包）
- 完整账号/后台 Auth（`eapi/auth`）、支付（`eapi/payment`）、异步任务队列（`eapi/tasks`）、对象存储（`eapi/storage`）、通知（`eapi/notify`）。

## 2. 包间依赖与命名约束

- 所有自有封装公开类型使用 `E` + PascalCase（如 `EConfig`、`ELogger`、`EError`、`EResponse`、`EServer`、`EDatabase`、`ECache`、`EJWTManager`）。
- 不为底层库写冗余透传壳：直接暴露 `EServer.Engine() *gin.Engine`、`EDatabase.DB() *gorm.DB`、`ECache.Client() *redis.Client`。
- 严格单向无环依赖：
  - 独立核心：`eapi/config`、`eapi/errors`、`eapi/response`、`eapi/security`、`eapi/database`、`eapi/cache`
  - `eapi/logger` 仅依赖 `eapi/config`
  - `eapi/server` 依赖 `eapi/config`、`eapi/logger`、`eapi/errors`、`eapi/response`、`eapi/security`

## 3. 各子包公开接口契约

### 3.1 `eapi/config`
```go
const (
    EnvDev  = "dev"
    EnvTest = "test"
    EnvProd = "prod"
)

type EBaseConfig struct {
    Environment string `env:"ENVIRONMENT" envDefault:"prod"`
    AppName     string `env:"APP_NAME" envDefault:"dwy-service"`
    Host        string `env:"HOST" envDefault:"0.0.0.0"`
    Port        int    `env:"PORT" envDefault:"8080"`
    LogLevel    string `env:"LOG_LEVEL" envDefault:"info"`
    LogFile     string `env:"LOG_FILE" envDefault:""`
    DatabaseURL string `env:"DATABASE_URL" envDefault:""`
    RedisURL    string `env:"REDIS_URL" envDefault:""`
    JWTSecret   string `env:"JWT_SECRET" envDefault:""`
}

func Load[T any](opts ...LoadOption) (T, error)
func WithEnvFile(path string) LoadOption        // 文件不存在时忽略，解析错误返回 error
func WithEnvMap(m map[string]string) LoadOption // 测试或自定义覆盖使用
func (c EBaseConfig) IsDev() bool
func (c EBaseConfig) IsProd() bool
func (c EBaseConfig) Addr() string              // "host:port"
```
- 合法环境归一化：小写化并去除首尾空格；空值或非法值返回校验错误（`Load` 时通过可校验接口或内置校验拒绝未知 `ENVIRONMENT`；`IsDev()` 仅在 `"dev"` 返回 true，`IsProd()` 在非 `"dev"` 且非 `"test"` 或为 `"prod"` 时返回 true，确保安全默认）。
- `.env` 加载仅填充当前进程尚未设置的环境变量（已有 OS 环境变量优先），不覆盖调用方注入值。

### 3.2 `eapi/logger`
```go
type ELogOptions struct {
    Environment string // "dev" -> TextHandler, 其他 -> JSONHandler
    Level       string // debug | info | warn | error（默认 info）
    FilePath    string // 为空仅输出到 stdout；非空同时写入轮转文件
    MaxSizeMB   int    // 默认 100
    MaxBackups  int    // 默认 7
    MaxAgeDays  int    // 默认 30
    Compress    bool   // 默认 true
    Output      io.Writer // 可选，主要供测试注入（为空默认 os.Stdout）
}

type ELogger struct { ... }
func New(opts ELogOptions) (*ELogger, error)
func (l *ELogger) Slog() *slog.Logger
func (l *ELogger) Close() error // 关闭轮转文件句柄（若启用）
func ParseLevel(level string) (slog.Level, error)
```

### 3.3 `eapi/errors`
```go
const (
    CodeUnknown        = "UNKNOWN_ERROR"
    CodeNotFound       = "NOT_FOUND"
    CodeBusiness       = "BUSINESS_ERROR"
    CodeValidation     = "VALIDATION_ERROR"
    CodeAuthFailed     = "AUTHENTICATION_FAILED"
    CodePermission     = "PERMISSION_DENIED"
    CodeInternal       = "INTERNAL_ERROR"
)

type EFieldError struct {
    Field   string `json:"field"`
    Message string `json:"message"`
}

type EError struct {
    HTTPStatus int
    Code       string
    Message    string
    Details    any
    Err        error // 内部根因，不直接序列化到客户端
}

func (e *EError) Error() string
func (e *EError) Unwrap() error
func New(httpStatus int, code, message string) *EError
func NotFound(resource string) *EError                 // 404, NOT_FOUND, "<resource>不存在"
func Business(code, message string) *EError            // 422, code (空则 BUSINESS_ERROR)
func Validation(fields []EFieldError) *EError          // 422, VALIDATION_ERROR, "请求参数校验失败", Details: map[string]any{"errors": fields}
func Unauthorized(message string) *EError              // 401, AUTHENTICATION_FAILED（空则 "认证失败"）
func Forbidden(message string) *EError                 // 403, PERMISSION_DENIED（空则 "权限不足"）
func Internal(err error) *EError                       // 500, INTERNAL_ERROR, "服务器内部错误"
```

### 3.4 `eapi/response`
```go
const CodeSuccess = "SUCCESS"

type EPageData[T any] struct {
    Items    []T   `json:"items"`
    Total    int64 `json:"total"`
    Page     int   `json:"page"`
    PageSize int   `json:"page_size"`
}

type EResponse[T any] struct {
    Code      string `json:"code"`
    Message   string `json:"message"`
    Data      T      `json:"data"`
    Timestamp int64  `json:"timestamp"`
}

type EPagination struct {
    Page     int
    PageSize int
}

func OK[T any](data T, message ...string) EResponse[T]
func Page[T any](items []T, total int64, page, pageSize int, message ...string) EResponse[EPageData[T]]
func Error(code, message string, data any) EResponse[any]
func NewPagination(page, pageSize, maxPageSize int) EPagination // page<1 -> 1; pageSize<1 -> 20; >max -> max (默认 max=100)
func (p EPagination) Offset() int
func (p EPagination) Limit() int
```
- `Page` 若 `items == nil`，规范化为空切片 `[]T{}`，确保 JSON 序列化为 `[]` 而非 `null`。

### 3.5 `eapi/database`
```go
type EDBConfig struct {
    Driver          string        // "postgres" | "sqlite"（为空时按 DSN 自动识别）
    DSN             string        // postgres://... 或 sqlite 路径 / ":memory:"
    MaxOpenConns    int           // 默认 25
    MaxIdleConns    int           // 默认 10
    ConnMaxLifetime time.Duration // 默认 30m
    SlowThreshold   time.Duration // 默认 200ms
    Logger          *slog.Logger  // 可选
}

type ETimestamps struct {
    CreatedAt time.Time      `gorm:"not null" json:"created_at"`
    UpdatedAt time.Time      `gorm:"not null" json:"updated_at"`
    DeletedAt gorm.DeletedAt `gorm:"index" json:"-"`
}

type EDatabase struct { ... }
func Open(cfg EDBConfig) (*EDatabase, error)
func (d *EDatabase) DB() *gorm.DB
func (d *EDatabase) Ping(ctx context.Context) error
func (d *EDatabase) Close() error
```

### 3.6 `eapi/cache`
```go
type ECacheConfig struct {
    URL          string        // redis://[:password]@host:port/db（必填，或 Addr 非空）
    Addr         string
    Password     string
    DB           int
    PoolSize     int           // 默认 20
    DialTimeout  time.Duration // 默认 5s
    ReadTimeout  time.Duration // 默认 3s
    WriteTimeout time.Duration // 默认 3s
}

type ECache struct { ... }
func Open(ctx context.Context, cfg ECacheConfig) (*ECache, error) // 打开并执行 Ping 验证可达
func (c *ECache) Client() *redis.Client
func (c *ECache) Ping(ctx context.Context) error
func (c *ECache) Close() error
```

### 3.7 `eapi/security`
```go
type EClaims struct {
    Subject   string         `json:"sub"`
    TokenType string         `json:"type"` // "access" | "refresh"
    Extra     map[string]any `json:"extra,omitempty"`
    jwt.RegisteredClaims
}

type EJWTConfig struct {
    Secret          string        // 必填，长度 >= 32 字节
    Issuer          string        // 默认 "dwyeapi"
    AccessTokenTTL  time.Duration // 默认 30m
    RefreshTokenTTL time.Duration // 默认 7d
}

type EJWTManager struct { ... }
func NewJWTManager(cfg EJWTConfig) (*EJWTManager, error)
func (m *EJWTManager) SignAccess(subject string, extra map[string]any) (string, error)
func (m *EJWTManager) SignRefresh(subject string) (string, error)
func (m *EJWTManager) Verify(tokenStr string, expectedType ...string) (*EClaims, error)

func HashPassword(password string) (string, error)
func VerifyPassword(password, hash string) bool
```
- `Verify` 严格限定算法为 `HS256`（防 `alg: none` / 算法混淆攻击）；`expectedType` 传入时校验 `TokenType` 匹配。
- `HashPassword` 拒绝空密码和超过 bcrypt 72 字节上限的密码（返回明确错误，避免静默截断）。

### 3.8 `eapi/server`
```go
type EServerOptions struct {
    Environment     string
    Addr            string        // 默认 "0.0.0.0:8080"
    Logger          *slog.Logger  // 为空则使用 slog.Default()
    ReadTimeout     time.Duration // 默认 15s
    WriteTimeout    time.Duration // 默认 30s
    IdleTimeout     time.Duration // 默认 60s
    ShutdownTimeout time.Duration // 默认 10s
    CORS            *ECORSOptions // 非 nil 时启用 CORS
    HealthPath      string        // 默认 "/healthz"；传 "-" 禁用默认路由
}

type EHandlerFunc func(c *gin.Context) error

type EServer struct { ... }
func New(opts EServerOptions) *EServer
func (s *EServer) Engine() *gin.Engine
func (s *EServer) Handle(fn EHandlerFunc) gin.HandlerFunc
func (s *EServer) Run(ctx context.Context) error // 监听并在 ctx 取消时优雅停机
func (s *EServer) RunWithSignals() error         // 自动监听 SIGINT/SIGTERM

// 响应与辅助函数
func WriteOK[T any](c *gin.Context, data T, message ...string)
func WriteCreated[T any](c *gin.Context, data T, message ...string)
func WritePage[T any](c *gin.Context, items []T, total int64, page, pageSize int, message ...string)
func WriteError(c *gin.Context, err error, isDev bool)
func BindJSON[T any](c *gin.Context) (T, error)  // 校验失败自动转 *eapierrors.EError (422 VALIDATION_ERROR)
func BindQuery[T any](c *gin.Context) (T, error)
func RequestID(c *gin.Context) string

// 中间件
func AuthMiddleware(jwtMgr *security.EJWTManager) gin.HandlerFunc // 提取 Authorization: Bearer <token> 验证 access token
func ClaimsFromContext(c *gin.Context) (*security.EClaims, bool)
```
- 非 `dev` 环境自动将 Gin 切为 `gin.ReleaseMode`。
- 默认中间件链顺序：`RequestID` → `RequestLogger`（记录 method/path/status/latency/request_id/client_ip）→ `Recovery`（panic 捕获并打栈日志，返回统一 500 `EResponse`，生产脱敏、开发附带异常文本，并放行 `http.ErrAbortHandler`）→ 可选 `CORS`。
- 默认 `NoRoute`（404 `NOT_FOUND`）与 `NoMethod`（405 `HTTP_405`）统一走 `EResponse` 信封，杜绝 Gin 默认纯文本响应绕过信封。
- `GET /healthz` 只做存活探针，返回 HTTP 200 及 `EResponse` 信封 `{status: "ok"}`，不探 DB/Redis 依赖。

## 4. 锁定依赖版本（均满足 >= 7 天正式版）

- `github.com/gin-gonic/gin v1.12.0` (MIT)
- `github.com/gin-contrib/cors v1.7.11` (MIT)
- `github.com/go-playground/validator/v10 v10.30.3` (MIT)
- `github.com/caarlos0/env/v11 v11.4.2` (MIT)
- `gopkg.in/natefinch/lumberjack.v2 v2.2.1` (MIT)
- `gorm.io/gorm v1.31.2` (MIT)
- `gorm.io/driver/postgres v1.6.3` (MIT)
- `github.com/glebarez/sqlite v1.11.0` (MIT)
- `github.com/redis/go-redis/v9 v9.24.1` (BSD-2-Clause)
- `github.com/golang-jwt/jwt/v5 v5.4.0` (MIT)
- `golang.org/x/crypto v0.61.0` (BSD-3-Clause)
- `github.com/google/uuid v1.6.0` (BSD-3-Clause)
- `github.com/alicebob/miniredis/v2 v2.41.0` (MIT, 仅测试)

## 5. 验证与交付标准

- 每个子包提供完整行为单测（含正常路径、边界与失败路径）。
- `go vet ./...` 零警告，`go test -race -v ./...` 全部通过。
- `cmd/example` 编译通过并在本机真实启动验证 `/healthz`、登录签发 JWT、鉴权保护接口、分页 CRUD、参数校验 422 信封、404 信封、优雅停机退出码 0。
- 由未参与实现的只读审查子代理完成独立审查并修复已确认缺陷。
