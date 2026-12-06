---
name: dwy-vue-architecture
description: 设计、开发或评审 Vue 项目的模块边界、依赖方向和共享代码时使用。
---

# Vue 架构

**命名审查必检**：`E` 代表 Easy。所有自有 UI 组件使用大写 `E` 加 PascalCase 名称，例如 `EText`、`EPageTable`。新增组件的文件名（去掉 `.vue`）、组件名、公开导出名和模板标签必须一致；出现 `eText`、`PageTable` 等写法时，须修正后才能通过评审。
自有工具类同样使用大写 `E` 加 PascalCase；直接调用的第三方类保留原名。

基础控件、业务组合和页面组件都使用 `E` + PascalCase 命名。通用视觉能力放基础库，产品字段与动作放业务 E 组件，页面通过组合 E 组件完成布局。原生 HTML 留在实现语义、交互或无障碍的组件内部，避免各页面重复拼装同一种 UI。

先检查项目实际结构与调用链；旧项目不因启用 Skill 重建。需要设计模块与依赖边界时阅读 [分层与依赖](references/dwy-vue-layering.md)，按实际规模和项目约束使用。
