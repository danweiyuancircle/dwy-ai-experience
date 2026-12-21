---
name: dwy-go
description: 开发、修改或排查 Go 应用、服务、CLI 或基础库时使用；覆盖团队规范、测试、并发踩坑和自有基础库发现。
---

# Go 开发

先检查项目实际的 Go 工具链版本、`go.mod` 依赖和目录结构，优先复用标准库与已引入依赖。项目未使用自有库时，仅提示可用能力，不自动添加依赖。涉及 Gin + GORM 接口开发使用 `dwy-gin`，涉及包分层与依赖方向使用 `dwy-go-architecture`。

- [Go 核心规范](references/dwy-go-core.md)：工具链、配置、错误处理、上下文与并发安全。
- [Go 测试](references/dwy-go-testing.md)：表驱动测试、竞态检测与测试替身。
- [Go 踩坑](references/dwy-go-pitfalls.md)：排查并发、连接池、安全与序列化问题。

自有库导航：Go 后台基础设施（配置、日志、错误码、统一响应、GORM 数据库、Redis 缓存、JWT/bcrypt 与 Gin 启动器）统一查 `dwy-go-appkit`（Module `github.com/danweiyuancircle/dwy-ai-experience/foundations/backend-go`）。对应 Skill 未安装时直接核实项目 `go.mod` 与实际解析源码，不自动安装或升级。

项目已接入 `foundations/backend-go` 时，必须按 `dwy-go-appkit` 核对实际版本并复用现有公开能力。参考资料中的选型约定适用于新项目或已采用该技术栈的项目；存量项目以其现有依赖、版本和用户要求为准。
