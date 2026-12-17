---
name: dwy-vue-stack
description: 当项目规则或用户明确选用 DWY 团队 Vue 技术栈时使用，覆盖 Vue 3、TypeScript、Vite、Tailwind CSS 4 及配套的状态管理和测试约定。
---

# DWY 团队 Vue 技术栈

选型先按 dwy-vue-appkit 的任务表查 EUI 的基础组件和 kit、admin、auth、payment 子入口。已有能力满足需求时直接复用。增加同类依赖前说明现有包缺少的具体能力。

接入后台框架时按 `dwy-vue-appkit` 对照`@dwydev/eui` 的 peerDependencies、工作区 catalog、锁文件与最终安装产物。只引入一次 `@dwydev/eui/theme`，不额外扫描整个依赖目录，使用消费项目的生产构建检查样式。管理员同源 Cookie 会话仅在认证契约匹配时采用。

先从项目规则、技术方案或用户指令确认采用范围，并核对实际依赖版本。项目明确采用整套规范时，按团队基线执行。仅采用部分约定时，使用明确采用的对应章节。单个依赖存在、项目是管理后台或使用 Vue 3，都不足以启用整套规范。

- [团队应用层规范](references/dwy-vue-core.md)涵盖 Vue 3、TypeScript、Vite 和 Tailwind CSS 4 的选型与写法。
- [Pinia](references/dwy-vue-pinia.md)适用于采用团队 Pinia 约定的项目。
- [Vitest 测试](references/dwy-vue-testing.md)适用于采用团队 Vitest、Vue Test Utils 和 happy-dom 约定的项目。

保留既有项目的版本下限和已选依赖，迁移按任务要求执行。通用 Vue 开发使用 `dwy-vue-development`，模块边界使用 `dwy-vue-architecture`，DWY 基础包接入和复用使用 `dwy-vue-appkit`。
