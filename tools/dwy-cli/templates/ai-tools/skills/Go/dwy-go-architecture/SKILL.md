---
name: dwy-go-architecture
description: 设计、开发或评审 Go 项目的包边界、依赖方向和共享代码时使用。
---

# Go 架构

应用项目必须先读[统一四层规范](references/architecture-layers.md)，按 App → Features → BizFoundation → Foundation 判断职责和依赖。

先检查项目实际的模块结构与调用链；存量项目不因启用 Skill 强制推倒重写。分层时读取[四层结构与依赖方向](references/dwy-go-layering.md)，按实际规模与需求落包；业务域与基础设施的依赖方向必须单向无环。

涉及已接入的自有基础库时，按 `dwy-go-appkit` 核对项目实际版本和可复用能力。
