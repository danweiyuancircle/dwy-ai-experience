---
name: dwy-vue-appkit
description: 项目已接入或明确选用 DWY Vue 基础包时使用，覆盖 EUI、Kit、Admin、Auth 和 Payment 的接入、复用和排查。
---

# Vue 自有基础包

## 先选版本，再按需接入

先对照项目已安装版本和 Playground 示例，核对 peerDependencies、工作区 catalog 和锁文件。组件和页面用 E 前缀，如 `EUserProfile.vue`、`EDashboardView.vue`。Pinia 持久化复用 `storage` 或 `useStorage`，请求复用宿主通过 `createRequest` 创建的客户端。管理员登录只在同源 Cookie 契约匹配时复用 EAuth，由宿主决定权限和登录后导航。

EUI 4.0.0 是统一发包的起点。先按[版本索引](references/version-resolution.md)匹配消费项目实际安装的版本，再读对应模块。下文通用约定与所选版本有差异时，以该版本指南和实际导出为准。

- 4.x 项目沿用原入口和主题。4.2 已采用 Blue 的项目保留对应的 `/blue` 子入口，不套用 5.x 的导入方式。
- 6.x 项目先读 [EUI 6.x 接入与迁移](references/eui/v6.md)。单选值使用根入口 ESegmented，切换内容面板用 ETabs。
- 5.x 项目或明确要求从 4.x 升级时，先读 [EUI 5.x 接入与迁移](references/eui/v5.md)。版本提示不触发升级。
- 5.2.0 起移除管理组件 ERecordEllipsis。升级时按 [5.2.0 迁移清单](references/eui/v5.md#从-51x-升级到-520)改用根入口 ETooltip 的 overflow 模式，并核对排序、分页、日期控件和布局插槽。5.0.x、5.1.x 不套用这些新接口。

只安装 `@dwydev/eui`，所有子入口共享同一个版本。分页从 `@dwydev/eui/admin/composables` 导入。按实际使用的模块安装 peer，工具入口需要 axios、dayjs，后台路由需要 vue-router。

- 基础组件从 `@dwydev/eui` 具名导入。工具、后台、认证和支付分别从 `@dwydev/eui/kit`、`@dwydev/eui/admin`、`@dwydev/eui/auth`、`@dwydev/eui/payment` 按需导入。工具项目不加载主题。
- 不用 app.use(EUI) 全量注册，不在公共入口遍历组件、聚合导出或预加载全部模块。仅类型引用使用 import type。后台、账户、收银台和图表按路由或实际操作动态导入，避免通过公共布局提前引用。
- UI 应用根部接入 EConfigProvider，Tailwind 之后只引入一次 `@dwydev/eui/theme`。所有模块复用主题，不另引业务 CSS，不额外扫描整个 node_modules 或 dist。统一主题包含公共样式和扫描生成的工具类，JS 摇树不会自动删除这些 CSS。
- 生产构建检查首屏静态依赖、异步分块和 CSS 的 gzip 体积。仅按钮页面不得带入后台、认证、支付或工具模块，纯工具入口不得带入 UI 和主题。升级前后比较同一页面，发现首屏增加要定位具体导入链。

- 功能图标直接从 `lucide-vue-next` 按需具名导入，例如 `import { CircleHelp, Download, Package } from 'lucide-vue-next'`。不全量导入、不另建图标映射或包装组件，不混用其他图标库或 emoji。已有组件自带图标时不重复添加。纯图标按钮提供 `aria-label`，文字旁的装饰图标设 `aria-hidden="true"`。品牌标志、插画和数据图形按项目设计。

## EUI 5.x / 6.x Playground

从 `#/play` 进入。查可用入口与导入语句用 `#/play/api`，查工具用 `#/play/kit/catalog`。以项目安装版本为准，示例内相对路径不能当作 npm 子入口。后台先选 `#/play/templates/catalog`，优先用 EPageTable 与现有插槽。项目特有操作留在页面。官网先读[落地页规范](references/eui/eui-landing-design-guide.md)，按具体项目的受众、品牌、内容和主要操作单独设计版式。两类页面都核对手机和桌面、亮色和深色。

## EUI 5.x / 6.x Blue 后台页面

迁移前以当前工作树为准，连同未提交页面、路由参数、权限、异常分支、文档与静态资源一起盘点。用同一业务操作验证新旧入口，独立交付时检查构建和运行是否依赖旧目录。不要只比菜单名或页面数量。

复刻后台先读[前端页面组合规范](references/eui/frontend-page-patterns.md)，从标准列表、统计明细、网格列表、数据概览、对象详情、设置表单中选择模板。在 EUI Playground 搜索「页面模板」核对真实交互。先核对已安装版本是否提供相应插槽。EAdminLayout 顶栏已显示标题时，正文不重复标题。旧 EAdminShell 没有顶栏标题时保留正文页头。保留原业务字段、权限、操作、状态和返回路径，逐页核对桌面与窄屏截图。

AI 对话、引用、工具调用和任务进度在 5.1.0 起从 `@dwydev/eui/ai` 按需导入，见 [AI 组件接入](references/eui/v5.md#ai-组件)。5.0.x 尚无该子入口。

实现或评审管理后台先读 [Blue 后台交互规范](references/eui/eui-blue-admin.md)。管理员配置、公告各用独立表格。操作列用左对齐纯文字，按可用性动态补位。新增和编辑共用 EFormDialog 与 EForm，危险动作使用 confirmThen。应用提供权限和业务状态，页面共用布局和交互由 EUI 业务组件负责。

先检查实际安装包的公开导出，再查看 `foundations/web/eui/playground` 对应场景。5.x 和 6.x 使用默认根入口和主题，按需加载业务模块。不要通过重装运行时依赖更新 shadcn-vue 源码。由基础库同步上游并验证发布，应用升级 EUI 后重新构建。配色与暗色类放在文档根节点，覆盖传送到 body 的浮层。

- 页面组合间距优先使用 4、8、16、24 px，分别对应紧邻文案、同行筛选、内容组和独立区块。表格行操作文字间隔 16 px。不要覆盖上游控件内部间距，侧栏强调色与主按钮分开。
- 标准列表默认单行。筛选用 EListToolbar 的 `#filters`，搜索在筛选之后，页面级导航、说明与导出同行靠右，用图标配文字。手机可用带无障碍名称的图标按钮。业务对象标题和订阅状态仅在对象详情中保留。
- 同一页面内切换多个独立业务视图必须用 `ETabs`，禁止用一排 `EButton`、链接或分段选择器模拟标签。刷新等操作独立靠右，不能作为标签。状态、日期等同一数据集的筛选放在当前视图工具栏。窄屏标签单行横滑，表体滚动时保留标签和分页。
- 切换内容插槽用 `ETabs`（`items` 与 `#tab-键名`），只切换一个值用根入口 `ESegmented`（`v-model` 与 `options`，每项含 `label`、非空 `value` 和可选 `count`）。薄封装保留 shadcn-vue 原组件的默认外观，分别复用 Tabs 和 Toggle Group，不改写底色、圆角和选中态。分段单选提供 `label` 或 `aria-label`，不重复拼装 `EToggleGroup`。选项多或文案长用下拉，快捷账期配自定义日期范围用 `ERecordPeriod`，操作用 `EButton`。先核对项目实际导出，5.2.0 尚无 `ESegmented`。
- 窄屏需要紧凑明细时，`EPageTable mobile-layout="stack"` 用 `#stack-row="{ row, index }"` 替换逐字段布局。行点击与分页仍由表格管理，原有表头排序要提供等效入口。
- 链接溢出使用 `<ETooltip overflow :content="name"><template #trigger="{ textRef }"><EButton variant="link" class="max-w-full"><span :ref="textRef" class="truncate">{{ name }}</span></EButton></template></ETooltip>`。只测量实际截断文字，链接保留原点击行为。纯文字直接用 overflow。以上插槽须核对安装版本支持。
- 管理端独立列表默认用带分页的 `EPageTable`，单页也保留总数和分页。`#toolbar` 放 `EListToolbar`，搜索和筛选同行，`#actions` 放新建等页面操作，行操作用 `ERecordActions`。同步时间、数量等状态放在整个按钮组之前，禁止穿插在按钮之间。按钮间距 8px，主操作在最右，窄屏优先整组换行。窄屏换行，表身独立滚动，分页固定在底部。接口已分页时直接绑定返回总数与当前页，禁止二次切片。接口返回全量时用 `useLocalList` 先筛选再分页。使用前核对安装版本导出。排序和分页跟随实际请求，支持 sort-state 的版本从同一份状态恢复表头。条件变化从首屏查起，失败时保留条件并允许重试。
- 已导出 ERecordPreview 时，列表速览用它展示已授权字段，完整档案用 ERecordProfile。动作由业务传入，保留服务端鉴权、确认和失败处理。返回保留条件、页码、仍有效的勾选和滚动，跨账号清空。不要把用户身份、计费或权限规则写进通用组件。
- 验收正常、空数据、加载、失败重试、无权限、窄屏和明暗模式，核对真实请求参数与最终状态。新增能力同步示例、测试和使用说明。

## 开发前先查已有能力

先对照消费项目的锁文件、公开导出和 Playground 场景。已覆盖的功能直接用现有 API，通过配置、插槽和事件组合，不复制示例实现、不重复封装同用途组件。

| 任务 | 优先使用 |
|---|---|
| 表单、下拉、弹窗、反馈、主题 | `@dwydev/eui`，保留现有主题和焦点样式 |
| 请求、格式化、通用组合式函数 | 查 `@dwydev/eui/kit` 对应入口，复用宿主已配置的实例 |
| 后台菜单、路由和布局 | `@dwydev/eui/admin` 的 createAdminShell，权限和业务菜单由宿主提供 |
| 列表搜索、状态筛选、分页、设置 | `@dwydev/eui/admin/components` 的 EListToolbar、EPageTable、EAccountSummary、ESettingsRow，按需组合 |
| 管理员同源 Cookie 登录与会话 | `@dwydev/eui/auth` 的 EAdminLogin、createAdminAuthApi、createAdminSession，先核对服务端契约 |

列表筛选优先用 EListToolbar，加载和可重试失败用 ERequestFeedback，空结果用 EEmpty。跳转按钮用 EButton 的 as-child 和 RouterLink，避免手写按钮样式及嵌套交互。验证码倒计时用 `@dwydev/eui/kit` 的 useCountdown(0)，发码成功后 start(秒数)，关闭再打开弹窗不能重复计时。

遇到缺口先区分安装版本过旧和库内尚未提供。已有新版支持时说明升级影响。确实缺少通用能力时优先在对应库补齐，并同步测试、Playground 和接入说明。仅有业务需求时保留在宿主。交付时列出实际复用项与新增理由。

接入 EUI 的目标中，所有自有页面、业务组件和基础组件统一使用 `E` + PascalCase。文件名、组件名、公开导出名和模板标签保持一致。DWY 自有工具类沿用相同命名。系统与第三方 API 保留原名。

页面和业务模板只组合 E 组件，布局、文字和交互都不直接写原生 HTML 或第三方控件。`template`、`slot`、路由出口等框架机制保留原名。按安装版本核实导入和公开导出，例如从 `@dwydev/eui/admin/components` 导入 `EPageTable`。禁止改别名或套空壳凑前缀。

产品交互可自定义为 E 业务组件，优先组合现有 E 组件。确实缺少的底层能力仅在职责明确的 E 组件内部实现，保留语义、键盘和无障碍行为。评审从路由追到子组件、插槽内容和渲染函数。

## 页面组合

管理系统按场景阅读 [EAdmin 接入说明](references/eadmin/guide.md)。逐页核对 Playground 交互和完整后台，检查亮暗主题、窄屏、侧栏开合和键盘焦点。

先确定任务，查 [页面组合规范](references/eui/frontend-page-patterns.md) 和 Playground 对应模板。列表、分析、设置优先沿用已有布局。保留项目的 EUI 主题和控件外观，先调整组件组合、对齐和信息层级。模板中的管理组件以消费项目实际安装版本为准，不能照搬未发布的参数。

## 先确认实际依赖

按 [版本与源码定位](references/version-resolution.md) 核对消费项目实际解析的 `@dwydev/eui`、锁文件和公开子入口。

以项目实际安装的声明和运行代码为准。更新 Skill 不会升级消费项目，能力缺失时先说明影响。

**项目接入自有基础包或 UI 库后，新增和修改的代码必须直接复用实际版本中满足需求的公开能力。** 禁止手写、复制、另接入第三方等价实现或再套同功能包装。只有核实能力缺失或接口确实无法满足需求时，才补具体缺口，优先组合已有能力。开发和评审时检查本次涉及的页面、业务组件及模块。

## 按需求读取资料

| 需求 | 入口 | 接入资料 |
| --- | --- | --- |
| 组件、主题、表单、弹层与设计规范 | `@dwydev/eui` | [4.x](references/eui/guide.md) 、[5.x](references/eui/v5.md) 或 [6.x](references/eui/v6.md) |
| 请求、存储、日期、校验与通用 hooks | `@dwydev/eui/kit` | [EKIT](references/ekit/guide.md) |
| 管理后台装配、布局与分页列表 | `@dwydev/eui/admin` | [EAdmin](references/eadmin/guide.md) |
| 管理员 Cookie 登录和会话界面 | `@dwydev/eui/auth` | [EAuth](references/eauth/guide.md) |
| 收银台、订单轮询和取消 | `@dwydev/eui/payment` | [支付](references/payment/guide.md) |

采用 DWY 管理后台方案的项目，按 [基础包复用约定](references/dwy-vue-base-lib.md)使用 EAdmin 装配后台，使用 EUI 实现已有基础控件。其他场景按任务选读。组合使用时核对 EUI 的 peerDependencies、公开子入口、样式和根 Provider。产品路由、账户策略、权限与业务状态仍归宿主。

通用 Vue 开发使用 `dwy-vue`，团队构建和样式约定使用 `dwy-vue-stack`，分层使用 `dwy-vue-architecture`。

## 后续迭代

统一包只用一个 Skill。新增模块走同一包的子入口。兼容更新维护对应版本的指南，注明新增能力的最低版本。发布新主版本或不兼容变更时更新版本索引，保留统一发包以来仍有项目使用的版本说明，分别记录接口差异、迁移步骤和回归用例。不要恢复合包前的独立包资料。

发布时对照上一个统一包标签，核对公开接口、主题、可选依赖和首屏资源。
