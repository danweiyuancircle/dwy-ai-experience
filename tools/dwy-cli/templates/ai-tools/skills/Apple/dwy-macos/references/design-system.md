# Mac 设计规范与组件复用

## Mac 组件组合与可选页面模板（AppleAppKit 5.1.3）

macOS 5.1.0 起，一级切换用 `ESegmented`，二级分类用 `EUnderlineTabs(Text("分类"), selection: $selection)`，内容传带唯一 `.tag` 的标签。弹窗默认等宽，紧凑布局传 `layout: .content`。示例见 `UnderlineTabsExample.swift`。

列宽由主题预设。需要与详情栏共享断点时传 `minimumColumnWidth`（含内边距）。原图使用 `iconStyle: .original`，自行指定图像尺寸。`ECardItem` 的 `label` 可放状态和地址，独立操作只放 `actions`。全页状态用 `.page(maxContentWidth:)`，默认 480 pt。多栏工作区由宿主安排导航和尺寸，内嵌 `EBusinessSettingsPanel` 或设置分组。

先按用户任务确定信息层级、导航、列数和主操作。核对项目锁定版本，优先组合该版本的控件和容器。整页模板可选，只有标题、滚动和操作区都适合时才采用。需要独立分栏、固定工具区或不同阅读顺序时，业务层自行布局。示例目录为 `foundations/apple/packages/macOS/eplayground/Fixtures/`。

自定义内容读取 `@Environment(\.eControlTheme)`。卡片和分组取 `cardRadius`、`spacing.cardInset`，字段取 `fieldRadius`，页面取 `spacing.pageInset`，分区取 `spacing.section`。已有容器负责的内边距、底色和描边只画一次。独立窗口和 `NSHostingView` 沿用主窗口的主题与字号偏好。

| 场景 | 可选组合 | 示例 |
|---|---|---|
| 浏览、查找与管理 | `EManagementPage(title:)` 正文放 `ECardGrid` 或 `ESettingsGroup`。可选 `tools` 插槽先放搜索框 `ESearchField`，再平铺 `ESegmented`、菜单或按钮。搜索占余宽，其他控件按内容宽度排列，放不下自动换行。可省略搜索。标题旁的页级操作放 `actions`。List 或 Table 用 `layout: .fill`，固定操作放 `footer`。 | ManagementPageExample.swift |
| 独立编辑 | `EEditorPage(title:subtitle:)` 正文放 `EField`，actions 依次放取消、保存。默认 640pt 宽度上限，可通过 maxContentWidth 调整、滚动表单和固定操作区。弹窗继续用 `ESheet`。 | EditorPageExample.swift |
| 空白、加载、失败 | `EStateView(...).page()` 独占区域，短内容居中、长说明滚动。已有标题或筛选时内嵌 `EStateView`，保留清空筛选或重试入口。 | StateViewExample.swift |
| 设置与属性 | `ESettingsPage(maxContentWidth: 640)` 内依次放 `EPageHeader`、`ESettingsGroup`。逐项启停用 `ESettingsRow.toggle`，只读属性用 `ELabelValue`。 | SettingsPageExample.swift |

需要摘要时用 `ECardGrid(.summary)`，靠图像辨认时用 `ECardGrid(.tile)`，批量对比和多选可用列表或表格。整卡主操作与 `ECardItem` 的悬浮 actions 分开，键盘聚焦和 VoiceOver 同样可用。逐行开关常驻。见 CardGridExample.swift 和 CardItemExample.swift。

沿用主题间距、标题层级和按钮角色。不要在模板内再套整页滚动、重复标题或操作组。交付前检查宽窄窗口、明暗外观、键盘操作、空结果和失败恢复。 功能图标逐个核对当前版本 `foundations/apple/packages/Icons/Lucide.xcassets/lucide-<名称>.imageset`，包括数据驱动的图标名，避免出现问号占位。

## 组件使用细则

- macOS 弹窗使用 `ESheet` 或 `EBusinessSheetHeader` 的 `toolbar` 插槽。复制、分享、帮助等操作直接放入插槽，继承与关闭按钮相同的点击区域和反馈。子组件禁止覆盖 `.eControlPlacement` 或自绘悬停底色。仅系统窗口工具栏使用 `.toolbar`，页内常驻操作组使用 `.contentToolbar`。检查被插槽调用的独立子视图，避免在帮助、复制等共用按钮中写死位置。

- AppleAppKit 2.0.1 起，页内常驻操作组使用 `.eControlPlacement(.contentToolbar)`，次要按钮无边框，沿用主题正文色。窗口工具栏仍用 `.toolbar`。穷举 `EControlPlacement` 的代码补齐新分支。

- 5.1.3 源码的工作区标签使用 `ETabs`。宿主持有标签数组、可选的选中 ID 与页面状态。通过 Playground「组件概览」验证新增、关闭、首项固定和溢出切换。

- 状态文字与图标从主题取色，普通、成功、警告、危险状态使用统一语义。设置行按组呈现，无图标时不占位。字号和密度独立。

- 窗口、菜单栏和设置共享入口注入的主题与外观偏好。
- 标准设置从主窗口呈现附属模态框，沿用系统材质侧栏。菜单栏、齿轮与 ⌘, 共用一个入口。简短说明锚定触发按钮。
- 悬停与选中采用局部反馈，避免整行闪动和夸张回弹。验证键盘焦点与减少动态效果。

- 按实际影响范围阻断操作，取消回调只请求停止，清理结束后再关闭。

- 用系统菜单承载普通子菜单。验证鼠标移入子菜单、键盘操作与菜单关闭后窗口激活，保留辅助功能。

- 弹窗切换加载、结果和错误时验证标题、关闭和底部操作位置不变，长内容仅在正文滚动。
- 评审自定义 `.glass` 或 `.glassEffect` 时，先确认它悬浮在哪块可见内容上，并检查父容器是否把样式传给无关子控件。系统导航、工具栏和 sheet 采用平台外观；表单、列表和弹窗内部操作使用标准控件。分别验证可见外形与命中范围。[Apple HIG · Materials](https://developer.apple.com/design/human-interface-guidelines/materials)

- 先核对项目采用的设计规范、基础库产品及锁定版本。组件满足需求时必须直接复用。抽取时按架构 Skill 区分通用控件、可复用业务与应用窗口状态。
- 规范应明确默认主题、语义 token、主次/危险/忙碌状态、键鼠路径、焦点/窗口归属和可访问性；具体配色与尺寸由项目/基础库文档维护，不硬编码进通用 Skill。
- 窗口、工具栏、控件尺寸、键鼠与焦点采用 macOS 原生行为。系统已有玻璃背景的区域避免重复叠加材质。
- 控件保留原生 ButtonRole、Binding、键盘与可访问名称。尺寸明确区分字形和命中；忙碌时保留名称，危险语义不被品牌 tint 覆盖，focus 与 selected 可共存。
- 并排操作按钮和菜单触发器保持语义配色一致。系统窗口工具栏使用原生整组外观。
- AppleAppKit 3.0.1 起，内容区主次文字和图文按钮共用主题最小高度。5.1.3 源码的图标用 `EIcon("star")` 或 `EButton`，传入 Lucide 名称。内容区和弹窗标题栏的普通纯图标按钮和纯图标菜单默认透明，悬停和按下背景分别使用主题的 colors.hover 和 colors.pressed。
- 执行动作用按钮，列出命令用 Menu，绑定选值用 Picker，显示自定义内容用 popover。
- 公共文案保留原生可本地化类型或 Text/Label builder，库资源使用所属 target 的 bundle。主题使用稳定值配置；Environment、本地化与更新策略按可用的 Apple SwiftUI Skill 查证，不把闭包或高频业务更新塞入全局主题。
- 自绘建议框、popover 和确认呈现需验证滚动裁剪、窗口移动/缩放、屏幕边缘、首次点击、焦点恢复与取消；平台窗/应用生命周期留明确宿主，不由通用控件查找全局首个窗口。

- `ProdBiz` 保持纯逻辑，组件通过值、Binding 和动作回调接入，任务、授权与危险操作语义留在业务层。
- 独立示例只验证公开产品的可用性；最低系统、产物最低版本/架构和实际应用窗口仍分别验收。设计候选与原型不标为稳定组件；不因共享控件升级修改用户数据、全局隐私设置或产品业务权限。

- 选择器的收起标签可限制宽度，菜单项保持完整文案与原生单选勾选。
