# EUI React 组件封装核查

## 迁移结果

foundations/web/eui-react/upstream.json 记录本次 shadcn CLI 生成的 55 个官方文件。业务只使用 EUI 公开入口。维护和升级见 foundations/web/eui-react/README.md。

| 范围 | 当前实现 |
| --- | --- |
| 控件 | 单选复用 Select，搜索和多选复用 Combobox，自动补全组合 Base UI Autocomplete 与官方 Combobox 子组件 |
| 日期 | Popover 和 Calendar 负责浮层和日历，EUI 映射本地日期、区间和字段值。时间仍使用官方 Input 的 time 类型 |
| 场景 | Dialog、AlertDialog、Sheet、Drawer、Form 和 Table 等负责交互，EUI 处理配置、校验、提交和数据组合 |
| 展示 | Carousel 基于 Embla，Chart 基于 Recharts，TooltipProvider 在应用入口统一挂载 |
| 扩展 | 评分、树、穿梭、上传校验、登录与支付等保留 EUI 组合逻辑。官方文件指纹验证只覆盖生成目录 |

## 迁移前历史清单

以下逐项记录用于追溯迁移原因，原结论和待办仅对应迁移前代码。

2026-12-17 · @dwydev/eui-react 0.1.0 本地构建 · Admin 不在本次范围

核对打包后的根入口、auth、payment、charts、motion，按 E 前缀的公开组件去重，共 93 项。core 是工具入口。useToast、useTheme 在 EConfigProvider 下说明。清单与实际导出逐项比对，无遗漏和重复。

**迁移前结论**　当时不是整套 shadcn/ui 的薄封装。源码直接使用 Radix、cmdk、原生元素和自写逻辑。使用相同依赖也不能证明交互、键盘、无障碍或样式等价。EUI 扩展应保留已有配置能力，优先把基础交互交回对应的上游组件。

## 对照依据

- 以 [shadcn/ui New York v4 官方注册表](https://ui.shadcn.com/r/styles/new-york-v4/registry.json) 的 Radix 体系为基准。截图中的 Base UI 与本库采用的 Radix 实现可以有差异，原来的浏览器日期面板与这两种实现都不同。
- [日期选择器](https://ui.shadcn.com/docs/components/radix/date-picker) 组合 Popover 与 Calendar。[上游 Calendar](https://ui.shadcn.com/r/styles/new-york-v4/calendar.json) 依赖 React DayPicker。本次使用 [react-day-picker 10.0.3](https://github.com/gpbl/react-day-picker)，MIT，GitHub Stars 6867，查询日 2026-12-17。
- 对照 [Drawer](https://ui.shadcn.com/r/styles/new-york-v4/drawer.json)、[Carousel](https://ui.shadcn.com/r/styles/new-york-v4/carousel.json)、[Input OTP](https://ui.shadcn.com/r/styles/new-york-v4/input-otp.json)、[Resizable](https://ui.shadcn.com/r/styles/new-york-v4/resizable.json)、[Select](https://ui.shadcn.com/r/styles/new-york-v4/select.json)、[Combobox](https://ui.shadcn.com/r/styles/new-york-v4/combobox.json)、[Alert Dialog](https://ui.shadcn.com/r/styles/new-york-v4/alert-dialog.json)、[Chart](https://ui.shadcn.com/r/styles/new-york-v4/chart.json) 等组件源码和项目的实际导入。
- 分类按每个组件最主要的差异归一，属于源码审查结果。基础构成相近不代表功能完整。场景组合也可能含需要调整的底层交互，例如关单确认。

## 使用其他实现代替上游交互（8）

| 组件 | 实现与差异 | 仓内源码 |
|---|---|---|
| ECarousel | Carousel 使用 Embla。当前手写索引、前后按钮和键盘切换，未接入拖动与 Embla 插件。 | [foundations/web/eui-react/src/controls/navigation.tsx](../foundations/web/eui-react/src/controls/navigation.tsx) |
| EDrawer | Drawer 使用 Vaul。当前是底部 Dialog，缺少拖动关闭和吸附点。 | [foundations/web/eui-react/src/scenes/dialogs.tsx](../foundations/web/eui-react/src/scenes/dialogs.tsx) |
| EConfirmDialog | Alert Dialog 使用 AlertDialog。当前走普通 Dialog 和空表单，角色、默认焦点与外部点击行为不同。 | [foundations/web/eui-react/src/scenes/dialogs.tsx](../foundations/web/eui-react/src/scenes/dialogs.tsx) |
| EResizable | Resizable 使用 react-resizable-panels。当前手写指针和方向键，只支持两栏水平分割。 | [foundations/web/eui-react/src/scenes/layout.tsx](../foundations/web/eui-react/src/scenes/layout.tsx) |
| EPinInput | Input OTP 使用 input-otp。当前是单个数字输入框，未接入分格、焦点和粘贴处理模型。 | [foundations/web/eui-react/src/controls/groups.tsx](../foundations/web/eui-react/src/controls/groups.tsx) |
| ESelect | 所有模式都走 Popover + cmdk。普通单选未使用 Radix Select，搜索模式也未使用当前 registry 的 Base UI Combobox。多选、远程搜索和清空是应保留的 EUI 能力。 | [foundations/web/eui-react/src/controls/ESelect.tsx](../foundations/web/eui-react/src/controls/ESelect.tsx) |
| EAutocomplete | 可自由输入，选项由浏览器 datalist 绘制。与可编辑 Combobox 不同，弹层外观仍受平台控制。 | [foundations/web/eui-react/src/controls/fields.tsx](../foundations/web/eui-react/src/controls/fields.tsx) |
| EChart | Chart 使用 Recharts。当前单序列 SVG 只提供柱、线及基础说明，未接入 Recharts 提示、图例和组合图。 | [foundations/web/eui-react/src/charts.tsx](../foundations/web/eui-react/src/charts.tsx) |

## 沿用基础实现，但公开参数或组合能力受限（17）

| 组件 | 实现与差异 | 仓内源码 |
|---|---|---|
| EButton | 原生 button 加 CVA，保留 loading，默认 type 为 button。缺少官方 asChild，不能直接把链接作为按钮根节点。 | [foundations/web/eui-react/src/controls/inputs.tsx](../foundations/web/eui-react/src/controls/inputs.tsx) |
| EBadge | 固定 span，变体由库定义，未提供 Slot 组合入口。 | [foundations/web/eui-react/src/controls/display.tsx](../foundations/web/eui-react/src/controls/display.tsx) |
| ECheckbox | Radix Checkbox 使用布尔接口，无法完整传入和回传 indeterminate。 | [foundations/web/eui-react/src/controls/inputs.tsx](../foundations/web/eui-react/src/controls/inputs.tsx) |
| ESlider | Radix Slider 被约束为单个数字、单个 Thumb，缺少多滑块范围。 | [foundations/web/eui-react/src/controls/inputs.tsx](../foundations/web/eui-react/src/controls/inputs.tsx) |
| EAccordion | Radix Accordion 固定 single 和 collapsible，不能多项展开。 | [foundations/web/eui-react/src/controls/display.tsx](../foundations/web/eui-react/src/controls/display.tsx) |
| EProgress | Radix Progress 限定数字值和固定量程，未透传 max 与不确定进度。 | [foundations/web/eui-react/src/controls/display.tsx](../foundations/web/eui-react/src/controls/display.tsx) |
| ETabs | Radix Tabs 由 items 生成，未开放方向和手动激活模式。 | [foundations/web/eui-react/src/controls/display.tsx](../foundations/web/eui-react/src/controls/display.tsx) |
| ENavigationMenu | Radix NavigationMenu 只接收一、二级配置，任意导航内容无法直接组合。 | [foundations/web/eui-react/src/controls/navigation.tsx](../foundations/web/eui-react/src/controls/navigation.tsx) |
| EDropdown、EContextMenu、EMenubar | 对应 Radix 菜单。当前配置主要承载操作项，未完整暴露子菜单、单选组和复选项。 | [foundations/web/eui-react/src/scenes/overlays.tsx](../foundations/web/eui-react/src/scenes/overlays.tsx) |
| ECalendar、ERangeCalendar、EDatePicker | 本轮已换成 DayPicker 与 Popover。保留单日、本地字符串及范围选择。未透传所有 DayPicker 参数，如多月显示、自定义月份标题。 | [foundations/web/eui-react/src/scenes/calendar.tsx](../foundations/web/eui-react/src/scenes/calendar.tsx) |
| EDialog、ESheet | 共用 Radix Dialog 及焦点管理。标题、关闭和容器由 Panel 固定，Sheet 底部交给 Drawer，不能完整选择四边。 | [foundations/web/eui-react/src/scenes/dialogs.tsx](../foundations/web/eui-react/src/scenes/dialogs.tsx) |
| EScrollArea | 使用 Radix ScrollArea，固定渲染纵向滚动条，未开放横向滚动条配置。 | [foundations/web/eui-react/src/scenes/layout.tsx](../foundations/web/eui-react/src/scenes/layout.tsx) |

## 基础构成相近，仍需按使用场景核对（30）

| 组件 | 实现与差异 | 仓内源码 |
|---|---|---|
| EInput、ETextarea、ESpinner | 原生输入和文本域、Lucide 加载图标。与官方基础构成相近。 | [foundations/web/eui-react/src/controls/inputs.tsx](../foundations/web/eui-react/src/controls/inputs.tsx) |
| ESwitch、ERadio | Radix Switch 和 RadioGroup，增加标签与选项映射。单选值字符串化后必须唯一。 | [foundations/web/eui-react/src/controls/inputs.tsx](../foundations/web/eui-react/src/controls/inputs.tsx) |
| ECard、EEmpty、EAlert、EKbd、ESkeleton | 语义 HTML 与样式组合，卡片、空态、提示支持常用内容配置。 | [foundations/web/eui-react/src/controls/display.tsx](../foundations/web/eui-react/src/controls/display.tsx) |
| ESeparator、EAvatar | Radix 分隔线、头像和缺省展示。 | [foundations/web/eui-react/src/controls/display.tsx](../foundations/web/eui-react/src/controls/display.tsx) |
| EHeading、EText、EBreadcrumb、EItem | 排版、路径链接和内容行用语义 HTML，路径项按配置生成。 | [foundations/web/eui-react/src/controls/content.tsx](../foundations/web/eui-react/src/controls/content.tsx) |
| EButtonGroup、EInputGroup、EToggle、EToggleGroup | 分组样式、前后缀及 Radix Toggle 系列，保留切换和单选、多选。 | [foundations/web/eui-react/src/controls/groups.tsx](../foundations/web/eui-react/src/controls/groups.tsx) |
| ELabel、EField、ENativeSelect | 原生标签、字段错误及 select。Native Select 明确使用浏览器菜单，区别于普通 ESelect。 | [foundations/web/eui-react/src/controls/fields.tsx](../foundations/web/eui-react/src/controls/fields.tsx) |
| EAspectRatio、ECollapsible | 使用 Radix AspectRatio 和 Collapsible，标题作为触发器。 | [foundations/web/eui-react/src/controls/media.tsx](../foundations/web/eui-react/src/controls/media.tsx) |
| EPopover、ETooltip、EHoverCard、ECommand | Radix 浮层、提示和预览，命令面板走 cmdk。快捷键文本不负责绑定。 | [foundations/web/eui-react/src/scenes/overlays.tsx](../foundations/web/eui-react/src/scenes/overlays.tsx) |
| ETimePicker | 保留 Input type=time。时间录入沿用平台控件，浏览器面板不随主题切换。 | [foundations/web/eui-react/src/scenes/files.tsx](../foundations/web/eui-react/src/scenes/files.tsx) |

## EUI 场景组合及自有能力（38）

| 组件 | 实现与差异 | 仓内源码 |
|---|---|---|
| EForm、EFormDialog | 配置驱动的字符串字段和异步提交。不是 React Hook Form 的透传入口，不应替换调用方的提交与校验约定。 | [foundations/web/eui-react/src/scenes/dialogs.tsx](../foundations/web/eui-react/src/scenes/dialogs.tsx) |
| ETable、EPagination | 语义表格、本地排序、行选择和受控页码。服务端分页与业务请求由应用提供。 | [foundations/web/eui-react/src/scenes/table.tsx](../foundations/web/eui-react/src/scenes/table.tsx) |
| EStatistic、EDescriptions | 指标展示与描述列表。 | [foundations/web/eui-react/src/controls/content.tsx](../foundations/web/eui-react/src/controls/content.tsx) |
| ETagsInput、EMention、EQuestionnaire | 标签增删、提及过滤与问卷答案由 EUI 管理。 | [foundations/web/eui-react/src/controls/fields.tsx](../foundations/web/eui-react/src/controls/fields.tsx) |
| ENumberField | 数字输入和步进按钮，保留浏览器数值约束。 | [foundations/web/eui-react/src/controls/groups.tsx](../foundations/web/eui-react/src/controls/groups.tsx) |
| EImage、EColorPicker、EExpandableText、ECodeBlock | 图片错误态、系统颜色选择、截断及代码复制。颜色面板由操作系统绘制。 | [foundations/web/eui-react/src/controls/media.tsx](../foundations/web/eui-react/src/controls/media.tsx) |
| ETimeline、EStepper、ERate | 时间线、步骤与评分。后两者分别基于 Tabs 和 RadioGroup。 | [foundations/web/eui-react/src/controls/navigation.tsx](../foundations/web/eui-react/src/controls/navigation.tsx) |
| EAttachment、ETrace、EWatermark | 文件动作、过程记录、可见水印。文件操作由应用提供。 | [foundations/web/eui-react/src/controls/records.tsx](../foundations/web/eui-react/src/controls/records.tsx) |
| EUpload | 原生文件选择、类型和尺寸校验，不代替上传服务。 | [foundations/web/eui-react/src/scenes/files.tsx](../foundations/web/eui-react/src/scenes/files.tsx) |
| EAffix、EInfiniteScroll | CSS 吸附和 IntersectionObserver 加载。 | [foundations/web/eui-react/src/scenes/layout.tsx](../foundations/web/eui-react/src/scenes/layout.tsx) |
| ETree、EFileTree、ETreeSelect、ECascader、ETransfer | 树、弹层、级联和穿梭场景，继承 ESelect 等底层组件表现。 | [foundations/web/eui-react/src/scenes/trees.tsx](../foundations/web/eui-react/src/scenes/trees.tsx) |
| EConfigProvider | 主题由 Zustand 管理。useToast 走 Radix Toast 单条通知，不等于官方 Sonner 的堆叠队列、动作和 Promise 能力。 | [foundations/web/eui-react/src/provider.tsx](../foundations/web/eui-react/src/provider.tsx) |
| EAccountLogin、ERegisterPage、EPasswordResetPage、EAccountSettings、EApiKeyPage | 账户流程由 EUI 组合控件，宿主提供接口和权限。 | [foundations/web/eui-react/src/auth.tsx](../foundations/web/eui-react/src/auth.tsx) |
| EPaymentStatus、EPaymentCashier、EPaymentDialog | 订单展示、回对和关闭流程。关闭确认仍调用 window.confirm，界面由浏览器绘制。 | [foundations/web/eui-react/src/payment.tsx](../foundations/web/eui-react/src/payment.tsx) |
| EReveal | 进入视口时淡入，遵循减少动态效果设置。 | [foundations/web/eui-react/src/motion.tsx](../foundations/web/eui-react/src/motion.tsx) |

## 保留特性的修正顺序

1. 先处理用户能直接感知的差异。日期弹框和表单日期入口已改为同一套日历。下一批优先核对抽屉手势、轮播拖动、确认框焦点和普通单选键盘行为。原生日期字段仅用于表单约束及提交。
2. 变更前锁定既有 value、defaultValue、onChange、禁用、清空、表单序列化与键盘契约。保留远程搜索的取消、乱序保护以及异步提交的重复点击保护。新增上游能力时沿用同一个 E 入口，避免另造平行组件。
3. 业务模块只调用 E 控件。账户、支付、上传的服务端规则与页面手势分开验证。系统文件对话框属于平台能力，和可由库管理的浮层分别处理。
4. 后续每项调整对照官方示例与实际安装包，验证焦点、键盘、触屏、受控与非受控、窄屏、深色、无障碍及首屏体积。

本轮只变更日期相关实现，其他差异尚未修正。日期已实测切月、选取、回显、焦点返回和清空。其余组件未逐项进行跨浏览器交互验收。
