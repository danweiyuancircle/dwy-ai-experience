# Go 常见踩坑清单

| 场景 | 常见错误 | 正确做法 |
| --- | --- | --- |
| bcrypt 密码校验 | 仅在 `HashPassword` 限制 72 字节，校验时直接调 `CompareHashAndPassword` 导致 >72 字节同前缀密码绕过 | 哈希与校验双端都拒绝超 72 字节输入（直接使用 `eapi/security` 已内置该防护） |
| SQLite `:memory:` 连接池 | 沿用默认多连接或 `ConnMaxLifetime`，导致请求落到空库或连接过期回收后整库清空 | 内存库必须固定 `MaxOpenConns=1`、`MaxIdleConns=1`、`ConnMaxLifetime=0`、`ConnMaxIdleTime=0`（`eapi/database` 已自动处理） |
| `gin.Context` 跨 goroutine | 在异步 goroutine 中直接读取或写入原 `*gin.Context` 触发数据竞争或请求串线 | 异步任务只传必要的值或 `c.Copy()`，并使用独立带超时的 `context.Context` |
| `nil` 切片 JSON 序列化 | `var items []T` 直接序列化输出 `"items": null`，破坏前端数组契约 | 返回前归一化为空切片 `[]T{}`（`response.Page` 与 `server.WritePage` 已自动处理） |
| 错误中泄露 DSN/密文 | 直接拼接或返回 `*url.Error` / `.env` 原文，导致数据库密码或密钥进入日志 | 剥离 `*url.Error` 的 `URL` 字段，配置解析报错只报行号和原因不回显值 |
| CORS 通配符与凭据 | 空 `AllowOrigins` 静默放行全部来源，或 `"*"` 与 `AllowCredentials: true` 同时启用导致越权/panic | 显式列出允许来源；`eapi/server` 在空来源或含 `*` 且开凭据时默认拒绝放行 |
| `Recovery` 吞掉中断信号 | 捕获全部 panic 包含 `http.ErrAbortHandler`，破坏客户端断开时的标准语义 | 检测到 `err == http.ErrAbortHandler` 必须重新 `panic(err)` |
| `main()` 中 `os.Exit` 跳过清理 | `main()` 内 `defer db.Close()` 后调用 `log.Fatal` / `os.Exit(1)` 导致连接未关闭、日志未刷盘 | 将逻辑抽到 `run() error` 中执行 `defer`，`main()` 仅判断返回值再 `os.Exit(1)` |
| `int` 位移常量跨架构编译 | 测试或业务写 `1 << 60` 赋给 `int`，在 32 位目标架构下编译失败 | 使用 `math.MaxInt` 并做除法前界检查防乘法溢出 |
| 先写缓存后鉴权 | 查库后立刻回填缓存再校验资源归属，未授权探测可污染/预热缓存 | 先完成资源归属与权限校验，通过后再写入缓存 |
