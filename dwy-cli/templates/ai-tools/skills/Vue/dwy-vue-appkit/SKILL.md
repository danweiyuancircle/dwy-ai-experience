---
name: dwy-vue-appkit
description: 项目已接入或明确选用 DWY Vue 基础包时使用，覆盖 EUI、EKIT、Admin Kit 与 Auth Web 的接入、复用和排查。
---

# Vue 自有基础包

维护 DWY 自有组件及工具类时，或项目已采用该命名约定时，使用 `E` + PascalCase，例如 `EText`、`EPageTable`。组件文件名、组件名、公开导出名和模板标签保持一致，系统与第三方 API 沿用原名。

使用 EUI 或 Admin Kit 的组件时，按安装版本核实公开导出并使用其原名。例如从 `@dwydev/admin-kit/components` 导入 `EPageTable`，模板使用 `<EPageTable>`。业务组件的命名遵循项目约定，复用公开组件时无需为命名再包装一层。

## 页面组合

管理系统按场景阅读 [Admin Kit 接入说明](references/admin-kit/guide.md)。0.6.0 起可直接复用列表工具栏、账号摘要与设置行。逐页核对 Playground 交互和完整后台，检查亮暗主题、窄屏、侧栏开合和键盘焦点。

先确定任务，查 [页面组合规范](references/eui/frontend-page-patterns.md) 和 Playground 对应模板。列表、分析、设置优先沿用已有布局。保留项目的 EUI 主题和控件外观，先调整组件组合、对齐和信息层级。模板中的管理组件以消费项目实际安装版本为准，不能照搬未发布的参数。

## 先确认实际依赖

先读 [版本与源码定位](references/version-resolution.md)，从消费项目定位每个包的真实解析目录、锁定来源、版本和公开导出。依赖范围不等于安装版本，workspace/link/patch 也不等于同名版本的发布产物；多个包分别核对。

本 Skill 与引用资料是能力导航，不保证旧项目包含当前 API。实际声明与运行代码优先，版本快照和迁移说明按适用范围读取。Skill 刷新不代表项目已升级；缺少能力先评估现有 API，确需升级再说明目标版本、配套依赖、配置迁移和受影响调用，不擅自修改依赖。

**项目接入自有基础包或 UI 库后，新增和修改的代码必须直接复用实际版本中满足需求的公开能力。** 禁止手写、复制、另接入第三方等价实现或再套同功能包装。只有核实能力缺失或接口确实无法满足需求时，才补具体缺口，优先组合已有能力。开发和评审时检查本次涉及的页面、业务组件及模块。

## 按需求读取资料

| 需求 | 包 | 接入资料 |
| --- | --- | --- |
| 组件、主题、表单、弹层与设计规范 | `@dwydev/eui` | [EUI](references/eui/guide.md) |
| 请求、存储、日期、校验与通用 hooks | `@dwydev/ekit` | [EKIT](references/ekit/guide.md) |
| 管理后台装配、布局与分页列表 | `@dwydev/admin-kit` | [Admin Kit](references/admin-kit/guide.md) |
| 管理员 Cookie 登录和会话界面 | `@dwydev/auth-web` | [Auth Web](references/auth-web/guide.md) |

采用 DWY 管理后台方案的项目，按 [基础包复用约定](references/dwy-vue-base-lib.md)使用 Admin Kit 装配后台，使用 EUI 实现已有基础控件。其他场景按已采用的包和任务选读。组合使用时核对各包的 peerDependencies、公开子入口、样式和根 Provider。产品路由、账户策略、权限与业务状态仍归宿主。

通用 Vue 开发使用 `dwy-vue-development`，团队构建和样式约定使用 `dwy-vue-stack`，分层使用 `dwy-vue-architecture`。

## 维护基础包时

公开导出、props/emits/slots、主题/Provider、插件契约、peer 依赖、生命周期或错误语义变化时，同步检查相关接入资料、manifest 和版本迁移记录。发布前对照该包上一发布版本/提交，按真实差异标注能力边界；新源码不能自动当作已发布能力，也不要求所有包一起升版。检查不授权升级消费者、发布或修改全局 Skills。
