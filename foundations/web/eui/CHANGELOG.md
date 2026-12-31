# @dwydev/eui

## 6.0.2 - 2026-12-31

- 修复 copyText 在非本机 HTTP 页面无法复制的问题。没有 Clipboard API 时改用 execCommand，弹窗内和焦点停在密码框时同样可用。浏览器拒绝写入时抛出 DOMException，公开签名不变。EAdminAiKeyCard 和 EApiKeyPage 的复制按钮自动生效。
- ECodeBlock 的复制改为调用 copyText，没有 Clipboard API 时也可复制。
- Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Vue/dwy-vue-appkit/references/ekit/guide.md`

## 6.0.1 - 2026-12-29

- 修复 EDialog 和 ESheet 自动聚焦关闭按钮时出现灰框的问题。鼠标或触屏打开时隐藏焦点环，键盘操作保留焦点提示。ERecordPreview 复用抽屉，自动生效。
- Skill 同步检查：dwy-vue-appkit 无需更新，本次仅变更关闭按钮的焦点样式及上游同步规则，6.x 的导入、属性、事件、主题接入和迁移步骤均未变化。

## 6.0.0 - 2026-12-29

- Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Vue/dwy-vue-appkit/SKILL.md`、`tools/dwy-cli/templates/ai-tools/skills/Vue/dwy-vue-appkit/references/version-resolution.md`、`tools/dwy-cli/templates/ai-tools/skills/Vue/dwy-vue-appkit/references/eui/v6.md`。

- Playground 侧栏的单组件入口在中文名右侧显示英文导出名。EAdminLayout 二级菜单可用 `suffix` 提供辅助文本，默认布局和面包屑不变。

- 破坏性变更：移除 `@dwydev/eui/admin/components` 的 `ESegmentedFilter` 和 `SegmentedOption` 导出。改从 `@dwydev/eui` 导入 `ESegmented` 和类型 `SegmentedOption`，替换模板标签，保留字符串 v-model、options 与 label。无可见标题时传 aria-label。
- `ESegmented` 使用 shadcn-vue Toggle Group 默认外观切换单值，`ETabs` 保留原版 Tabs 外观和内容插槽。账期控件自动复用新单选，调用方式保持不变。

## 5.2.0 - 2026-12-28

- Playground 新增资源目录、公开 API 索引、工具库、图表与动效、扩展示例、后台模板，支持搜索、查看源码和独立预览。仅变更示例站，无需迁移。

- `ETooltip overflow` 新增 `#trigger`，链接可通过 `textRef` 仅在文字截断时展示提示。`@dwydev/eui/admin/components` 中 `EPageTable` 的 stack 模式支持 `#stack-row` 自定义窄屏行内容。

- `@dwydev/eui/admin/composables` 新增 `useLocalList`，为全量数据提供搜索和分页。配置中心合并普通与高级配置，统一在分页表格中查询。

- EPageTable 支持通过 sortState 控制表头升降序，保留服务端行序。可排序表头支持键盘操作。

- EUI Playground 新增标准列表、统计明细、网格列表、数据概览、对象详情、设置表单六个可直接打开的页面模板，沿用现有组件和主题。
- EAdminLayout 支持自定义侧栏内部导航、定位导航、用户区与同行页头操作。顶栏已有标题时移除正文重复标题，未显示顶栏标题的 EAdminShell 保留正文页头。ERecordBoard 将筛选与操作同行排列，ERecordMetric 紧凑显示。EPageTable 允许通过 `#pagination` 替换底部分页内容。
- **破坏性变更** 移除 `@dwydev/eui/admin/components` 的 `ERecordEllipsis`。改从 `@dwydev/eui` 导入 `ETooltip`，将 `<ERecordEllipsis :text="row.name" />` 改为 `<ETooltip overflow :content="row.name" />`。保留 `emptyText`、触发文字的 `class` 和浮层的 `tooltipClass`。默认显示一行，卡片简介传 `:lines="2"`。普通提示继续使用 `content` 和默认插槽。
- 全文浮层支持悬停与键盘预览、点按固定和选中复制。修复展开时单元格额外间距导致的行高变化。
- 新增 ECardGrid、EViewToggle，ECard 支持 header 和 footer。修正后台正文高度传递，窄屏分页保留当前页、前后翻页和每页条数。
- 管理后台的操作列统一使用左对齐的文字按钮，按可用操作动态补位。`@dwydev/eui/admin/components` 新增 ERecordActions 公开导出。配置和公告拆分为独立表格场景，行内可直接编辑。

- 统一管理组件入口与 Playground 的概览卡片。EStatCard 支持主值说明、对照、明细、进度和趋势插槽，EDataOverview 快捷入口改为两列。QuantZone 概览合并为用户、用量和资金三组，趋势与明细联动。

- 新增根入口 EAccountMenu，放入 EAdminLayout 的 footer 即可展示身份切换、个人设置和退出登录。控制台移除重复的顶部切换按钮和个人设置导航，保留原设置地址。

- 列表工具栏统一按下拉筛选、附加筛选、关键词、查询按钮排列，窄容器按组换行。全站流量的统计口径改用下拉框。原放在 `filters` 插槽中的操作按钮请移到表格 `actions` 插槽。修复同组页面切换时侧栏未重新展开的问题。
- 个人设置与控制台共用响应式账号面板，侧栏统一定位当前菜单项。

- 日期和时间选择器改用主题化弹层，支持键盘打开与手输校验。依赖原生 date、time 输入框的选择器需要更新。
- Cloud 示例清空记录日期区间时返回 null，修复旧筛选残留。公开的 `ERecordPeriod` 仍仅在选中完整区间时发送日期对。EAdminLayout 统一固定页头，侧栏和正文独立滚动，保留焦点环空间。
- 将快捷标题和操作移到 ECard，恢复上游 Card 源码。

- Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Vue/dwy-vue-appkit/SKILL.md`、`tools/dwy-cli/templates/ai-tools/skills/Vue/dwy-vue-appkit/references/eui/frontend-page-patterns.md` 和 `tools/dwy-cli/templates/ai-tools/skills/Vue/dwy-vue-appkit/references/eui/eui-design-guide.md`，覆盖模板选择、分页表格、移动端交互及长文本迁移。已同步 `tools/dwy-cli/templates/ai-tools/skills/Vue/dwy-vue-appkit/references/version-resolution.md` 与 `tools/dwy-cli/templates/ai-tools/skills/Vue/dwy-vue-appkit/references/eui/v5.md` 的版本索引与迁移步骤。

## 5.1.0 - 2026-12-23

- 新增独立入口 `@dwydev/eui/ai`，覆盖 shadcn-vue AI Elements 的 21 种组合及附件、纯文本代码块，复用现有主题。Playground 新增 23 个独立示例与综合对话，并补齐开发环境的源码别名。
- Playground 统一主题样式、基础组件、AI 组件与业务基础组件导航，提供主题预览和业务概览。系统演示在新标签页打开。
- Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Vue/dwy-vue-appkit/references/eui/v5.md`，补充 AI 子入口、版本要求、主题和宿主职责，同步版本索引与 Skill 入口。

## 5.0.2 - 2026-12-22

- 移除 `src/blue/` 历史目录层级，将默认主题归位至 `src/theme/{theme,defaults}.css`，并将基础与业务源码分别整理到 `src/{core,ui,forms,management,shell}` 及 `src/{admin/blocks,auth/account-ui,payment/ui}`；同步更新 `@dwydev/eui/theme` 导出目标与 `@source` 扫描路径。
- 上游同步脚本 `scripts/sync-blue.mjs` 及测试更名为 `scripts/sync-ui.mjs`（命令 `pnpm sync:ui`）。
- Skill 同步检查：dwy-vue-appkit 无需更新，本次仅整理包内源码与构建产物路径，所有公开导出入口、主题变量、组件接口及接入方式保持不变。

## 5.0.1 - 2026-12-21

- 修复根入口 `@dwydev/eui` 误将 `useMessage` 与 `useMessageBox` 导出为旧版实现导致模态确认框样式和遮罩缺失的问题，统一由 Blue 实现（`vue-sonner` 与 Reka UI `AlertDialog`）导出。
- `@dwydev/eui/theme` 内置引入 `vue-sonner/style.css`，并补充扫描 `dist/auth` 样式类。
- 修复 `@dwydev/eui/auth` 的 `EAdminLogin` 卡片结构适配 5.0 `ECardHeader`/`ECardTitle`/`ECardDescription`/`ECardContent` 插槽；`@dwydev/eui/auth/api-key` 的 `EApiKeyPage` 与 `EAdminAiKeyCard` 切换至 Blue 实现。
- Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Vue/dwy-vue-appkit/references/eui/v5.md`，注明 5.0.1 起 `@dwydev/eui/theme` 内置 `vue-sonner/style.css`。

## 5.0.0 - 2026-12-21

- 5.0 将 Blue 设为默认实现。4.x 项目可继续锁定原版本。升级时将 `@dwydev/eui/blue` 和 `@dwydev/eui/blue/theme` 分别改为 `@dwydev/eui` 和 `@dwydev/eui/theme`，账号组件从 `@dwydev/eui/auth/account` 导入。
- 根入口导出和组件用法有破坏性变化。ECard 的标题改用 ECardHeader 和 ECardTitle 插槽组合。ECodeBlock、ETrace、EAttachment、EQuestionnaire、EFileTree、ETransition 等不再从根入口导出，依赖这些组件的项目请先完成替换再升级。
- `auth/account` 入口切换到 Blue 账号实现，其他既有子入口保持原路径和 API，新增 `management` 和 `shell` 入口。
- 修复日期配置写入与清空、记录搜索清空按钮、资料卡标题和窄屏截断文本的键盘操作。补齐菜单和切换控件预览。
- Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Vue/dwy-vue-appkit/SKILL.md` 和 `references/eui/eui-blue-admin.md`，移除旧 Blue 别名用法并补充 EUI 5.0 入口说明。

## 4.2.0 - 2026-12-20

- 新增 `@dwydev/eui/blue` 薄封装入口，沿用 shadcn-vue 默认组件结构和交互，仅通过主题变量提供 Blue 配色。
- 新增 Blue 管理、认证、配置和支付业务组件，支持中英文 `EConfigProvider.locale` 配置以及手机端后台表格布局。
- 新增独立 Blue Playground，展示基础组件、业务组件和管理系统的常用形态，管理后台支持父子菜单、查询、筛选、增删改查、分页、详情和确认操作。
- 新增官方主题同步脚本、移动端和国际化回归测试，并同步 Vue AppKit 接入说明。
- Skill 同步检查：已更新 `tools/dwy-cli/templates/ai-tools/skills/Vue/dwy-vue-appkit/SKILL.md` 及 `references/eui/eui-blue-admin.md`。

## 4.1.0 - 2026-12-17

- `@dwydev/eui/auth/account` 新增公开的 `EPasswordFields`、`createPasswordRules` 和 `PasswordRulesOptions`，自定义设密表单可与注册、重置和设置页共用动态密码策略。

## 4.0.0 - 2026-12-17

- 破坏性变更。EKit、EAdmin、EAuth、EPayment 合入 @dwydev/eui，分别改用 /kit、/admin、/auth、/payment 子入口。分页统一改用 /admin/composables，删除旧依赖和独立发布配置。
- UI 只引入 @dwydev/eui/theme，移除后台样式入口与额外扫描配置。按需具名导入，业务页面延迟加载。
- 全部模块统一回归，发布前验证打包后的消费者入口。

## 3.2.0 - 2026-12-16

- 新增 EExpandableText，支持按行折叠纯文本、行尾展开和收起、容器宽度变化后重新排版。默认两行，短文隐藏操作。

## 3.1.1 - 2026-12-16

- ETable 选择列默认宽 48px，表头与行复选框居中，悬停和读屏提示随全选状态变化。固定列选中背景与整行一致。
- 需要保留原有文字时显式传入 selectAllLabel="全选"。

## 3.1.0 - 2026-12-15

- ETable 开启 selectable 时使用 ECheckbox，表头默认显示「全选」，点击文字可选中当前数据。selectAllLabel 传空串可隐藏文字。支持 selectionDisabled 和 rowSelectionLabel。

## 3.0.0 - 2026-12-14

- 修正轮播模板引用和配置注入测试的挂载方式，消除 Vue 警告。

- 破坏性变更：使用方需将共享依赖升级到 Vue ^3.5.47，再更新本包。

- 新增 ECodeBlock、ETrace、EAttachment、EQuestionnaire、EFileTree，支持按需引用和 Vue 插件注册。

## 2.8.1 - 2026-12-06

- 内部图表和日期触发器采用 E 前缀，组件清单只列出公开入口。

## 2.8.0 - 2026-12-06

- 内置成功、警告、信息、错误和身份标签的亮暗主题配色，消息、上传、时间线与确认弹窗复用语义颜色。
- EButton 未指定尺寸时跟随全局配置，显式尺寸优先。
- 新增可选 charts 和 motion 子入口，提供折线图、柱状图、环形图和列表动效。

## 2.7.3 - 2026-11-18

### Patch Changes

- **EMenu**：当前选中项初始化或变化时，自动展开该项所属的菜单分组。用户手动折叠后，菜单保留其选择，直到选中项或菜单数据再次变化。

## 2.7.2

### Patch Changes

- 修复 EFormItem 容器与输入框重复 ID；EInput、ESwitch、ESelect（单选/多选）、ENumberField（两种按钮布局）和 EDatePicker（日期/日期区间/月份/年份）在表单内将标签与校验描述关联到真实交互控件，日期弹层同步保持与触发按钮的名称关联。
- 输入框原生属性和监听器传递到 input，class/style 仍保留根容器；普通输入保留显式拼写检查与自动纠正属性，密码输入（包括明文显示状态）始终关闭这两项；清空和密码操作具备可访问名称、键盘焦点及本地化文案。
- 修复 EForm.clearValidate() 未清除现有错误的问题：显式移除已挂载、未挂载及嵌套字段的当前校验或自定义错误，保留表单草稿和模型值。

## 2.7.1

### Patch Changes

- **EDatePicker**：日期、月份、年份与日期区间的空态文案及区间分隔符接入现有 `EConfigProvider.locale`，默认中文并响应语言包更新；调用方显式传入的文案优先，保留空字符串，选择、清空与日期值格式保持兼容。
- **EToggleGroupItem**：移除可选注入的冗余 `undefined` 默认参数，修复类型声明构建错误，运行行为保持不变。

## 2.7.0

### Minor Changes

- **EFormDialog**：新增 `form`，确认按钮可关联内容区的原生表单，点击与回车统一交由 `EForm` 校验和提交；未传时保留 `confirm` 事件用法。新增 `confirmDisabled`、`description` 和 `footer-leading`，支持详情加载期间禁确认、可访问说明及恢复默认等附加操作，完整 `footer` 插槽继续可覆盖。

### Patch Changes

- **发布产物**：排除声明映射文件，保留运行时、类型声明与主题 CSS。
- **EFormDialog**：提交中禁止 Esc 和遮罩关闭，与取消、关闭按钮保护一致；父组件仍可主动关闭弹层。
- **EInput / ETextarea**：恢复光标前检查原生控件是否支持选区，避免邮箱、数字、日期等输入类型触发 `InvalidStateError`，保留文本和密码输入的光标位置。

## 2.6.1

### Patch Changes

- **ETable 手机横滑**：窄屏默认按单元格内容撑开列宽（`width: max-content` + `table-layout: auto`），容器 `overflow-auto` 左右滑才能看全。此前 `td` 只有 `whitespace-nowrap`、不接列宽，长文本画进邻列，滚动宽度也不含被盖住的字。桌面仍锁在声明列宽内并裁切，避免长文把末列顶出视口

## 2.6.0

### Minor Changes

- **EToggleGroupItem**：开关按钮组子项，桥接 reka-ui `ToggleGroupItem`。此前 `EToggleGroup` 只能容纳布尔 `EToggle`，子项无 `value` 概念，single 模式选中态无法联动，互斥切换控件做不出来。`variant` / `size` 缺省经 provide/inject 继承组配置，并落 `data-variant` / `data-size` 供样式定制

## 2.5.2

### Patch Changes

- **弹框遮罩**：`EAlertDialog`、`EConfirmDialog`、`useMessageBox` 与 `EDialog` 共用 `bg-black/30 backdrop-blur-sm`。2.1.0 只改了 `EDialog`，确认框仍是 `bg-black/80`，同一产品里遮罩深浅不一致

## 2.5.1

### Patch Changes

- **useMessageBox**：关闭时把遮罩和对话框停在淡出终态，等 `animationend` 再移除。先前 `animation-fill-mode: none`，动画结束透明度弹回 1，节点还在就会整框闪一帧

## 2.5.0

### Minor Changes

- **ETable `mobileLayout`**：`'scroll' | 'stack'`，默认 `'scroll'`。`stack` 且 `useEuiMobile()` 时每行改卡片键值（`data-slot="table-stack"`），列全在、长文换行。不藏列。`virtual` / `resizable` / `fixed` / `showSummary` 在该模式下忽略

## 2.4.2

### Patch Changes

- **EDialog / EDrawer**：关闭时等收起动画结束再卸内容。先前默认 `destroyOnClose` 在 `open=false` 同一帧拆掉 body，长表单高度先塌再淡出，看起来像闪屏。卸 overlay 仍交给 reka `unmountOnHide`。

## 2.4.1

### Patch Changes

- **EForm 自定义 validator**：`return true` / `return new Error('…')` / `return '…'` / callback 都收。先前只认 callback，`Error` 对象会被 vee-validate 当成通过，确认密码对不上也不出红字
- **EForm**：显式 `validateOnMount: false`。值变化后栏下出校验（vee-validate `validateOnValueUpdate`）

## 2.4.0

相对 `2.3.0` 的正式线。beta.1–beta.11 细节仍留在下方各段。

### Major Changes

- **删领域组件**：`EAIChat`、`ETimetableGrid`、`EDataPage`（列表页壳未定稿，先去掉）
- **删组件（同一场景）**：`EVirtualTable`（用 `ETable virtual`）、`EInputOTP`（用 `EPinInput` + `otp`）、`EChartContainer`、`useToast`（用 `useMessage`）
- **死代码**：`installComponents`、`@floating-ui/vue`、vite `vaul-vue` external

### Minor Changes

- **useEuiMobile / EConfigProvider.mobileBreakpoint**：共用手机断点（默认 767，对齐 Tailwind `md`）。`EAdminLayout` / `EPagination` / `ETooltip` 走同一处
- **EAdminLayout**：窄屏默认 `mobileMode="drawer"`，侧栏左侧 `ESheet` 覆层。汉堡只切 `mobileOpen`，与桌面 `collapsed` 独立。点菜单后自动关抽屉。`mobileMode="none"` 可关。手机抽屉打开时顶栏 header 槽 `invisible`
- **EPagination**：新增 `mode`（`auto` / `simple` / `full`）。默认 `auto`：窄屏只留上一页 / 当前页 / 下一页
- **ETabs**：横向标签条外包 `overflow-x-auto`
- **ETooltip**：新增 `trigger`（`auto` / `hover` / `click`）。默认 `auto`：窄屏走 Popover 点击
- **ESheet**：新增 `bodyClass`；受控 `open` 本地 v-model 同步；无标题时补 `sr-only` DialogTitle。打开态 overlay / content 用 `EConfigProvider.zIndex`（默认 2000 / 2001）
- **ETable**：排序/行模型接 `@tanstack/vue-table`；`virtual` 接 `@tanstack/vue-virtual`。对外 `TableColumn` / `#cell-*` / `@sort` 不变。数字列宽之和写入表 `minWidth`，去掉 `w-max`
- **useFormField**：接到 `EFormItem` provide（不再要求 vee-validate `<FormField>`）。`EInput` / `ETextarea` 在表单项内补 `aria-invalid` / `aria-describedby`

### Patch Changes

- **reka-ui**：`^2.9.0` → `^2.10.4`。Dialog `unmountOnHide`、DismissableLayer 关闭态忽略 outside pointerdown。未接入 2.10 Alpha `Drawer` / `Rating`
- **EDialog / EDrawer**：`destroyOnClose` 接到 `unmountOnHide`；无 description 时补 sr-only `DialogDescription`
- **EConfirmDialog / EAlertDialog**：显式 `unmountOnHide`
- **ESelect**：多选 `update:modelValue` 兼容 2.10 泛型 `T`
- **EHoverCard**：透传 `enableTouch`
- **EConfigProvider**：透传 `teleportTo`
- **ESheet / EAdminLayout**：Boolean `open` / `mobileOpen` 缺省 `undefined`（`false` 会让非受控开关打不开）。关闭态 `unmountOnHide` 卸 overlay。汉堡 `ignoreOutsideSelector`
- **ECard / EInput**：根节点 `min-w-0`，窄屏作为 flex 子项可收缩
- **EMenu**：父级展开用 Collapsible 回传的 open 值

### 不合并（场景不同）

- `ESheet` 侧向覆盖 vs `EDrawer` 底部抓手
- `EAlertDialog` 阻断确认 vs `EConfirmDialog` 声明式带图标 vs `useMessageBox` 命令式

## 2.4.0-beta.11

### Patch Changes

- **EAdminLayout**：手机抽屉打开时顶栏 header 槽 `invisible`，用户名不再和关闭钮抢角

## 2.4.0-beta.10

### Patch Changes

- **ESheet**：打开态 overlay / content 用 `EConfigProvider.zIndex`（默认 2000 / 2001），压过应用顶栏叠层，避免用户名浮在遮罩上

## 2.4.0-beta.9

### Patch Changes

- **ESheet**：打开态 overlay 提高层级，避免用户名 / CTA 浮在遮罩上
- **ETable**：去掉 `w-max`；数字列宽之和写入表 `minWidth`。宽屏铺满，窄屏横滑，长文案不再把末列挤出视口

## 2.4.0-beta.8

### Major Changes

- **删领域组件**：`EAIChat`、`ETimetableGrid`、`EDataPage`（列表页壳未定稿，先去掉）
- **删组件（同一场景）**：`EVirtualTable`（用 `ETable virtual`）、`EInputOTP`（用 `EPinInput` + `otp`）、`EChartContainer`、`useToast`（用 `useMessage`）
- **死代码**：`installComponents`、`@floating-ui/vue`、vite `vaul-vue` external

### Minor Changes

- **ETable**：排序/行模型接 `@tanstack/vue-table`；`virtual` 接 `@tanstack/vue-virtual`。对外 `TableColumn` / `#cell-*` / `@sort` 不变
- **useFormField**：接到 `EFormItem` provide（不再要求 vee-validate `<FormField>`）。`EInput` / `ETextarea` 在表单项内补 `aria-invalid` / `aria-describedby`；表单外返回 null

### 不合并（场景不同）

- `ESheet` 侧向覆盖 vs `EDrawer` 底部抓手
- `EAlertDialog` 阻断确认 vs `EConfirmDialog` 声明式带图标 vs `useMessageBox` 命令式

## 2.4.0-beta.7

### Patch Changes

- **reka-ui 2.10 对齐**：`v2.9.10` → `v2.10.4`
  - **EDialog / EDrawer**：`destroyOnClose` 接到 DialogRoot `unmountOnHide`。2.10 默认卸载 overlay；`destroyOnClose=false` 才会保留 DOM
  - **EConfirmDialog / EAlertDialog**：显式 `unmountOnHide`
  - **EDialog / EDrawer / EFormDialog**：无 description 时补 sr-only `DialogDescription`，消 reka 无障碍警告
  - **ESelect**：多选 `update:modelValue` 兼容 2.10 泛型 `T`（dts 不再 TS2322）
  - **EHoverCard**：透传 `enableTouch`（2.10 触控点击打开）
  - **EConfigProvider**：透传 `teleportTo`（2.10 全局 Portal 目标）
  - 未接入 2.10 Alpha `Drawer` / `Rating` 原语（预发布，EDrawer 仍走 Dialog）

## 2.4.0-beta.6

### Patch Changes

- **EAdminLayout / ESheet**：未传的 Boolean `open` / `mobileOpen` 会被编译成 `false`，本地开关永远读不到，汉堡点了抽屉也不开。缺省改为 `undefined`。关闭态 `unmountOnHide` 卸 overlay，避免挡住汉堡。汉堡用 `ignoreOutsideSelector` 避免刚开就被当成 outside 关掉

## 2.4.0-beta.5

### Patch Changes

- **deps**：`reka-ui` `^2.9.0` → `^2.10.4`。2.10.x 无破坏性变更。含 Dialog `unmountOnHide`、DismissableLayer 关闭态忽略 outside pointerdown，减轻抽屉 overlay 挡点击。无 Table 原语，表格逻辑仍在 eui / TanStack

## 2.4.0-beta.4

### Patch Changes

- **ESheet**：`sheet-content` 提到 `z-[51]`，压过同层 overlay，避免抽屉里侧栏菜单点到遮罩。关闭/退场态 overlay 与 content 用 `!pointer-events-none`，盖住 reka 写死的 inline `pointer-events:auto`
- **ETable**：`table` 从 `w-full` 改为 `min-w-full w-max`，列宽作 minWidth。窄屏表比视口宽时容器 `overflow-auto` 可左右滑，不再把列压扁

## 2.4.0-beta.3

### Patch Changes

- **EAdminLayout**：汉堡在 Dialog 外，同一手势会被当成 outside 立刻关抽屉。改为 `pointerdown/click stop` + microtask 再开；触控热区 44px
- **ESheet**：关闭/退场态 overlay 与 content `pointer-events-none`，避免挡住汉堡和页面
- **EMenu**：父级展开改用 Collapsible 回传的 open 值，不再 toggle。手机 pointerdown+click 发两次时不会刚开就关

## 2.4.0-beta.2

### Patch Changes

- **ECard**：根节点 `w-full min-w-0`；header/content/footer `px-4 sm:px-6 min-w-0`。窄屏作为 flex 子项时按容器收缩，不再把「忘记密码」等右对齐文字裁掉
- **EInput**：根与 wrapper 加 `min-w-0`。和定宽按钮并排时（验证码行）输入框收缩，按钮不再被挤出视口

## 2.4.0-beta.1

### Minor Changes

- **useEuiMobile / EConfigProvider.mobileBreakpoint**：共用手机断点（默认 767，对齐 Tailwind `md`）。`EAdminLayout` / `EPagination` / `ETooltip` 都走这一处，避免各写一遍 media query
- **EAdminLayout**：窄屏默认 `mobileMode="drawer"`，侧栏改为左侧 `ESheet` 覆层，不占主栏宽度。汉堡只切 `mobileOpen`，与桌面 `collapsed` 独立。点菜单后自动关抽屉。`mobileMode="none"` 可关
- **EPagination**：新增 `mode`（`auto` / `simple` / `full`）。默认 `auto`：窄屏只留上一页 / 当前页 / 下一页
- **ETabs**：横向标签条外包 `overflow-x-auto`，多 Tab 在窄屏横滑而不是撑开页面
- **ETooltip**：新增 `trigger`（`auto` / `hover` / `click`）。默认 `auto`：窄屏走 Popover 点击，指针设备仍是 hover
- **ESheet**：新增 `bodyClass`；受控 `open` 改为本地 v-model 同步；无标题时补 `sr-only` 的 DialogTitle，满足无障碍

## 2.3.0

### Minor Changes

- **EPagination**: 去掉首页 / 末页双箭头，只留上一页 / 下一页；页码默认 `show-edges`（省略号 + 末页数字）
- **EPagination**: `pageSizes` 由调用方按后端 `page_size` 上限传入，组件不绑定业务限额
- **EDataPage**: 打开每页条数切换，并透传 `pageSizes`

## 2.2.4

### Patch Changes

- **ERadio**: 选中 number 型 option 时保留原始 number 类型 emit（对齐 `ESelect`），不再强制 `String()` 破坏 v-model 契约
- **EHoverCard**: 移除未实现的 `update:open` 空类型契约（组件仍为非受控 Hover）
- **theme**: `@source` 同步扫描 `src`（monorepo 开发 alias 源码时避免 dist 滞后导致 `rounded-*` 等类缺失）
- **焦点环统一**：表单触发器与可聚焦控件对齐 `ESelect` / `EInput` 标准——`ring-[3px] ring-ring/50`，去掉 `ring-offset-*`（offset 会让环与边框分离，窄控件上尤其明显）。
  - 表单触发器：`ECombobox`、`EDatePicker`、`ETimePicker`、`ECascader`、`ETreeSelect`、`EColorPicker`、`ENumberField`
  - 日历单元格：`EDatePicker` 日/范围/月/年格子
  - 其它：`ETagsInput` 激活 chip、`EAIChat` 输入区、`EAlert` / `EAlertDialog` / `EAdminLayout` 关闭与切换按钮、`EDialog` / `EDrawer` / `ESheet` 关闭按钮、`EResizableHandle`

## 2.2.3

### Patch Changes

- GitHub Release 改为只展示当前版本的 changelog 段落，不再附带 full release notes，便于按版本查看真实发布内容。

## 2.2.2

### Patch Changes

- 增加 GitHub Actions OIDC 发布链路测试版本，支持通过 `@dwydev/eui@x.y.z` tag 自动发布到 npm，并同步创建 GitHub Release。

## 2.2.1

### Patch Changes

- **EMenu**: 修复侧边菜单折叠/展开时文字"闪一下"的问题。内层 `<nav>` 改为 `w-full` 跟随父容器宽度（移除自带的 `transition-[width]` 与写死的 `w-14`/`w-56`），消除与 `EAdminLayout` 侧栏的双层宽度动画及宽度错位；菜单项文字加 `truncate`，避免展开动画期间换行回流。现由父容器单层宽度动画 + `overflow-hidden` 形成平滑的幕布式展开

## 2.1.0

### Minor Changes

- **EDialog**: 新增 `showOverlay` prop（默认 `true`），传 `false` 时不渲染背景遮罩层，背景内容完全可见可交互
- **EDialog**: 默认遮罩样式从 `bg-black/80` 调整为 `bg-black/30 backdrop-blur-sm`，降低不透明度并加入背景模糊，弹框打开时背景内容隐约可见

## 2.0.1

### Patch Changes

- **ECheckbox / EToggle / EMenubarCheckboxItem**: 适配 reka-ui v2 v-model API 改名（`checked`/`pressed` → `modelValue`），修复外层 v-model 不更新导致 UI 看似已勾选但状态未同步的问题
- **测试**: 新增 ECheckbox 点击触发 `update:modelValue` 的回归测试

## 1.3.0

### Minor Changes

- 包名从 `@danweiyuan/eui` 迁移至 `@dwydev/eui`，下游需更新 import 路径和 package.json 依赖
- 同步更新全局规则、CLI 模板、playground 文档中的包名引用

## 1.2.13

### Patch Changes

- **EDialog**: body 内部 wrapper padding 从 `px-0.5`（2px）增加到 `p-1`（4px），修复 focus-ring 被裁切
- **ESheet/EDrawer**: body 增加 `py-1` 垂直内边距，防止首尾元素 focus-ring 被 overflow-auto 裁切

## 1.2.10

### Patch Changes

- **安全修复**: useNotification/useMessageBox innerHTML XSS 漏洞，添加 escapeHtml 转义
- **EInput**: password 类型自动设置 autocomplete="off" / spellcheck="false" / autocorrect="off"
- **EPinInput**: mask 默认值改为 true（安全优先）
- **EDialog**: destroyOnClose 默认值改为 true（关闭即销毁，释放内存）
- **EDrawer**: 新增 destroyOnClose prop，默认 true
- **EPopover**: 新增 destroyOnClose prop，默认 true
- 移除 LoginLayout 组件

## 1.2.9

### Patch Changes

- **ESwitch**: 修复 v-model 不生效问题（根因：reka-ui 用 modelValue 而非 checked）
- **EDialog**: flex 布局 + overflow-hidden 解决内容溢出和 focus ring 裁切
- **EUpload**: 新增 maxSize 文件大小限制、内聚图片预览（动画 + ESC 关闭）、友好错误提示
- **ETimePicker**: HH/MM/OK 改为 locale 中文
- **EPagination**: 移除 w-full 避免独占整行
- **EInputGroup**: 内部 input 去除独立边框圆角，focus-within 统一管理
- **ERate**: 统一三种星星状态 DOM 结构防止 hover 抖动
- **ETagsInput**: 输入重复值时显示友好提示
- **EFormItem**: 控件区域 min-h-9 flex 对齐 Switch 等矮组件，子元素 w-full
- **EStepper**: StepperSeparator 移入 StepperItem 内部修复渲染错误
- **EConfigProvider**: defaultLocale 单一源头，merge 而非替换用户 locale

## 1.2.5

### Patch Changes

- 修复 EToast 样式不生效：vue-sonner CSS 通过 theme/index.css 自动引入，消费者无需额外操作

## 1.2.4

### Patch Changes

- 修复 EToast 消费者项目中 toast 不显示的问题：vue-sonner 从 external 改为内联打包，CSS 样式自动包含
- vue-sonner 从 dependencies 移至 devDependencies，消费者不再需要手动安装

## 1.2.3

### Patch Changes

- Toast 组件新增 `useToast` composable 封装，替代直接暴露 vue-sonner 的 `toast` 函数
- 移除 Sidebar 组件（改用 EMenu + EAdminLayout 构建布局）
- EConfigProvider 支持国际化，透传 locale 到 reka-ui
- 修复 DatePicker 月份/年份选择器渲染错误

## 1.2.2

### Patch Changes

- 移除 vaul-vue 依赖，EDrawer 用 reka-ui Dialog 重写，解决 @vueuse/core v10/v14 版本冲突导致 Vite 8 构建失败

## 1.2.1

### Patch Changes

- 主题 CSS 内置 `@source` 指令，消费者 `@import "@danweiyuan/eui/theme"` 后自动扫描组件类名，无需手动配置

## 1.2.0

### Minor Changes — Phase 2+3 组件增强（14 组件，40+ 新特性）

**Phase 2:**

- **Table** — 虚拟滚动、列拖拽调整宽度
- **Tree** — 懒加载 `loadFn`、拖拽排序 `node-drop`、`filterMethod`、`checkStrictly`
- **Cascader** — 懒加载 `loadFn`、多选 + `collapseTags`
- **Tabs** — `closable`、`addable`、`tabPosition`（top/bottom/left/right）
- **Menu** — 路由模式、`uniqueOpened`、`defaultOpeneds`
- **Select** — 远程搜索 `remoteMethod` + `loading`
- **Textarea** — `showWordLimit`、`autoResize` minRows/maxRows

**Phase 3:**

- **Dropdown** — `trigger`（hover/click）、`splitButton` 模式
- **Pagination** — 跳转、`layout` 自定义、`disabled`
- **NumberField** — `precision`、`controlsPosition`（right）、`placeholder`、`readonly`
- **Checkbox** — group 模式 `options`、`border` 样式、`direction`
- **Radio** — `optionType`（button 分段组）、`border`、`size`
- **Dialog** — `destroyOnClose`
- **useNotification** — `onClick` 回调、`closable` 切换

## 1.1.0

### Minor Changes — Phase 1 组件增强（7 组件，25+ 新特性）

- **Select** — 可搜索 `filterable`、多选 `multiple`、`collapseTags`
- **Table** — 固定列（sticky）、可展开行、`rowClassName`、合计行
- **Input** — `showWordLimit` 字符计数、prefix/suffix 插槽定位修复
- **Dialog** — `draggable`、`closeOnClickModal`、`closeOnPressEscape`、`fullscreen`
- **Form** — `inline` 模式、`validateField(name)` API
- **DatePicker** — type 变体（date/daterange/month/year）、`disabledDate`、`shortcuts`、范围模式
- **Upload** — `beforeUpload` 钩子、预览 emit、上传进度条、`autoUpload`、`headers`、`withCredentials`

## 1.0.2

### Patch Changes

- 修复 Transfer 组件：替换 `ref<Set>` 为 `ref<Array>` 解决 Vue 响应性兼容问题
- 修复 Transfer 组件：checkbox 添加 `@click.stop` 防止双次切换
- 修复 Accordion 组件：移除插槽名称中多余的 `panel-` 前缀

## 1.0.1

### Patch Changes

- 修复 EButton click 事件通过 reka-ui as-child 未传播（影响 Dialog、Popover、Dropdown 触发器）
- 修复 EDialog/EPopover/ESheet 与 reka-ui 受控模式的 open 状态管理
- 修复 Toast（vue-sonner）CSS 未加载，toast 不可见
- 统一图标为 LoaderCircle，替换原始 CSS spinner
- 新增 7 种颜色主题预设（Blue、Green、Rose、Orange、Violet、Slate）
- 新增暗色模式支持（`useTheme` composable）
- 修复 15+ 组件 bug（ESelect valueKey/labelKey、EInput iOS Safari、ETabs 非受控模式等）

## 1.0.0

首次发布。89 个 Vue 3 组件，基于 Reka-ui 原语层 + shadcn-vue 设计风格 + Element Plus 式 API。
