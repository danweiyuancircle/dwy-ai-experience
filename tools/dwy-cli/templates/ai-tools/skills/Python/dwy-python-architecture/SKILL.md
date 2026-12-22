---
name: dwy-python-architecture
description: 设计、开发或评审 Python 项目的模块边界、依赖方向和共享代码时使用。
---

# Python 架构

先检查项目实际结构与调用链；旧项目不因启用 Skill 重建。新项目可参考 [分层与依赖](references/dwy-python-layering.md)，按实际项目规模和需求决定；业务代码和公共能力的依赖方向必须清晰。

涉及已接入的自有基础库时，按 `dwy-python-appkit` 核对项目实际版本和可复用能力。
