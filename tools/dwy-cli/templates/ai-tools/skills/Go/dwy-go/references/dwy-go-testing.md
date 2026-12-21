# Go 测试规范

## 一、核心命令

```bash
go vet ./...
go test -race -count=1 ./...
```

- 涉及共享基础库、鉴权、并发或核心业务变更时，必须运行 `-race` 竞态检测，并通过 `-count=1` 绕过缓存验证当前代码。
- 仅运行单包或单个用例：`go test -race -v -run TestName ./path/to/pkg`。

## 二、编写原则

- **表驱动测试**：对多分支校验、错误映射、边界输入优先使用 `[]struct{ name string; ... }` + `t.Run(tc.name, ...)`，定位失败用例直观清晰。
- **隔离性与确定性**：
  - 使用 `t.TempDir()` 创建临时文件，`t.Setenv(...)` 设置测试环境变量（禁止 `t.Parallel()` 与 `t.Setenv` 混用），用 `t.Cleanup(...)` 释放连接。
  - 时间敏感逻辑优先注入时钟或使用极短但可控的超时窗口，避免无谓 `time.Sleep`。
- **外部依赖替身**：
  - HTTP 接口测试使用 `net/http/httptest`（`httptest.NewRecorder()` / `httptest.NewServer`）走完整中间件与路由链。
  - 数据库测试默认使用纯 Go SQLite `:memory:`（零 CGO），覆盖真实 SQL、唯一索引、软删除与事务回滚；PostgreSQL 方言特有能力在集成环境中补验并说明验证范围。
  - Redis 测试使用 `github.com/alicebob/miniredis/v2` 验证真实命令与 TTL 过期语义。
- **测试边界**：同时覆盖正常路径、参数校验失败（422）、未认证（401）、跨用户越权（403）、资源不存在（404）、内部异常脱敏（500）与并发访问路径。
- **文档同步**：基础库修改测试后同步更新对应 `TEST_CASES.md`，保持测试清单与实际用例一致。
