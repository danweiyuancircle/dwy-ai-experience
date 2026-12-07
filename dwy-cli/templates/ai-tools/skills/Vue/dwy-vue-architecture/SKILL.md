---
name: dwy-vue-architecture
description: 设计、开发或评审 Vue 项目的模块边界、依赖方向和共享代码时使用。
---

# Vue 架构

先检查项目实际结构、调用链和命名约定。可复用的界面能力放公共组件，产品字段与动作留在业务模块，页面组合对应能力。按职责明确依赖方向，并复用项目已有的公共模块。

项目采用团队 Vue 3、pnpm workspace 的四层架构时，阅读 [分层与依赖](references/dwy-vue-layering.md)。其他项目按现有结构、实际规模和变更范围设计模块边界。
