---
name: dwy-vue-development
description: 开发、修改、测试或排查 Vue 应用、组件及组合式函数时使用，沿用项目已有的 Vue 版本、工具链和组件体系。
---

# Vue 开发

先读项目规则、依赖清单和锁文件，核对实际 Vue 版本、组件写法、构建、样式、路由、状态管理和测试入口。沿用项目当前约定，优先复用已有组件和工具。引入依赖或迁移框架、语法及工具链需要对应的任务范围。

- [Vue 开发规范](references/vue-development.md)覆盖组件、响应式、路由、样式、请求和测试。
- [常见问题](references/dwy-vue-pitfalls.md)按实际使用的 Vue 版本和工具查阅。
- 涉及模块边界和依赖方向时使用 `dwy-vue-architecture`。
- 项目明确采用 DWY 团队 Vue 技术栈，或用户指定该规范时，使用 `dwy-vue-stack`。已有某个技术栈依赖只说明该依赖可用。
- 涉及项目已接入或明确选用的 EUI、EKIT、Admin Kit 或 Auth Web 时，使用 `dwy-vue-appkit`。
