# iOS 设计规范与组件抽取方案

AppleAppKit 5.3.0 起，警告文字和图标用 `theme.colors.warning`，鲜橙角标背景用 `theme.colors.warningFill`，浅底用 `theme.colors.warningSurface`。`EBadge` 和 `ETag` 传 `tone: .warning` 即可。角标按对比度自动选择黑色或白色数字，标签保留警告色文字。

2026-12-27 · iOS 26+。现有能力按 EIosKit 5.0.0 工作树核对。管理布局为待评审方案，业务迁移和真机验收尚未执行。

完整组件目录与交付标准见 `foundations/apple/Docs/UI_FOUNDATION_PLAN.md`；tokens 和配置遵循 `foundations/apple/Docs/DESIGN_TOKENS.md`、`foundations/apple/Docs/DESIGN_CONFIGURATION.md`。本文件负责 iOS 的平台差异，不重复维护另一份全局 token 表。

## 标签与角标

`ETag` 用于非交互属性与状态，图标可选。`EBadge(count:)` 和 `EBadge(dot:)` 悬浮在单个图标右上角。导航栏指定 `.eControlPlacement(.navigation)` 预留溢出空间。数字保留真实辅助功能值，圆点的业务说明由宿主提供。

## 平台目标

应用设置固定采用单页分组，所有分类在同一个纵向滚动区内依次展示，开关和选项直接在行内修改。不用分段控件切换分类，也不把分类折叠到子页。

- iOS / iPadOS 26.0 起，回归覆盖 iOS 26 和最新支持的大版本。
- `EIosKit` 只负责平台 UI。业务配置留调用方；公共语义和现有主题枚举沿用 `EMacKit / EIosKit`。
- 系统栏沿用原生外观。自定义组件按用途和降低透明度设置选择 Liquid Glass 或常规材质。
- iPhone、iPad、安全区、横竖屏、系统键盘、Dynamic Type、VoiceOver、外接键盘与指针都属于验收范围；不以屏幕尺寸推断只有触摸输入。

## 视觉与交互规范

| 维度 | iOS 约定 |
|---|---|
| 层级 | 系统导航和弹层采用系统外观。主次操作和短暂浮层可使用原生玻璃，列表、表单和卡片的正文保持清晰。见[共享组件规格](./COMPONENT_SPECIFICATIONS.md#liquid-glass-的适用范围)。 |
| 字体 | `.eControlTheme(.standard, textSize: .large)` 相对系统放大一档，`.small` 缩小一档，`.standard` 跟随系统。保留辅助字号。正文、说明、标题使用可缩放语义字体，允许多行；不全局复制 Mac 的固定字号 |
| 触点 | 通用主要交互以 44pt 级舒适触点为设计基准，小字形通过外围命中扩展；独立处理布局尺寸与实际触点 |
| 色彩 | 使用动态语义颜色；品牌强调可注入，错误/危险与禁用保持独立语义；ADBox 的蓝色不是库的固定品牌 |
| 布局 | 主操作可按移动端场景全宽；遵循安全区和键盘避让；iPad 不直接放大手机固定卡片 |
| 反馈 | 优先原生交互；按压缩放只用于适合的内容按钮，尊重减少动态效果；玻璃按钮不再叠一套重复按压动画 |
| 触觉 | 封装平台能力，是否启用由应用注入；不读取 ADBox 的 remote.haptics 设置键 |
| 导航 | 返回与关闭保持不同语义；优先原生导航/Sheet，确有自定义需求再使用公共页头 |

44pt 是通用舒适目标，不意味着未经评估把 ADBox 所有冻结尺寸直接改成 44；每个既有入口先核对命中和布局，再迁移。

## 布局与明确验收矩阵

- 布局统一使用 pt。原型基准为 393×852 pt，用来表达布局意图，不写死开发页面宽高。
- 必验宽度为 375 / 393 / 430 pt，分别检查表单、列表、底部固定动作与弹层；同时覆盖长文案和字号放大，不允许关键截断、横向溢出或不可点击。
- 页面优先使用 stack、grid、Spacer、safeAreaInset、容器相对布局；不用 UIScreen.main.bounds 换算主布局，也不用绝对 offset 拼页面。固定比例实体控件允许固定 pt，但外层必须自适应。
- 前景内容遵循安全区；只有背景/适用遮罩延展，不能写死刘海、状态栏或 Home 条高度。键盘出现、旋转与 iPad 尺寸类别变化后，当前字段及提交/取消动作仍须可达。

## 弹层、锚点与当前目标

- 需要指向入口的 popover，及可能呈现为 popover 的 confirmationDialog，关联实际触发按钮或行；不要统一挂在外层 ScrollView 或全局根。记录当前业务对象与来源 scene，列表复用或选择变化不得让确认动作串目标。
- iPhone popover 可适配为 sheet，垂直紧凑环境可全屏；iPad/常规尺寸类别按实际呈现验收，不承诺始终出现箭头。
- 允许系统选择方向时使用不指定 arrowEdge 的原生重载。按尺寸类别验证弹层。
- 验证触发、滚动、边缘、旋转/窗口变化、取消再开、原目标确认与焦点/键盘恢复。编译或起终点截图不能证明锚点和动态过程正确。

## 从任务选组件

先按任务和可用宽度组合导航、列表、卡片与表单。下表提供示例，业务层决定页面结构、操作位置与内容顺序。自定义内容读取 `@Environment(\.eControlTheme)`，按角色取 `radius.field`、`radius.card`、`radius.group`、`spacing.cardInset` 和 `spacing.pageInset(horizontalSizeClass:)`。原生列表与卡片已有的边距、底色和分隔线只应用一次。保留动态字体与最小触控范围。

先确认项目锁定的 AppleAppKit 版本。以下按 5.0.0 源码说明，旧项目用锁定版本的同类能力。示例取自 `foundations/apple/packages/iOS/eplayground/Fixtures/`，逐一核对可用 API。禁止把 Mac 的页面类型、鼠标悬停或固定阅读宽度直接移到手机上。

| 任务 | 结构和交互 | 可复制示例 |
|---|---|---|
| 浏览设备、快捷指令、进程 | 需要同时看标题和副信息时用原生 List。行首图标、主副标题、行尾状态或操作。进入详情和行尾操作分开，保留原生侧滑，关键动作有可见入口。 | SwipeActionExample、DropdownExample |
| 浏览应用、图片或素材 | 主要靠图标识别时用 LazyVGrid 和 ECard。按可用宽度、文字和字号决定列数，辅助字号可切到摘要行。单一动作使用 ECard(action:)，有独立操作时用静态卡片与同级按钮。 | CardExample、ActionExample |
| 搜索、分类与结果 | 导航内优先 searchable，已有页内工具区可用 EInput。少量互斥条件用 ESegmented，放不下用 EDropdown。筛选后保留输入和清除入口。 | InputExample、SegmentedExample、DropdownExample |
| 编辑与提交 | EForm 包含 EField 和 EInput，错误紧随字段，取消保留原值。提交放在 actions 或系统工具栏，避免重复。弹层沿用 ESheet。 | FormExample、FieldExample、SheetExample |
| 偏好与属性 | 同一滚动页按用途排列多个 ESettingsGroup，ESettingsRow 放开关和选项，ELabelValue 展示只读信息。长值允许换行，可复制值加 ECopyButton。 | SettingsGroupExample、LabelValueExample、CopyButtonExample |
| 加载、空白、失败 | 初次空白给创建入口，无匹配给清除筛选，失败给恢复动作。EStateView 占结果区域，刷新尽量保留旧内容，EProgress 表示局部工作。 | StateViewExample、ProgressExample |

采用 EControlTheme 的语义字号与颜色。外边距由 spacing.pageInset(horizontalSizeClass:) 决定，卡片使用 cardInset，分组之间用 section，同组控件用 controlGroup。宿主和组件只留一层内边距。使用当前版本已收录的 Lucide 名称，实际应用图标保留原图。

## ADBox 提炼清单

下表路径相对 ADBox 仓库根。现有页面用来识别重复职责，候选项没有新增同名公开 API。UI 实现归 `foundations/apple/packages/iOS/ekit/UI/Design/`。

| 优先级 | 重复来源 | 基础库负责 | 业务保留 |
|---|---|---|---|
| 1 · 摘要行 | `apps/ios/Features/DeviceConnection/Discover/DiscoverView.swift`、`apps/ios/Features/DeviceConnection/Discover/NearbyDevicesSheet.swift`、`apps/ios/Features/RemoteControl/Shortcuts/ShortcutsView.swift` | 候选为图标、两级文字与独立尾部控件的布局。窄宽和辅助字号下尾部换行。保留外层 List。 | 发现动画、连接状态、指令内容、执行和删除确认 |
| 2 · 管理页 | `apps/ios/Features/RemoteControl/Apps/AppsView.swift`、`apps/ios/Features/RemoteControl/Remote/ProcessView.swift`、`apps/ios/Features/RemoteControl/Files/FilesView.swift` | 候选为工具区、结果区与状态切换。图标网格和列表共用搜索筛选位置。仅在已有常用数据时考虑顶部常用网格。 | 包名搜索、分类、排序、进程操作、路径与文件权限 |
| 3 · 属性 | `apps/ios/Features/RemoteControl/Remote/DeviceInfoDetailView.swift`、`apps/ios/Features/RemoteControl/Apps/AppsView.swift` | 先组合 ELabelValue 与 ECopyButton，检查长值、辅助字号和复制反馈，再判断是否需要新类型。 | 数据格式、敏感值与可复制策略 |
| 4 · 编辑与设置 | `apps/ios/Features/DeviceConnection/Discover/DeviceEditSheet.swift`、`apps/ios/Features/RemoteControl/Remote/DisplaySettingsView.swift`、`apps/ios/Features/Global/Settings/SettingsView.swift` | 沿用现有表单、行和系统呈现，优先补整页示例。 | 输入校验、保存、权限、偏好与业务生命周期 |

遥控方向盘、连接协议、付费权益、录屏抓包、设备发现和业务品牌不进入通用组件。组件接受展示数据、绑定和回调，不创建业务服务。

## 新组件交付要求

1. 列出至少两个真实复用点和现有组件无法表达的行为。只改变文案、图标或排列时优先提供组合示例。
2. 先写一份能脱离业务运行的 Playground 示例，展示默认、长文本、禁用和适用的错误恢复状态。每个交互只有一个语义入口，独立尾部操作不能触发行主动作。
3. 不用固定屏幕宽度推导列数。按下方验收矩阵测试可读性、可点击范围、焦点和恢复路径，保存预览及行为测试，区分设计稿与原生验收结果。
4. 同步组件说明、示例源码副本、离线指南及 AI 选型规则，注明适用版本。新项目先复制最接近的示例，替换数据与回调。

## 接口约束

- `EButton` 保留 LocalizedStringKey / LocalizedStringResource 或 Text/Label builder 的本地化语义，接收 emphasis、原生 role、isBusy、action；用户原文与已解析 String 用明确路径表达，disabled 与 onSubmit 等继续用原生修饰符。
- `EButton` 隐藏标题时仍要求明确可访问名称；Lucide SVG 与品牌图片都可作为 Label，不在库里加载网络图片。
- `EDropdown` 使用强类型 Binding 和 EDropdownOption 选项列表，不把枚举转换成 String/Any；同一组互斥值由一个选择绑定表达。
- 文本框不擅自 trim、补默认值或保存历史；输入配置、验证和提交由应用负责，密码继续使用 SecureField。
- 组件只负责展示 busy，不执行网络请求或捕获业务异常；购买、权限、设备归属、成功提示的业务判定由调用方负责。
- 所有新 API 发布前以实际抽取用例和独立示例验证；不为了两端命名对称增加无实际职责的 wrapper。

## 系统弹框

在当前 scene 的稳定视图挂载 `.eAlert`，危险操作明确标记角色。打开时固定目标，列表选择改变不能重定向已展示的确认操作。错误绑定为非 nil 时显示原文，关闭清空，不隐式重试。

```swift
EButton("删除") { showConfirm = true }
    .eAlert("确认删除？", isPresented: $showConfirm) {
        Button("取消", role: .cancel) {}
        Button("删除", role: .destructive) { deleteSelectedItem() }
    } message: { Text("此操作无法撤销。") }
    .eAlert(Text("删除失败"), error: $errorMessage, dismissTitle: Text("知道了"))
```

## 实施与验收

1. 保持 iOS 26.0 最低版本，新增系统能力显式检查可用性。
2. 对照 EIOSPlayground 中的示例和项目锁定版本。能通过组合解决时保留已有公开入口。
3. 在独立 iOS Playground 验证 375/393/430 pt、长文案、动态字体、iPad 分屏与弹层锚点、旋转、安全区、键盘、VoiceOver、减少透明度和增强对比度。
4. ADBox 本地 wrapper 先薄接公开组件，保留既有业务行为；使用已发布固定版本后再删除被替代实现。不能用最新工作树冒充 ADBox 已锁定版本。
5. iOS 26 与最新支持版本验证原生材质、降低透明度和动态过程；均验证输入法、焦点和确认/取消/失败链路，不以截图或构建代替操作。

官方依据：

- [Designing for iOS](https://developer.apple.com/design/human-interface-guidelines/designing-for-ios)
- [Accessibility](https://developer.apple.com/design/human-interface-guidelines/accessibility)
- [Adopting Liquid Glass](https://developer.apple.com/documentation/technologyoverviews/adopting-liquid-glass)
- [Native controls](https://developer.apple.com/documentation/swiftui/controls-and-indicators)

## 轻提示 EToast

每个页面或窗口用 `@State private var toast = EToastCenter()` 持有状态，在根视图挂载一次 `.eToast(toast)`。调用 `toast.show("已复制")` 或 `toast.show("已删除", systemImage: "trash")`，动态原文用 `toast.show(verbatim: text)`。支持 `.neutral`（默认）、`.success`、`.warning`、`.error`。图标可替换为 Lucide SVG，颜色跟随状态。新消息替换旧消息，重新计时两秒。VoiceOver 下保留提示。持续信息和操作由页面提供。

单行提示使用胶囊，换行时使用圆角矩形。iOS 26 及以上的自动或浮动位置使用 Liquid Glass。降低透明度、旧系统或不使用玻璃的位置采用实色。旧通知宿主改为根视图挂载。重试、撤销和表单校验由页面自行实现。

## 通用加载

带标题的加载遮罩按可用高度自动布局。宽裕时使用竖排面板和独立取消区，紧凑时使用与输入框同圆角的实色卡片、主题色系统转圈和可选的 Lucide 取消按钮，保留至少 44 pt 触控区与辅助功能名称。无标题时使用紧凑样式。

行内使用 ELoading() 或 ELoading(Text("加载中…"))。局部加载挂在卡片或内容区域，整页加载挂在 NavigationStack 外层。仅阻止被修饰容器内的交互。加载不跨窗口或已独立呈现的 sheet。

~~~swift
NavigationStack {
    LibraryView()
}
.eLoading(isLoading, title: Text("加载中…")) {
    loadTask?.cancel()
}
~~~

取消回调仅请求取消。宿主负责在成功、失败和取消清理完成后关闭加载。无需取消时省略回调。有确定进度时使用 EProgress 或 .eProgress。

## 按钮图标

导航栏外，文字和图文按钮的标签最小宽度为 80 pt，触控高度至少 44 pt。系统玻璃材质会额外留出边距。长标题按内容扩展，按钮组仍可等宽铺满。纯图标按钮保留方形触控区，系统导航栏沿用原生布局。

标准功能图标统一使用 ELucide 的 Lucide SVG。图文按钮用 `EButton` 并传 `systemImage`，仅显示图标时再传 `iconOnly: true`，标题保留为辅助功能名称。两类按钮共用图标尺寸、字重和 Dynamic Type 缩放，符号等比居中。纯图标操作和标准图标菜单使用正方形占位，与图文操作共享透明静态外观和按下反馈。默认图标区域为 20 × 20 pt，触控区域至少 44 × 44 pt。页面只传操作语义与符号名。

## Liquid Glass 的使用位置

| 位置 | 组件组合与默认表现 |
|---|---|
| 系统工具栏、导航栏 | 系统负责整组材质。设置等纯图标操作直接用 `EToolbarIconItem(Text("设置"), systemImage: "settings") { … }`，传入本地化名称即可。 |
| 覆盖在内容上的独立操作区 | 在 EActionGroup 上设置 .eControlPlacement(.floating)。子按钮继承场景，主要操作使用品牌强调色，次要操作使用中性玻璃。 |
| 主次操作 | 默认 `.automatic` 下，iOS 26 起主要操作使用强调色玻璃，次要操作使用中性玻璃。普通按钮、菜单触发器和分享默认使用 plain。 |
| 短暂反馈 | EToast 与 .eProgress 的进度面板使用玻璃，面板内的取消操作不再叠加玻璃。 |
| 列表、表单、设备卡片 | 正文使用内容表面。可对局部操作设置 `.eControlPlacement(.content)` 保持常规样式。 |

默认普通浅色采用冷白主题，分组底色 #F5F5F7 配白色卡片，深色分组底色 #1E1E20 配 #2C2C2E 卡片，不透明主按钮使用 #076BE3 配白字。普通深色保留 UIKit 动态系统蓝，品牌入口可替换强调色对。增加对比度时使用独立高对比色对。降低透明度时，操作回到常规样式，反馈面板使用实色。对 EControlPlacement 做穷举匹配时需包含新增的 automatic。

每个独立场景在根视图注入一次 eControlTheme。品牌色从主题传给标准控件，危险操作仍使用语义色。系统工具栏内无需自绘圆底、模糊或描边。检查浅色、深色、提高对比度和减少透明度下的图标可读性。

参考：[Apple 的 Liquid Glass 采用指南](https://developer.apple.com/documentation/technologyoverviews/adopting-liquid-glass)。

## 任务弹框与操作卡片

从 0.35.0 起，耗时操作给 `ESheet` 传 `task: ESheetTask?`。`.running` 可传进度和取消回调，`.failed` 提供关闭与可选重试。传 `nil` 恢复正文和操作区。宿主负责取消任务、立即关闭或恢复上次结果，并忽略旧任务回调。

`ECard(action:)` 的正文不嵌套按钮。仅显式 `.floating` 操作在 iOS 26 及以上、允许透明效果时使用交互玻璃。
