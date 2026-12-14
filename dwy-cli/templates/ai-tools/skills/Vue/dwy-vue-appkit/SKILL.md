---
name: dwy-vue-appkit
description: 项目已接入或明确选用 DWY Vue 基础包时使用，覆盖 EUI、EKIT、EAdmin 与 EAuth 的接入、复用和排查。
---

# Vue 自有基础包

## 开发前先查已有能力

先对照消费项目的锁文件、公开导出和 Playground 场景。已覆盖的功能直接用现有 API，通过配置、插槽和事件组合，不复制示例实现、不重复封装同用途组件。

| 任务 | 优先使用 |
|---|---|
| 表单、下拉、弹窗、反馈、主题 | `@dwydev/eui`，保留现有主题和焦点样式 |
| 请求、格式化、通用组合式函数 | 查 `@dwydev/ekit` 对应入口，复用宿主已配置的实例 |
| 后台菜单、路由和布局 | `@dwydev/eadmin` 的 createAdminShell，权限和业务菜单由宿主提供 |
| 列表搜索、状态筛选、分页、设置 | `@dwydev/eadmin/components` 的 EListToolbar、EPageTable、EAccountSummary、ESettingsRow，按需组合 |
| 管理员同源 Cookie 登录与会话 | `@dwydev/eauth` 的 EAdminLogin、createAdminAuthApi、createAdminSession，先核对服务端契约 |

列表筛选优先用 EListToolbar，加载和可重试失败用 ERequestFeedback，空结果用 EEmpty。跳转按钮用 EButton 的 as-child 和 RouterLink，避免手写按钮样式及嵌套交互。验证码倒计时用 EKit 0.11.0 起的 useCountdown(0)，发码成功后 start(秒数)，关闭再打开弹窗不能重复计时。

遇到缺口先区分安装版本过旧和库内尚未提供。已有新版支持时说明升级影响。确实缺少通用能力时优先在对应库补齐，并同步测试、Playground 和接入说明。仅有业务需求时保留在宿主。交付时列出实际复用项与新增理由。

接入 EUI 的目标中，所有自有页面、业务组件和基础组件统一使用 `E` + PascalCase。文件名、组件名、公开导出名和模板标签保持一致。DWY 自有工具类沿用相同命名。系统与第三方 API 保留原名。

页面和业务模板只组合 E 组件，布局、文字和交互都不直接写原生 HTML 或第三方控件。`template`、`slot`、路由出口等框架机制保留原名。按安装版本核实导入和公开导出，例如从 `@dwydev/eadmin/components` 导入 `EPageTable`。禁止改别名或套空壳凑前缀。

产品交互可自定义为 E 业务组件，优先组合现有 E 组件。确实缺少的底层能力仅在职责明确的 E 组件内部实现，保留语义、键盘和无障碍行为。评审从路由追到子组件、插槽内容和渲染函数。

## 页面组合

管理系统按场景阅读 [EAdmin 接入说明](references/eadmin/guide.md)。逐页核对 Playground 交互和完整后台，检查亮暗主题、窄屏、侧栏开合和键盘焦点。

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
| 管理后台装配、布局与分页列表 | `@dwydev/eadmin` | [EAdmin](references/eadmin/guide.md) |
| 管理员 Cookie 登录和会话界面 | `@dwydev/eauth` | [EAuth](references/eauth/guide.md) |

采用 DWY 管理后台方案的项目，按 [基础包复用约定](references/dwy-vue-base-lib.md)使用 EAdmin 装配后台，使用 EUI 实现已有基础控件。其他场景按已采用的包和任务选读。组合使用时核对各包的 peerDependencies、公开子入口、样式和根 Provider。产品路由、账户策略、权限与业务状态仍归宿主。

通用 Vue 开发使用 `dwy-vue-development`，团队构建和样式约定使用 `dwy-vue-stack`，分层使用 `dwy-vue-architecture`。

## 维护基础包时

公开导出、props/emits/slots、主题/Provider、插件契约、peer 依赖、生命周期或错误语义变化时，同步检查相关接入资料、manifest 和版本迁移记录。发布前对照该包上一发布版本/提交，按真实差异标注能力边界；新源码不能自动当作已发布能力，也不要求所有包一起升版。检查不授权升级消费者、发布或修改全局 Skills。

## 按需加载的业务模块

先核对安装版本的公开导出。EAdmin 0.9.0 起提供 /config、/announcements，EAuth 0.5.0 起提供 /account、/api-key。宿主注入接口、品牌、协议、权限与业务日期。密码策略和验证码间隔读取后端能力。支付收银台使用独立的 @dwydev/epayment，关窗不能触发关单，客户端状态不能触发履约。
