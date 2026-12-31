# macOS 设计与组件规范

AppleAppKit 5.3.0 起，警告文字和图标用 `theme.colors.warning`，鲜橙角标背景用 `theme.colors.warningFill`，浅底用 `theme.colors.warningSurface`。`EBadge` 和 `ETag` 传 `tone: .warning` 即可。角标按对比度自动选择黑色或白色数字，标签保留警告色文字。

适用于工具、效率、文档与创作类 Mac 应用。

完整组件目录与交付标准见 `foundations/apple/Docs/UI_FOUNDATION_PLAN.md`；tokens 和配置遵循 `foundations/apple/Docs/DESIGN_TOKENS.md`、`foundations/apple/Docs/DESIGN_CONFIGURATION.md`。本文件负责 Mac 的平台差异，不重复维护另一份全局 token 表。

## 平台目标

- macOS 26.0+、Apple Silicon；新组件直接使用 macOS 26 的原生 API，不添加 macOS 14/15 兼容分支。
- 独立维护 `EMacKit` 的规范、公开接口、展示和测试，不导入 EIosKit。
- 以 ADBox 的桌面表单、工具栏、按钮和菜单为抽取依据；保留原生键鼠、快捷键、窗口与辅助功能语义。
- 与 iOS 共用语义概念，不共用触点数值、布局、导航或弹层生命周期；详见 `foundations/apple/Docs/DESIGN_SYSTEMS.md`。

## 视觉与交互规范

### 主题入口与宿主

- 应用在入口根据用户偏好生成 `EControlTheme`，通过 `.eControlTheme(_:)` 注入。主窗口、设置 sheet、独立创建的菜单栏内容宿主使用同一来源。可随主题变化的组件从当前环境读取语义色、字体和间距；`.standard` 只作为创建主题的起点。
- 应用设置固定从所属主窗口打开单独的模态框，左侧常驻分类，右侧编辑选中分类。切换分类不关闭弹框，关闭后回到原工作区。菜单、齿轮与 ⌘, 共用同一入口。左侧沿用系统材质，右侧为实底内容区。从菜单栏进入时先收起菜单。

### 顶部系统菜单栏

- 以 ADBox 已调好的菜单栏交互为基准。状态图标使用模板图，由系统处理明暗与选中着色。主面板采用标题、可滚动内容和可选固定底部命令；空底栏同时省略分隔线。
- 二级操作锚定触发它的行，同级同时只展开一项。参考 ADBox 的悬停行为：进入行立即展开，移往子菜单时保留 280 ms 的离开宽限。主面板关闭后清除展开项，下次打开从主列表开始。
- 可在菜单中完成的操作留在菜单内；需要主界面或键盘焦点的动作先收起菜单，再交给所属窗口。应用提供业务项目、排序和动作；设备专属尺寸及命令留在 ADBox。

| 维度 | Mac 约定 |
|---|---|
| 内容层 | 日志、终端、表格、文件与镜像正文清晰稳定，不整体透明化 |
| 导航/操作层 | 原生 toolbar 和 sheet 沿用系统外观。自定义浮动材质只作用于悬浮在内容上的控件或操作组。弹窗标题行和表单操作行沿用标准控件。见[共享组件规格](./COMPONENT_SPECIFICATIONS.md#liquid-glass-的适用范围)。 |
| 字号与密度 | 优先系统正文与 controlSize；支持产品字号，不能把 iPhone 大触点直接用于桌面密集工具区 |
| 触点与形状 | 区分字形和命中尺寸；完整按钮背景可点；保留系统焦点，尺寸值应由本端主题集中控制并允许内容撑高 |
| 主次与危险 | primary、secondary、plain 分层；destructive 不能被品牌 tint 淹没；busy 仍保留可访问名称并禁止重复触发 |
| 输入 | 原生文字编辑、IME、自动填充、安全输入和标准编辑快捷键；不在组件里校验设备或命令语义 |
| 键鼠 | hover、press、focus、Tab、Enter/Esc、help、右键、键盘操作菜单；不能用单纯手势代替原生 Button |
| 窗口 | 可缩放、明暗/活动状态、全屏；独立窗首次点击/焦点/环境注入单独处理 |

内容区、页内操作栏、浮动操作和系统工具栏分别声明材质使用场景。基础组件不能修改 NSWindow 的全局 toolbar 策略或应用快捷键登记。

### 窗口工具栏的自适应操作组

单个图标操作沿用 `EToolbarIconItem`。若一组文字和图标操作需要共享一层系统玻璃，将 `eWindowToolbarActions` 放在撑满窗口的内容根视图上。每个窗口独立测量可用宽度，宿主无需监听窗口缩放、复制菜单动作或绘制胶囊。系统负责激活状态、明暗和透明度。不要给子按钮再套玻璃或强制修改标题栏高度。

```swift
content.eWindowToolbarActions(compactBelow: 520, moreTitle: Text("更多"), primary: {
    Button { showInbox = true } label: {
        EBadge(count: unread) { Label("收件箱", lucide: "inbox") }
    }
    .help("收件箱")
    .popover(isPresented: $showInbox) { inbox }
}, leading: {
    if canReset { Button("重置", action: reset) }
}, trailing: {
    Button(action: add) { Label("添加", lucide: "plus") }.help("添加")
})
```

- 宽窗从前到后显示 leading、primary、trailing。宽度低于 compactBelow 时保留 primary 和它的弹层锚点，其他可见动作按原顺序进入更多菜单。两侧都为空时隐藏菜单。520 pt 是示例，项目应按导航区、窗口最小宽度和最长本地化标题确定阈值。
- 两侧传原生 Button，菜单沿用标题、禁用状态和操作。始终需要弹层锚点的按钮放在 primary。独立的操作类别继续用原生 ToolbarSpacer 分开。页内操作行独立布局。
- 用 `EBadge(count:)` 包裹主按钮的 Label。角标叠在图标右上角，工具栏始终保留对称间距。计数为零或负数时隐藏角标，保留 EBadge，让图标与相邻按钮保持原位。超过 99 显示 99+，辅助功能读实际计数。独立工具栏项可直接用系统 badge，整组上的系统角标会落到最末一个操作上。
- 在 macOS Playground 的「窗口与对话框」打开「预览窗口工具栏」，缩放独立窗口，切换重置按钮，验证角标、更多菜单和收件箱弹层。对照 [Apple 的工具栏指南](https://developer.apple.com/design/human-interface-guidelines/toolbars) 和 [AppKit 系统分组说明](https://developer.apple.com/videos/play/wwdc2025/310/)。

## Mac 组件组合与可选页面模板（AppleAppKit 5.3.0）

列宽由主题预设。需要与详情栏共享断点时传 `minimumColumnWidth`（含内边距）。原图使用 `iconStyle: .original`，自行指定图像尺寸。`ECardItem` 的 `label` 可放状态和地址，独立操作只放 `actions`。全页状态用 `.page(maxContentWidth:)`，默认 480 pt。多栏工作区由宿主安排导航和尺寸。应用设置使用独立模态框，工作区内只展示当前对象的属性。

先按用户任务确定信息层级、导航、列数和主操作。核对项目锁定版本，优先组合该版本的控件和容器。整页模板可选，只有标题、滚动和操作区都适合时才采用。需要独立分栏、固定工具区或不同阅读顺序时，业务层自行布局。示例目录为 `foundations/apple/packages/macOS/eplayground/Fixtures/`。

自定义内容读取 `@Environment(\.eControlTheme)`。卡片和分组取 `cardRadius`、`spacing.cardInset`，字段取 `fieldRadius`，页面取 `spacing.pageInset`，分区取 `spacing.section`。已有容器负责的内边距、底色和描边只画一次。独立窗口和 `NSHostingView` 沿用主窗口的主题与字号偏好。

| 场景 | 可选组合 | 示例 |
|---|---|---|
| 浏览、查找与管理 | `EManagementPage(title:)` 正文放 `ECardGrid` 或 `ESettingsGroup`。可选 `tools` 插槽先放搜索框 `ESearchField`，再平铺 `ESegmented`、菜单或按钮。搜索占余宽，其他控件按内容宽度排列，放不下自动换行。可省略搜索。标题旁的页级操作放 `actions`。List 或 Table 用 `layout: .fill`，固定操作放 `footer`。 | ManagementPageExample.swift |
| 独立编辑 | `EEditorPage(title:subtitle:)` 正文放 `EField`，actions 依次放取消、保存。默认 640pt 宽度上限，可通过 maxContentWidth 调整、滚动表单和固定操作区。弹窗继续用 `ESheet`。 | EditorPageExample.swift |
| 空白、加载、失败 | `EStateView(...).page()` 独占区域，短内容居中、长说明滚动。已有标题或筛选时内嵌 `EStateView`，保留清空筛选或重试入口。 | StateViewExample.swift |
| 应用设置 | 从主窗口调用 `.eBusinessSettingsSheet`，用 `EBusinessSettingsPanel` 左侧切换分类、右侧编辑。`ESettingsPage` 仅作局部内容容器，不替代模态框。 | SettingsPageExample.swift、BusinessSettingsPanelExample.swift |

标准设置弹窗用于常规偏好，复杂三栏工作台保留宿主导航并嵌入设置内容。页面标题与操作放不下时，操作换至下一行。表格、可重排列表及自带滚动的正文选择填充模式，避免两层滚动条。

## 跨应用内容与状态

- 按识别方式选择容器。需要摘要时用 `ECardGrid(.summary)`，靠图像辨认时用 `ECardGrid(.tile)`。多列比较、键盘多选或高密度记录优先列表与表格。同一类数据可根据任务切换布局。
- `ECardItem` 的主操作独立于 actions。摘要卡右侧放编辑、信息等纯图标操作，图标卡右上角放单个操作或下拉菜单。指针进入、键盘聚焦或启用 VoiceOver 时显示，普通选中状态不常驻工具。危险操作由宿主确认。
- 逐项启停模板、偏好和菜单条目用 `ESettingsGroup` 与 `ESettingsRow`，开关常驻。只读属性用 `ELabelValue`。编辑表单复用 `EForm`、`EField` 和 `EActionGroup`，空白和失败复用 `EStateView` 并提供下一步操作。

| 阅读或操作任务 | 默认承载 |
|---|---|
| 浏览可独立操作的设备、项目或素材 | ECard 使用 surface 和默认 1pt 的 `colors.border` 描边。整卡单一操作用 `ECard(action:)`，反馈覆盖卡片内边距。含独立控件时用静态卡片。 |
| 扫读任务或密集记录 | 原生 List / Table 管理选择和键盘导航。自定义多操作行 EItemRow 的选中使用 selection，悬停使用 hover，焦点留给内部控件。 |
| 连续阅读、编辑文档或预览作品 | 正文使用稳定底面；编辑器优先使用平台原生滚动和文本选择。属性按组放在检查器。 |

普通浅色默认采用白色主区、冷灰侧栏和浅蓝选中行，不透明强调底使用 #076BE3 配白字。普通深色保留系统蓝，增加对比度时使用高对比蓝色。要跟随系统强调色，在入口设置 `theme.accent = Color(nsColor: .controlAccentColor)`。替换不透明强调色会同时推导 `colors.onAccent`，保留成功、警告和危险状态色。标准正文跟随系统语义字体。通过 `.eControlTheme(.standard, textSize: .small)` 注入字号，小、标准、大相对基准分别为 −1、0、+2 pt。破坏性变更：原 `EBusinessTextSize.extraLarge` 调用改为 `.large`，已存特大偏好按大号读取。通过入口注入 `.eControlTheme(EControlTheme.standard.applyingDensity(.compact))` 可切换布局密度。紧凑、标准、宽松（`.compact`、`.standard`、`.comfortable`）的输入框高度分别为 32、36、40 pt，字号和原生工具栏不随密度变化。品牌应用可覆盖 accent 与 onAccent；普通悬停沿用中性反馈，选中使用独立的 selection。内容区普通纯图标按钮和纯图标菜单默认透明。悬停背景 colors.hover 默认为 7% 的中性前景色，按下背景 colors.pressed 默认跟随文字色的 12% 不透明度。单独设置 colors.pressed 后，修改文字色不会改变按下背景。原生工具栏继续使用系统材质。

在共享 Playground 的“主题与令牌”页，用同一主题查看设备卡、任务列表和带检查器的编辑区。切换明暗外观及非蓝品牌色，核对选中行与相邻悬停行仍可区分；在提高对比度、减少透明度的系统环境中检查正文可读性和焦点可见性。

## 弹层与窗口归属

- 指向入口的 popover / confirmationDialog 关联实际触发按钮或行；列表、toolbar 和自定义坐标须保留来源对象及所属窗口。普通居中 alert 不按箭头锚点处理。
- Mac 不套用 iPhone 的紧凑尺寸 sheet 适配。允许系统选方向时用不指定边的原生重载；指定边时验证窗口移动、缩放和屏幕边缘约束。
- 模态弹框使用系统 sheet / alert，不在页面内叠加模拟模态，不自绘蒙层。呈现方式和验收按 [macOS 弹窗差异](../../../tools/dwy-cli/templates/ai-tools/skills/Apple/dwy-macos/references/presentations.md) 执行。
- 取消、外部点击是否关闭、Enter/Esc、焦点返回及非激活窗首次点击属于明确契约；通用组件不查找应用首个窗口代替真实来源，也不擅自注册全局快捷键。

## 产物级基线与架构验真

- App、扩展、自有 helper、测试目标、本地 Swift 包的部署下限统一 26.0；XcodeGen、构建设置与支持说明一致。高于 26 的 API 仍须可用性判断，不能以当前 SDK 版本推断目标系统可用。
- 构建后回读 App/扩展 Info.plist 的 LSMinimumSystemVersion 和每个相关 Mach-O 的 minos；检查发布包、二进制依赖与自有可执行文件的实际架构均符合 arm64 交付范围。
- SPM library 的平台声明不能代替消费 App/扩展检查。源码声明、产物检查、26 系统启动、实际交互和视觉验收分别记录；不以在 27 上构建或运行代替最低目标系统。

## 组件与实际来源

以下 ADBox 路径相对 ADBox 仓库根；公共落点为基础库 `foundations/apple/packages/macOS/ekit/UI/Design/`。

| 组件族 | ADBox 当前来源 | 目标边界 |
|---|---|---|
| 操作/图标按钮 | `ios/Mac/Chrome/EButtons.swift`、`ios/Mac/Chrome/MacIconButton.swift`、`ios/Mac/Chrome/MacPressStyle.swift` | 主次、标签、role、busy、disabled 与材质集中；锁标和 Pro 门控留业务；不强行统一卡片按压与玻璃按钮 |
| 动作菜单 | `ios/Mac/Features/Session/MacDeviceActionBar.swift`、`ios/Mac/App/MacToolsMenu.swift` 等 | 原生 Menu 内容 builder 保留 Button/Toggle/Section/子菜单；设备动作与工具目录不进入库 |
| 单选/分段 | `ios/Mac/Features/Settings/MacSettingsPane.swift`、`ios/Mac/Features/Apps/MacAppsPane.swift`、`ios/Mac/Features/Logs/MacLogcatPane.swift` 等 | 原生 Picker 绑定与呈现独立；不能用自画菜单丢掉当前值、禁用项或键盘行为 |
| 文本/密码/搜索 | `ios/Mac/Chrome/MacFormField.swift`、`ios/Mac/Features/Tools/MacSigningPane.swift`、`ios/Mac/Features/Files/MacFilesPane.swift` 等 | 抽外壳与焦点/编辑语义；文件授权、密钥库、端口与业务校验留调用方 |
| 建议下拉 | `ios/Mac/Chrome/MacFilterComboBox.swift` | 过滤展示与提交协议可抽；Logcat 字段、历史写入、长度限制和 UserDefaults 键留业务。窗口边缘和滚动裁剪是稳定性门槛 |
| 表单行/动作组 | `ios/Mac/Chrome/MacFormField.swift`、`ios/Mac/Chrome/EButtons.swift` | 标题、说明、校验与右对齐动作；长内容可滚动、主次操作不被裁掉 |
| 轻提示/确认/进度 | `ios/Mac/Chrome/MacNoticeHost.swift`、`ios/Mac/Chrome/MacConfirmAlert.swift`、`ios/Mac/Chrome/MacBusyOverlay.swift` | 抽展示与明确的宿主协议；普通提示非模态，重要确认模态；不直接依赖 MacAppModel 或复制 ADBox 根壳状态机 |
| 页内承载/弹层 | `ios/Mac/Chrome/MacHostSheet.swift`、`ios/Mac/Chrome/MacFormSheet.swift`、`ios/Mac/Chrome/MacInCardPage.swift` | 后续单独评审呈现协议；明确底页和 toolbar 的事件拦截范围、窗口控制按钮能否操作及 Escape 归属 |

优先抽稳定的基础控件，再处理与宿主窗口密切相关的呈现。表格、快捷指令抽屉、设备 tab、多会话保活不直接整体搬入控件库。

## 共享控件与验证范围

目前公共库已写入：

- `foundations/apple/packages/macOS/ekit/UI/Design/EControlTheme.swift`：主题、场景、输入外壳。
- `foundations/apple/packages/macOS/ekit/UI/Design/EButtons.swift`：EButton、EActionGroup。
- `foundations/apple/packages/macOS/ekit/UI/Design/ESelectionControls.swift` 提供 EDropdown、ESegmented、EUnderlineTabs 和 EToggle。

一级模式用 `ESegmented`，二级分类用 `EUnderlineTabs`。默认等宽，页内短分类可传 `layout: .content`。提供唯一的同类型标签，单项禁用用 `.eSegmentDisabled()`。控件负责分隔线、选中指示和减少动态效果适配。

```swift
EUnderlineTabs(Text("配对方式"), selection: $method) {
    Text("扫码配对").tag(0)
    Text("手动输入").tag(1)
}
```
- `foundations/apple/packages/macOS/ekit/UI/Design/EFields.swift`：EInput、EField。
- `foundations/apple/packages/macOS/ekit/UI/Design/ESearchField.swift`：内容区使用 NSSearchField。侧边栏与工具栏使用系统 searchable。输入候选列表用 EComboBox。
- `foundations/apple/packages/macOS/ekit/UI/Design/EComboBox.swift`：建议下拉与输入法键盘守卫。

业务示例用于说明来源；组件接口和实际行为以应用锁定的 EMacKit 版本为准。

跨应用验收覆盖以下场景：

1. 建议下拉在 ScrollView、窄窗与上下边缘的呈现，不能被父层裁掉，也不能点穿下层；需比较原生控件与合适的原生弹出承载，保留禁用自动补全及中文组合输入约束。
2. 完整 VoiceOver 选择语义、展开状态、键盘关闭、失焦提交契约及动态候选更新；不把业务历史持久化悄悄移入组件。
3. 主次按钮在品牌强调色下仍可区分；危险角色保持明确，busy 标签可被辅助功能读取。
4. 所有支持尺寸与系统辅助功能配置，特别是大字号、增加对比度、减少透明度和减少动态效果。
5. macOS 26 实机与真实应用宿主验收；当前 27 上的展示与测试不能代替。

## 主题与接口

- 主题提供 Mac 语义颜色、控件/表单/搜索尺寸和必要圆角；ADBox 冻结 token 仅作来源，不把其所有固定值变成公共规范。
- 原生控件支持的 ButtonRole、controlSize、keyboardShortcut、Binding、Label 沿用；API 不重复包装原生状态。
- 材质与基本状态集中在少量内部样式处；页面不再自行添加玻璃、圆角、描边、按压和禁用颜色。
- 同一业务动作可以在各场景复用组件，但 toolbar 与独立浮动区域不能都强制画一层相同背景。
- `EField` 不决定业务校验；`EDropdown` 不持有应用路由；`EActionGroup` 不向全局注册快捷键；组件库不记录用户密码、设备或账号票据。
- 编辑弹框由宿主提供稳定尺寸，使用 ESheet 默认滚动正文，标题和操作栏留在正文外。避免对整张动态表单使用纵向 fixedSize。长错误、辅助字号和多行输入不得挤掉关闭或保存按钮。
- 字段校验使用 EField 的 error 和 EInput 的 isInvalid，错误替代普通提示。允许中间态的输入在编辑中只禁用提交，失焦后再提示。存储失败保留在表单级，输入和焦点不重置。
- 文案从调用方传入或使用库自身完整本地化资源，不读 ADBox loc 单例或要求应用必须存在某些 key。

## 验收与迁移

1. 公开接口独立展示：`foundations/apple/packages/macOS/eplayground/Hosts/MacControls/Sources/MacControlsGallery/MacControlsGallery.swift`，只 import EMacKit，不引用 ADBox。
2. 组件测试：`foundations/apple/Tests/EMacKitTests/`，覆盖下拉候选/导航/输入法、长文本布局、主题尺寸及原生选择/菜单组合。
3. 真实窗口：明暗、活动/非活动、各种控件状态、窄窗、大字号、多窗口、键盘、VoiceOver 和辅助功能；动态布局保留中间帧证据。
4. 基础库版本发布后，ADBox 的 Mac wrapper 接入已发布固定版本；保留锁标、快捷键作用域、数据备份与任务生命周期。Mac 不导出 iOS EThemeManager。
5. 逐页替换分散实现，再删除被替代的自绘外观；必要业务组合继续留在 ADBox。完成后统计剩余手写外观及其保留理由，而不是追求把所有 Button 语句归零。

官方依据：

- [Designing for macOS](https://developer.apple.com/design/human-interface-guidelines/designing-for-macos)
- [Adopting Liquid Glass](https://developer.apple.com/documentation/technologyoverviews/adopting-liquid-glass)
- [Build an AppKit app with the new design](https://developer.apple.com/videos/play/wwdc2025/310/)
- [Native controls](https://developer.apple.com/documentation/swiftui/controls-and-indicators)

## 纯图标按钮尺寸

macOS 弹窗使用 `ESheet` 或 `EBusinessSheetHeader` 的 `toolbar` 插槽。复制、分享、帮助等操作直接放入插槽，继承与关闭按钮相同的点击区域和反馈。子组件禁止覆盖 `.eControlPlacement` 或自绘悬停底色。仅系统窗口工具栏使用 `.toolbar`，页内常驻操作组使用 `.contentToolbar`。标题栏的普通图标按钮默认透明，悬停或键盘聚焦使用 `colors.hover`，按下优先使用 `colors.pressed`。禁用时不显示交互底色，系统焦点环保持可用。

执行操作统一用 `EButton`，默认显示文字，传 `systemImage` 显示图文，再传 `iconOnly: true` 仅显示图标，弹出操作菜单用 `EDropdown`。macOS 内容区文字和图文按钮使用主题背景。内容区和弹窗标题栏的普通纯图标按钮和纯图标菜单默认透明，悬停和按下背景分别使用主题的 colors.hover 和 colors.pressed。iOS 普通操作默认透明。3.1.0 起，macOS 内容区图文菜单、按钮、输入框和搜索框默认共用 `theme.size.action`（36 pt），菜单式选择器同步最小布局高度。工具栏、纯图标菜单和拆分菜单保留原生尺寸。下拉单选和多选均传 `EDropdownOption` 列表，触发器只展示当前选择。iOS 自定义复合标签自行布局指示器，纯图标菜单无需添加箭头。macOS 其余悬停、按下和焦点反馈由系统处理，iOS 触控区域至少 44 × 44 pt。持续选中使用 `.eActionSelected(_:)`，业务层无需指定位置、底色或按压样式。

纯图标菜单与按钮共用主题边长和符号槽。标题栏整组继承同一尺寸，关闭用 `ESheetCloseButton`，帮助用 `EHelpButton`，无需逐个指定样式。

## Liquid Glass 的使用位置

| 位置 | 组件组合与默认表现 |
|---|---|
| 系统工具栏、导航栏 | 系统负责整组材质。设置等纯图标操作直接用 `EToolbarIconItem(Text("设置"), systemImage: "settings") { … }`，传入本地化名称即可。 |
| 覆盖在内容上的独立操作区 | 在 EActionGroup 上设置 .eControlPlacement(.floating)。子按钮继承场景，主要操作使用品牌强调色，次要操作使用中性玻璃。 |
| 页内常驻操作栏 | 在 `EActionGroup` 上设置 `.eControlPlacement(.contentToolbar)`。次要按钮使用系统无边框样式，主要操作保留强调色。 |
| 列表、表单、设备卡片 | 沿用默认 content 场景，使用内容表面和常规控件。 |

每个独立场景在根视图注入一次 eControlTheme。品牌色从主题传给标准控件，危险操作仍使用语义色。系统工具栏内无需自绘圆底、模糊或描边。检查浅色、深色、提高对比度和减少透明度下的图标可读性。

参考：[Apple 的 Liquid Glass 采用指南](https://developer.apple.com/documentation/technologyoverviews/adopting-liquid-glass)。
