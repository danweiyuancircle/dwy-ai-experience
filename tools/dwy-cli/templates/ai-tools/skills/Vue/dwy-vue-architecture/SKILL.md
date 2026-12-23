---
name: dwy-vue-architecture
description: 设计、开发或评审 Vue 项目的模块边界、依赖方向和共享代码时使用。
---

# Vue 架构

应用项目必须先读[统一四层规范](references/architecture-layers.md)，按 App → Features → BizFoundation → Foundation 判断职责和依赖。

设计公共模块前先检查同用途入口。采用 DWY 自有基础库时查 `dwy-vue-appkit`。宿主负责登录后的导航、路由授权、接口契约、产品字段与业务动作。迁移所有调用后移除只做转发的本地包装。

先检查项目实际结构、调用链和命名约定。可复用的界面能力放公共组件，产品字段与动作留在业务模块，页面组合对应能力。按职责明确依赖方向，并复用项目已有的公共模块。

Vue 3、pnpm workspace 的落地示例见 [分层与依赖](references/dwy-vue-layering.md)。其他项目按现有结构、实际规模和变更范围设计模块边界。
