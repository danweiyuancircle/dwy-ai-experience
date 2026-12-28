# @dwydev/eui

## 响应式目录

从根入口导入 EViewToggle、ECardGrid、ECard 和 ETable。切换只改变视图，保留搜索条件和同一份数据。卡片标题和操作使用 header、footer 插槽，正文按业务组合。圆角取主题的 rounded-xl，网格按容器宽度排一至三列。列表使用 `mobile-layout="stack"`。详见 `foundations/web/eui/playground/preview/ESample.vue`。

### 文字提示与全文阅读

从 `@dwydev/eui` 导入 `ETooltip`。普通提示用默认插槽放触发元素，例如 `<ETooltip content="导出筛选结果"><EButton>导出</EButton></ETooltip>`。

表格自定义列使用 `<ETooltip overflow class="max-w-48" :content="row.name" />`，卡片简介使用 `<ETooltip overflow :lines="2" :content="row.description" />`。默认一行，`emptyText` 默认为 `—`，`class` 限制触发文字宽度，`tooltipClass` 只作用于浮层。仅实际截断时支持悬停或聚焦阅读。可移入浮层，点按固定后选中复制，按 Esc 或点击外部关闭。

## 从 4.x 升级

5.0 将 Blue 设为默认实现。4.x 项目可继续锁定原版本。升级时将 `@dwydev/eui/blue` 和 `@dwydev/eui/blue/theme` 分别改为 `@dwydev/eui` 和 `@dwydev/eui/theme`，账号组件从 `@dwydev/eui/auth/account` 导入。

根入口导出和组件用法有破坏性变化。ECard 支持 `title` 属性和 `action` 插槽。自行组合 ECardHeader、ECardTitle、ECardAction 时省略这两项。ECodeBlock、ETrace、EAttachment、EQuestionnaire、EFileTree、ETransition 等不再从根入口导出，依赖这些组件的项目请先完成替换再升级。

## AI 组件

从 `@dwydev/eui/ai` 按需导入，应用继续加载 `@dwydev/eui/theme`。按 [shadcn-vue AI Elements](https://www.shadcn-vue.com/docs/ai-elements) 的 21 种模式组合官方基础组件，另提供附件与代码块。模型请求、取消、授权、文件操作和持久化由宿主负责。传给组件的工具数据和日志须先脱敏。

Playground 目录为 `#/play/ai/catalog`，单项使用 `#/play/ai/组件名`，如 `#/play/ai/EAIPlan`。独立示例见 `foundations/web/eui/playground/ai/`。综合对话保留在 `#/play/ai`，见 `foundations/web/eui/playground/EBizAI.vue`。

| 组件 | 调用约定 |
| --- | --- |
| EAIConversation | 设置容器高度，默认插槽放消息。默认自动跟随，传入 `:auto-scroll="false"` 可关闭。 |
| EAIMessage | `role` 取 `user` 或 `assistant`，默认插槽放正文，`actions` 放操作。也可独立使用。 |
| EAIPromptInput | 使用字符串 `v-model`。Enter 或发送按钮触发 `submit(text)`，保留原文，忽略纯空白。Shift+Enter 换行。宿主负责清空草稿、请求和取消。传入 `streaming` 时按钮触发 `stop`，`disabled` 禁用输入和主按钮。通过 `attachments` 和 `tools` 插槽放置附件和工具。 |
| EAIAttachment | 传入 `name`，可传 `state` 和 `media` 插槽。监听 `remove` 时显示移除按钮，文件操作由宿主处理。 |
| EAICodeBlock | 传入纯文本 `code`，可选 `title`、`wrap`、`lineNumbers`，复制原文。未引入 Shiki 高亮。 |
| EAIModelSelector | `models` 和可选的 `efforts` 为 label/value 列表。用 `v-model` 和 `v-model:effort` 绑定选择。 |
| EAISuggestion | 传入 `prompt`，点击触发 `select(prompt)`。 |
| EAISources、EAIInlineCitation | 分别接收 `sources` 列表或单个 `source`，包含 title、url 和可选 description。只链接 HTTP(S) 地址。 |
| EAIContext | 传入已用和上限 token 数 `used`、`limit`。 |
| EAIConfirmation | 用 `title` 和插槽描述操作，`decide(boolean)` 仅表示用户选择。 |
| EAIReasoning | 默认插槽放公开摘要，`streaming` 控制生成状态，`v-model:open` 控制展开。 |
| EAIChainOfThought、EAIPlan、EAIQueue | `steps` 为 EAIProgressStep 数组，含 title、status 和可选 detail。除队列外均需 title。 |
| EAITask、EAISubagent | 传入 `title`、`steps` 和整体 `status`。步骤与整体状态取 pending、running、done 或 error。 |
| EAITool | 传入 `name`、`input`、可选 `output` 和 `status`（running、done、error 或 denied）。 |
| EAICheckpoint | `label` 标记位置，监听 `restore` 决定后续操作。 |
| EAIFileTree | `nodes` 为 EAIFileNode 数组，路径唯一。传入 `selected`，监听 `select(path)`。 |
| EAITerminal | `command` 和 `output` 仅供展示，运行结束后提供 `exitCode`。 |
| EAIStackTrace、EAITestResults | 前者传 `error` 和 `frames` 字符串数组，后者传 `suites`（EAITestSuite 数组）。 |

维护时在 `foundations/web/eui` 运行 `pnpm sync:ui message-scroller bubble input-group attachment trace marker hover-card item code-block` 对比上游，审核后加 `--write` 同步。同步脚本仅提取代码块的纯文本展示部分。更新后运行 `pnpm exec vitest run tests/ai*.test.ts` 和 `node --test playground/catalog.test.mjs`，并检查示例，公开接口变化需记录迁移方式。

## 表格行操作（未发布）

从 `@dwydev/eui/admin/components` 导入 `ERecordActions`，从 `@dwydev/eui` 导入 `EButton`。

操作列表头与首项左对齐。`ERecordActions` 使用 `v-slot="{ button }"`，每个行内 `EButton` 使用 `v-bind="button"` 统一为 32px 高的文字按钮。操作间距 16px，不换行。按业务条件使用 `v-if` 移除不适用的操作，后续按钮按原顺序左移。提交期间仍可用 `loading` 防止重复操作。

每行最多直接展示三个短操作。操作更多时，将首要操作放在插槽中，其余通过 `items` 传入「更多」菜单。跳转项使用 `href`，危险操作保留二次确认。示例见 `#/play/admin` 的「行操作」。

## 配置中心（未发布）

从 `@dwydev/eui/management` 引入 `EConfigCenterPage`，传入 `api` 即可展示配置表。每行对应一个独立保存的配置组，`highlights` 使用 `{ label, text }` 展示当前值。点击「编辑」加载详情，点击「说明」查看用途和项数。示例见 `#/play/management`。公告管理独立展示在 `#/play/announcements`，行内编辑，上下架与删除在更多菜单中。

## 分组指标与快捷入口（未发布）

从 `@dwydev/eui/admin/components` 引入 `EDataOverview`。应用提供格式化后的展示值和跳转目标。常规路径使用 Vue Router，`#` 开头的地址使用原生链接。只展示数据时省略 `to`。

```vue
<script setup lang="ts">
import { EDataOverview, type OverviewMetric } from '@dwydev/eui/admin/components'

const metrics: OverviewMetric[] = [
  { title: '用户', label: '正常用户', value: '2,458', to: '/users',
    details: [{ title: '今日注册', value: 18 }, { title: '已禁用', value: 12 }] },
  { title: '流量', value: '128 MB', suffix: '/ 1 GB', progress: 12.5 },
  { title: '资金', label: '今日净收入', value: '¥ 2,581',
    comparison: { title: '近 30 日净收入', value: '¥ 85,040' } },
]
</script>

<template>
  <EDataOverview :metrics="metrics" links-title="常用操作"
    :links="[{ title: 'API Key', description: '管理凭证', to: '/keys' }]" />
</template>
```

`progress` 使用 0 到 100 的百分比。需要自定义趋势时，使用 `EMetricGrid` 和 `EStatCard` 的 `#trend` 插槽，右侧有 `comparison` 时优先显示对照值。折线图单独从 `@dwydev/eui/charts` 引入。

## 侧栏账户菜单（未发布）

从 `@dwydev/eui` 引入 `EAccountMenu`，放到 `EAdminLayout` 的 `#footer` 中。菜单使用布局提供的侧栏上下文，自动适配折叠和移动抽屉。

```vue
<template #footer>
  <EAccountMenu
    :name="user.username" :email="user.email" :avatar="user.avatar"
    :roles="roles" :current-role="currentRole"
    @switch-role="switchRole" @settings="openSettings" @logout="logout"
  />
</template>
```

`roles` 只传当前用户获准使用的身份，每项包含唯一字符串 `value` 和显示名 `label`。单身份隐藏切换区。`currentRole` 对应当前身份的 `value`。用户选中其他身份时触发 `switch-role(value)`，宿主在切换成功后更新当前身份、导航和数据。邮箱和头像可省略。

`settings` 和 `logout` 由宿主处理。真实应用需注销会话并清理用户状态。控制台示例仅重置本地数据并跳转到 `#/login`。

## Blue 独立预览入口

第二版 Playground 位于 `foundations/web/eui/playground`，与第一版 `foundations/web/playground` 分开。在 `foundations/web/eui` 运行 `pnpm dev:playground`，使用 `pnpm build:playground` 生成独立站点。资源目录 `#/play` 汇集主题、基础组件、AI、业务、工具、图表与动效、扩展组件、后台模板及系统演示。搜索可匹配中文、导出名和包路径。`#/play/api` 从本地包的 exports 和 TypeScript 源码生成索引，含类型、样式和可复制的导入语句。修改公开入口后重启开发服务或重新构建。按需示例可查看源码，部分示例引用仓库内的演示数据和局部组件。部署在子目录时运行 `pnpm build:playground --base ./`。

工具库从 `#/play/kit/catalog` 进入。后台模板从 `#/play/templates/catalog` 进入，打开模板后可独立预览。打开 `#/play/theme` 查看配色，`#/play/typography` 查看排版，`#/play/spacing` 查看间距与圆角。组合示例归入基础组件。通过顶部「系统演示」或搜索结果在新标签页打开管理后台、用户控制台和产品官网。业务组件概览 `#/play/business/catalog` 提供用途说明、分项示例和「打开管理后台」入口。业务组件仅演示本地数据，认证示例不连接服务，勿输入真实凭据。

应用从 `@dwydev/eui` 按需导入组件，在全局 CSS 中导入 `@dwydev/eui/theme`。亮色默认蓝色，根节点可加 `dark` 或 `theme-green` 等预设，也可以在导入之后覆盖 CSS 变量。

- `foundations/web/eui/src/ui` 由 shadcn-vue 的 new-york-v4 注册表生成。同步时映射组件路径、cn、Lucide 依赖，对与文件同名的 Reka 导入使用别名以避免声明生成器误判递归。版权与许可见 `foundations/web/eui/SHADCN-LICENSE`。
- `foundations/web/eui/docs/upstream/sidebar-07` 保存官方区块原稿，仅用于对照。EAdminLayout、EAppSidebar 将官方示例数据换成业务菜单和插槽，子菜单通过 children 传入。路由应用可以在 navigate 事件里调用 preventDefault 交给路由器。默认链接保留新窗口打开行为。EAdminLayout 默认占满视口，页头固定，侧栏菜单与正文分别滚动。`active` 或 `page` 变化时正文回到顶部，业务页无需自行吸顶。
- EButton 增加加载禁用。EDataTable 提供本地搜索、分页和列插槽。真实后端分页继续用业务层已有的数据请求与分页逻辑。
- 在 `foundations/web/eui` 运行 `pnpm dev:cloud` 查看本地示例，`pnpm build:cloud` 构建示例。示例数据、账号与订单不连接后端，示例源码不进入 npm 包。

### 管理系统示例

从 `#/admin` 进入管理员视图。侧栏同时展示用户入口和运营管理、交易管理、系统管理，展开父项后选择子页。顶部「用户控制台」切回普通用户视图。直接打开 `#/admin/traffic-packs` 可操作示例流量包、上下架和优惠。公告与配置中心复用业务组件。操作只影响内存中的演示数据，切换模块或刷新可能重置，无真实账号权限或服务端写入。

### 基础组件与语言

在 Playground 打开 `#/play/components` 查看全部形态，`#/play/components/EButton` 进入属性调试。新增公开组件时同步更新 `foundations/web/eui/playground/preview/library.ts`、形态清单及交互示例。

根节点 `<EConfigProvider>` 默认使用中文。需要英文时使用 `<EConfigProvider locale="en-US">`，运行时切换绑定 `:locale="locale"`。嵌套配置只影响子树。EUI 内置文案支持中文和英文，应用负责翻译菜单、列名、规则消息、插槽及服务端返回内容。静态支付标签函数可显式传入第二个语言参数。组件外直接使用 useMessageBox 默认为中文，需要继承配置时在 setup 中获取实例。

数值输入 ENumberField 的 step 支持数字和原生 `any`。单位换算后的下限无法对齐步长时可用 `any`，min、max 与输出精度独立生效。

### 业务接入

后台组件组合与验收见 [Blue 后台交互规范](../../docs/eui-blue-admin.md)。先按业务场景选择组件，再传入实际数据和可执行操作。

管理列表优先使用 EPageTable，工具栏用 EListToolbar。服务端排序将 `{ key, order }` 传给 `sort-state`，用 `sort` 事件请求数据。列表决定当前记录，ERecordPreview 通过 `v-model:open` 控制右侧速览，`fields` 只接收有权展示的已格式化标签和值，标签在记录内唯一。附加内容放默认插槽，完整档案入口放 `actions`，由宿主跳转。返回时恢复筛选、排序、页码、有效勾选与滚动，不把敏感查询词写入 URL。

页面布局沿用 4 px 基准。标签与说明用 4 px，同行控件用 8 px，表单与内容组用 16 px，独立区块用 24 px。组件内部沿用上游样式。当前页、悬停、危险操作按各自的语义变量取色。切换主题时把颜色类和暗色类放在文档根节点，让传送到 body 的弹窗和抽屉也能继承。

EPageTable 默认在有高度限制的父容器内滚动表身，工具栏和页码留在外侧。等宽布局可传 `table-class="table-fixed"` 并为各列指定宽度。普通字符串默认单行省略，无需额外包裹。自定义列按业务需要换行或使用 `ETooltip overflow`。侧栏一级和二级当前链接使用 `--sidebar-accent` 和 `--sidebar-accent-foreground`，以半粗体区别于悬停。主按钮和当前页码保留主题主色。

应用根节点使用 EConfigProvider，消息入口需要导入 `vue-sonner/style.css`。表单和对话框从 `@dwydev/eui` 导入。ECard 保留官方插槽，EPanel 将标题、描述、操作和内容组合到卡片中。

| 子入口 | 用途 |
| --- | --- |
| `@dwydev/eui/shell` | 菜单、路由、面包屑与分页状态 |
| `@dwydev/eui/admin` | EPageTable 服务端分页、工具栏与统计卡 |
| `@dwydev/eui/auth/account` | 登录注册、密码策略、设置和密钥 |
| `@dwydev/eui/management` | 配置中心与字段编辑（`#/play/management`）、公告管理（`#/play/announcements`） |
| `@dwydev/eui/payment` | 收银台、订单状态和取消流程 |
| `@dwydev/eui/kit` | 沿用请求、日期、存储等非 UI 能力 |

认证、配置、支付组件均由宿主传入接口。不要从旧 UI 入口引入组件或旧主题。上游属性兼容的更新由基础库吸收，破坏性接口变更需在组合组件中适配并验证消费项目。

### 同步官方组件与主题

shadcn-vue 以源码分发。重装依赖不会拉取上游组件和主题。基础库维护者先比较已接入项的差异，审核后再写入；新组件需单独指定，检查导出和事件透传。更新 Reka UI 等运行时依赖要另查锁文件。验证安装包、浅深主题、浮层与消费页面后再发版。应用升级 EUI 并重新构建后获得兼容改动，新增参数、插槽和破坏性改动依据发版记录接入。

在 `foundations/web/eui` 运行 `pnpm sync:ui --all` 对比已安装组件和主题，加 `--write` 才写入。只检查主题用 `pnpm sync:ui theme`。默认配色来自 [官方主题注册表](https://github.com/unovue/shadcn-vue/blob/dev/apps/v4/registry/themes.ts) 的 Neutral 与 Blue。应用业务状态色独立管理。升级后运行 `node --test tests/sync-ui.test.mjs`。

在 `foundations/web/eui` 运行 `pnpm sync:ui button` 预查变化。确认后运行 `pnpm sync:ui button --write`，检查 Git 差异并回归。可指定多个组件，已有共享依赖须显式指定才更新。生成器拒绝覆盖未提交的目标改动，不自动删除文件或安装依赖。更新 `sidebar-07` 只替换原稿，需单独核对业务布局。主题变量与依赖升级单独审查。

检查明暗预设、移动端、焦点、插槽和原消费代码。运行 `pnpm test`、`node --test cloud/*/*.test.mjs`、`pnpm build` 和 `node scripts/smoke-admin.mjs`。通过后随 EUI 一起发布。

从 4.1.0 起，自定义设密表单可从 `@dwydev/eui/auth/account` 导入 `EPasswordFields` 和 `createPasswordRules`。将 `EAuthCapabilities` 插槽的 `passwordPolicy` 传入字段的 `policy`，并用 `createPasswordRules(() => passwordPolicy, () => form.password)` 生成 EForm 规则。旧密码仅在修改已有密码时启用 `requireCurrentPassword`。宿主负责提交、会话校验和关闭时清空明文。

## EUI 4 按需接入

只安装 `@dwydev/eui`，所有子入口共享同一个版本。移除旧的四个独立依赖，分页改从 @dwydev/eui/admin/composables 导入，其余子路径接到对应新入口。按实际使用的模块安装 peer，工具入口需要 axios、dayjs，后台路由需要 vue-router。

- 基础组件从 `@dwydev/eui` 具名导入。工具、后台、认证和支付分别从 `@dwydev/eui/kit`、`@dwydev/eui/admin`、`@dwydev/eui/auth`、`@dwydev/eui/payment` 按需导入。工具项目不加载主题。
- 不用 app.use(EUI) 全量注册，不在公共入口遍历组件、聚合导出或预加载全部模块。仅类型引用使用 import type。后台、账户、收银台和图表按路由或实际操作动态导入，避免通过公共布局提前引用。
- UI 应用根部接入 EConfigProvider，Tailwind 之后只引入一次 `@dwydev/eui/theme`。所有模块复用主题，不另引业务 CSS，不额外扫描整个 node_modules 或 dist。统一主题包含公共样式和扫描生成的工具类，JS 摇树不会自动删除这些 CSS。
- 生产构建检查首屏静态依赖、异步分块和 CSS 的 gzip 体积。仅按钮页面不得带入后台、认证、支付或工具模块，纯工具入口不得带入 UI 和主题。升级前后比较同一页面，发现首屏增加要定位具体导入链。


`<EExpandableText :text="description" :rows="2" />` 适用于简介和摘要，保留换行，超出指定行数时在末尾显示「…展开」。默认两行。通过 EConfigProvider 的 expandText、collapseText 设置操作文案。

当前源码需要 Vue ^3.5.47。升级时请同步更新应用依赖和锁文件。

业务组件从 `@dwydev/eui` 导入。ECodeBlock 用 code 传入原文，可选行号、行标记、Diff 和 line 插槽。ETrace 以 items 描述步骤，detail 插槽展示日志。EAttachment 沿用 UploadFile，操作通过事件交给页面。EQuestionnaire 用 questions 和 v-model 收集答案。EFileTree 用 data 和 v-model 选择文件。示例见 Playground 的「业务」分组。

Vue 3 组件库，基于 Reka UI、Tailwind CSS 4 和 vee-validate。应用根节点必须配置 `EConfigProvider`；样式接入见仓库 `docs/eui-integration-guide.md`。

ETable 开启 `selectable` 后默认显示 48px 居中复选框，表头只切换当前页。需要表头文字时传入 `selectAllLabel="全选"`，跨页合并由调用方处理。

## 图表与动效

| 入口 | 组件 | 安装 |
| --- | --- | --- |
| `@dwydev/eui` | `ETransition`，预设 `fade`、`slide-up`、`scale` | 基础安装即可 |
| `@dwydev/eui/charts` | `ELineChart`、`EBarChart`、`EDonutChart` | `pnpm add @unovis/vue@1.8.1 @unovis/ts@1.8.1` |
| `@dwydev/eui/motion` | `EMotionList`，按稳定 ID 动画化增删与重排 | `pnpm add motion-v@2.13.0` |

图表沿用 EUI 的图表色板与浅色、深色主题，可展开数据明细。更复杂的图种、手势和动画编排可在业务页直接导入 Unovis 或 Motion for Vue。完整示例见 `docs/eui-integration-guide.md`。

## 5.x 日期与时间（未发布）

根入口的 `EDatePicker` 使用 Calendar 和 Popover，按本地日期读写 `YYYY-MM-DD`。`ETimePicker` 使用 Popover 和 ToggleGroup，读写 `HH:mm`，秒级步长使用 `HH:mm:ss`。日期的 `step` 按天计算，起点为 `min` 或 1970-01-01。时间的 `step` 使用正整数秒，默认 60，不支持小数秒。

两者支持手输、点击图标或 Alt + ↓ 打开面板。输入不完整、越界或不可选时不更新模型。开启 `clearable` 后清空返回 `undefined`。输入框已改为文本类型，自动化测试请按标签定位。记录筛选 `ERecordPeriod` 清空任一端时会发出 `update:range`，值为 `null`。

## 日期选择器国际化（旧版）

`EDatePicker` 默认占位为「请选择日期」，区间为「开始日期 至 结束日期」。在 `EConfigProvider.locale` 中局部覆盖 `datePickerPlaceholder`、`datePickerStartPlaceholder`、`datePickerEndPlaceholder`、`datePickerRangeSeparator` 即可统一文案，运行期切换立即生效。单日、月、年模式共用 `datePickerPlaceholder`。

```vue
<EConfigProvider :locale="{
  name: 'en-US',
  datePickerPlaceholder: 'Pick a date',
  datePickerStartPlaceholder: 'Start date',
  datePickerEndPlaceholder: 'End date',
  datePickerRangeSeparator: 'to',
}">
  <EDatePicker />
  <EDatePicker type="daterange" />
</EConfigProvider>
```

`locale.name` 仅控制日历月份、星期等日期格式，不自动翻译文案。组件显式传入的 `placeholder`、`startPlaceholder`、`endPlaceholder`、`rangeSeparator` 优先于全局配置，包括空字符串；分隔符同时用于占位和已选区间。

## 表单对话框（≥2.7.0）

给 `EForm` 设置页面内唯一 `id`，用 `EFormDialog` 的 `form` 关联。默认确认按钮通过原生 `submit` 进入 `EForm` 校验，业务只处理 `EForm` 的 `@submit`。`id` 是透传至原生 `<form>` 的属性，不是新增的 `EForm` prop。

以下组件由调用方传入异步 `save` 函数；成功后关闭，失败保留输入。`loading` 由业务维护，提交函数仍需防重入，以覆盖键盘或程序触发表单提交。

```vue
<script setup lang="ts">
import { computed, reactive, ref, useId } from 'vue'
import { z } from 'zod'
import { EAlert, EButton, EForm, EFormDialog, EFormItem, EInput } from '@dwydev/eui'

/** 保存回调由业务提供；请求失败应 reject，组件保留表单并展示错误。 */
const props = defineProps<{ save: (values: Record<string, unknown>) => Promise<void> }>()
const open = ref(false)
const loading = ref(false)
const error = ref('')
// 同一页面可挂载多个实例，关联 id 必须唯一。
const formId = useId()
const model = reactive({ name: '' })
const rules = z.object({ name: z.string().trim().min(1, '请输入名称').max(64, '最多 64 个字符') })
const confirmDisabled = computed(() => model.name.trim().length === 0)

/** EForm 仅在校验通过后触发；按钮禁用不能替代业务提交防重入。 */
async function handleSubmit(values: Record<string, unknown>) {
  if (loading.value) return
  loading.value = true
  error.value = ''
  try {
    await props.save(values)
    open.value = false
  } catch (cause) {
    error.value = cause instanceof Error ? cause.message : '保存失败'
  } finally {
    loading.value = false
  }
}
</script>

<template>
  <EButton @click="open = true">编辑</EButton>
  <EFormDialog
    v-model:open="open"
    title="编辑名称"
    description="保存后立即生效"
    :form="formId"
    :loading="loading"
    :confirm-disabled="confirmDisabled"
    confirm-text="保存"
  >
    <EAlert v-if="error" variant="destructive" :title="error" />
    <EForm :id="formId" :model="model" :rules="rules" @submit="handleSubmit">
      <EFormItem label="名称" prop="name" required>
        <EInput v-model="model.name" :maxlength="64" :disabled="loading" />
      </EFormItem>
    </EForm>
    <template #footer-leading>
      <EButton type="button" variant="ghost" :disabled="loading" @click="model.name = ''">
        清空
      </EButton>
    </template>
  </EFormDialog>
</template>
```

- `description`：提供对话框说明与可访问描述。
- `confirmDisabled`：仅禁用默认确认按钮，取消与关闭仍可用；业务规则由调用方决定。
- `footer-leading`：在默认取消、确认按钮前追加操作。完整 `footer` 插槽仍会覆盖全部默认 footer，包括 `footer-leading`；自定义按钮的禁用、loading 和提交关联由调用方负责。
- `loading`：禁用默认确认、取消，并阻止 X、Esc、遮罩关闭；父组件仍可主动设置 `open=false`。
- 设置 `form` 后不派发 `confirm`，不要同时把保存函数绑定至 `@confirm`。不要用原生 `form.submit()` 绕过 submit 事件与校验；程序触发使用关联表单的 `requestSubmit()`。

### 兼容旧用法

不传 `form` 时，默认确认按钮保持 `type="button"` 并派发 `confirm`；已有 `@confirm` 处理函数可以继续手动调用 `EForm` 的 `validate()`。`loading` 或 `confirmDisabled` 为真时不会派发 `confirm`。迁移至原生表单关联时，将保存逻辑移至 `EForm @submit`，移除旧 `@confirm` 提交绑定。
