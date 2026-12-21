# Go 核心规范

适用于团队内的 Go 服务、CLI 与基础库代码。Web 路由与 GORM 数据访问见 `dwy-gin`，分层结构见 `dwy-go-architecture`。

## 一、工具链与依赖管理

- 新项目基线使用 Go 1.27+，通过单一 `go.mod` + `go.sum` 锁定依赖版本；提交前执行 `go mod tidy` 和 `go vet ./...`。
- 优先使用 Go 标准库（`log/slog`、`errors`、`context`、`net/http`、`slices`、`maps`、`time`），避免仅为简单能力引入外部依赖。
- 格式化统一遵循 `gofmt`，不引入互相冲突的私有格式规则。

## 二、配置与环境变量

- 基础设施连接串（`DATABASE_URL`、`REDIS_URL`、外部 API 地址）、密钥（`JWT_SECRET`）、端口、超时、限流与业务可调参数一律走配置加载，禁止硬编码在代码中。
- 默认运行环境遵循安全默认（如 `ENVIRONMENT=prod`），仅在明确设为 `dev` 时开启开发诊断明细。
- `.env` 文件必须加入 `.gitignore`，仓库内仅提交使用占位符的 `.env.example`（如 `postgres://USER:PASSWORD@localhost:5432/DBNAME?sslmode=disable`）。

## 三、错误处理

- 错误必须显式处理或向上返回，禁止用 `_ = ...` 静默吞掉可能影响正确性的错误。
- 包装底层错误使用 `fmt.Errorf("...: %w", err)` 保留错误链；判断错误统一使用 `errors.Is` / `errors.As`，禁止按错误字符串匹配。
- 报错日志与响应不得包含数据库密码、Redis 凭据、JWT 原文、`.env` 密文或完整敏感请求体。
- 不在库代码中使用 `panic` 表达常规业务失败；进程退出集中由 `main()` 调用 `run() error` 后处理，确保 `defer Close()` 正常执行。

## 四、Context 与并发安全

- 凡涉及 IO（数据库、Redis、HTTP、RPC、文件/外部进程）的函数，第一参数必须为 `ctx context.Context`，不得将 `context.Context` 存入结构体字段。
- 启动每个 goroutine 前必须明确其退出条件（`ctx.Done()`、channel 关闭或信号通知）与错误回收方式，禁止不受控地 `go func()` 泄漏。
- 共享可变状态必须通过互斥锁、原子操作或明确的所有权通道保护；对外暴露的 slice/map/secret 入参在需要长期持有时做防御性拷贝。
- 导出的类型、函数与方法写清用途和调用约束（并发安全性、所有权、是否需要 `Close()`）；私有方法和自明语句不写废话注释。
