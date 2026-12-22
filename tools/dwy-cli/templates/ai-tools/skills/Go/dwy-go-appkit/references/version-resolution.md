# Go 版本与源码定位

## 统一模块版本索引

| 实际解析版本 | Git 标签 | 适用资料 |
| --- | --- | --- |
| `v0.2.x`（`v0.2.0` 起） | `foundations/backend-go/v0.2.x` | [Go EAPI 核心与全部 26 子包](eapi/guide.md)、[响应信封（含 413）](eapi/shared/response-envelope.md)、[防腐层](eapi/shared/anticorruption.md) |
| `v0.1.x`（`v0.1.0`） | `foundations/backend-go/v0.1.x` | 仅含 8 个核心基础子包（`config` / `logger` / `errors` / `response` / `database` / `cache` / `security` HS256 / `server`），不含 `v0.2.0` 新增的 18 个扩展子包、ES256 与 413 映射 |

按项目 `go.mod` 实际解析到的 `github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go` 版本匹配。所有 `eapi/*` 子包共享同一版本号。后续 `v0.x` 次版本验证兼容后扩展范围，有破坏性变更则另列版本行与迁移说明。未匹配、伪版本（pseudo-version）或使用 `replace` 指向本地路径时，以实际源码为准，不套用文档假设。

## 定位实际接入版本

1. 确认项目实际使用的 Go 工具链版本（`go version`、`go.mod` 中的 `go` / `toolchain` 指令）与模块根目录（含多模块 `go.work` 情况）。
2. 检查 `go.mod` 和 `go.sum` 中 `github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go` 的版本声明，并检查是否存在 `replace` 或 `go.work` 覆盖。
3. 在模块根目录运行以下命令核对实际解析版本与磁盘源码目录（不猜测版本）：
   ```bash
   go list -m -json github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go
   ```
   关注输出的 `Version`、`Dir` 和 `Replace` 字段。
4. 直接在 `Dir` 指向的已解析源码中查看导出声明、注释、实现与 `*_test.go`。使用本地 `replace` 时同时核对未提交改动。

实际解析源码优先于文档与远端默认分支。源码不足以判断背景时，再核对对应标签 `foundations/backend-go/<Version>` 下的 `foundations/backend-go/CHANGELOG.md` 与 `foundations/backend-go/README.md`。没有确切依据时说明未确认项，不猜 API，也不为探测擅自执行 `go get` 升级。

## 上游版本提示

任务涉及 `foundations/backend-go` 时，确认项目当前版本后可核对上游最新稳定标签（如 `go list -m -versions github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go` 或 `git ls-remote --tags`），并告知当前版本、最新稳定版本、主要变化与升级建议。只参考正式语义化标签，不把预发布版或伪版本当作最新稳定版。

版本提示仅提供选择，不暂停任务，也不自动修改 `go.mod` / `go.sum`。默认沿用项目当前版本继续处理；用户明确要求升级后，再执行 `go get`、`go mod tidy` 和对应回归测试。离线或网络受限时说明未完成在线核对，不猜测版本。
