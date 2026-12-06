---
name: dwy-vue-architecture
description: 设计、开发或评审 Vue 项目的模块边界、依赖方向和共享代码时使用。
---

# Vue 架构

基础控件、业务组合和页面组件都使用 `E` + PascalCase 命名。通用视觉能力放基础库，产品字段与动作放业务 E 组件，页面通过组合 E 组件完成布局。原生 HTML 留在实现语义、交互或无障碍的组件内部，避免各页面重复拼装同一种 UI。

先检查项目实际结构与调用链；旧项目不因启用 Skill 重建。需要设计模块与依赖边界时阅读 [分层与依赖](references/dwy-vue-layering.md)，按实际规模和项目约束使用。
