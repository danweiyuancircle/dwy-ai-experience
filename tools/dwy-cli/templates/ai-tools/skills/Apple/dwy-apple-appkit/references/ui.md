# AppleAppKit 组件选型与迁移

## 按任务选择布局与验收

先明确用户任务，列出页面所需控件并核对目标版本的组件和主题。已有同类页面时沿用它的导航、信息顺序和操作位置。缺少先例时按下表选参考，按 `dwy-ui` 确认布局。多套方案共用同一套基础组件和设计变量，单个控件示例不能替代整页确认稿。

### 双端布局索引

先按任务查一行，再看对应平台的组合表。以下是源码参考，文件相对于 macOS 的 `foundations/apple/packages/macOS/eplayground/` 和 iOS 的 `foundations/apple/packages/iOS/eplayground/`。Fixtures 只展示相应组合，不能据此判定整页已获确认。消费项目按锁定版本核对入口。

| 模式 | 适用条件 | macOS | iOS | 重点验收 |
|---|---|---|---|---|
| 设置 | 应用偏好，按平台固定布局 | `Fixtures/SettingsPageExample.swift` 独立模态框，左侧分类、右侧编辑。标准业务面板看 `Fixtures/BusinessSettingsPanelExample.swift` | `Fixtures/SettingsGroupExample.swift` 单页分组，就地修改 | Mac 切换分类保留更改，关闭返回主窗口。iOS 长值换行，单层滚动可达末项 |
| 管理列表 | 按名称查找或比较同类对象 | `--page workspace` 搜索与筛选看 `EWorkspacePreview.swift`，`--page pages.templates` 逐行开关看 `Fixtures/ManagementPageExample.swift` | 搜索“管理列表”进入资料库样板，切到列表，见 `EIOSScenes.swift`。侧滑看 `Fixtures/SwipeActionExample.swift` | 无匹配可清除筛选，关键操作不能只靠悬停或侧滑 |
| 详情 | 列表放不下对象的低频属性 | `--page workspace` 在 `EWorkspacePreview.swift` 宽窗并排、窄窗打开详情 | 资料库 `EIOSScenes.swift` → `EIOSLibraryDetail.swift`。点标题默认进入独立详情，眼睛按钮打开半屏速览，内容和属性都需要单独浏览时用分段详情 | 返回后保留选择、筛选与滚动位置，切换对象不显示旧值 |
| 编辑 | 需要保留草稿、校验和提交 | `--page pages.editor` 看 `Fixtures/EditorPageExample.swift` | 搜索 EForm，见 `Fixtures/FormExample.swift`。按示例状态检查忙碌和错误 | 原值和全空白不可提交，错误紧随字段，取消还原原值，键盘不挡提交 |
| 网格 | 图像能区分对象，逐项识别比横向比较重要 | `--page pages.apps` 或 `--page pages.materials` 看 `Fixtures/ManagementPageExample.swift`，单独控件看 `Fixtures/CardGridExample.swift` | 搜索“网格”进入资料库样板，在 `EIOSScenes.swift` 切换卡片和列表 | 辅助字号降列，切换保留收藏，独立操作与整卡点击分开 |
| 任务弹层 | 在当前页面完成一次短任务 | `--page sheet` 打开编辑弹层，见 `Fixtures/SheetExample.swift` | 搜索 ESheet，打开“编辑设备名称”，见 `Fixtures/SheetExample.swift`。短任务可从半屏展开 | 取消不写回，保存有效改动，结束后回到触发位置 |

新增布局范例时保留任务、适用条件、同平台源码和验收路径。正式范例再关联已确认的运行截图，区分概念预览和真实运行。平台验证按 `dwy-ios`、`dwy-macos` 执行。

## 警告色（AppleAppKit 5.3.0）

AppleAppKit 5.3.0 起，警告文字和图标用 `theme.colors.warning`，鲜橙角标背景用 `theme.colors.warningFill`，浅底用 `theme.colors.warningSurface`。`EBadge` 和 `ETag` 传 `tone: .warning` 即可。角标按对比度自动选择黑色或白色数字，标签保留警告色文字。

在双端 Playground 的角标示例中核对浅色、深色和增强对比度，保留文字、图标或辅助功能说明。

## 专业版操作（AppleAppKit 5.2.0）

专业版入口使用 `EProActionButton` 或 `.eProLock(_:placement:hint:)`。主次按钮分别用 `.primary`、`.inline`，列表用 `.row`，工具卡片用 `.tile`，纯图标用 `.icon`。原生菜单使用 `EAction(lockedHint:)`，受限时传本地化提示，由菜单的唯一图标位显示锁；免费或已解锁时传 `nil`。业务页面禁止自行叠放、偏移或拼接付费锁。系统权限、密钥库和文件访问错误独立展示。

权益尚未加载时先等待确认，不提前显示锁或放行。展示和执行使用同一权限判断，免费用户仍能点击查看解锁说明。取消购买丢弃操作，购买成功后只接续仍有效的操作，删除、卸载和恢复默认须保留用户确认。验证明暗外观、长标题、辅助功能、加载中、免费、已购及过期状态。

```swift
EProActionButton(Text("导出"), isLocked: locked, lockedHint: Text("需要专业版"),
                 emphasis: .secondary, action: requestExport)
```

`requestExport` 由宿主检查权限再导出。仅需标记时把修饰器放在图标或标签上，整行仍只有一个点击目标。主次按钮锁标标准尺寸在 iOS 为 13 pt，在 macOS 为 11 pt。行尾及卡片为 12 pt，纯图标在 iOS 为 11 pt，在 macOS 为 10 pt。

## iOS 组件组合（AppleAppKit 5.3.0）

先看 `foundations/apple/packages/iOS/eplayground/EIOSScenes.swift`，再查 `foundations/apple/packages/iOS/eplayground/Fixtures/`。下表是组合示例，摘要行、管理工具区和网格不代表同名页面 API。

| 任务 | 结构和交互 | 可复制示例 |
|---|---|---|
| 浏览设备、快捷指令、进程 | 需要同时看标题和副信息时用原生 List。行首图标、主副标题、行尾状态或操作。进入详情和行尾操作分开，保留原生侧滑，关键动作有可见入口。 | SwipeActionExample、DropdownExample |
| 浏览应用、图片或素材 | 主要靠图标识别时用 LazyVGrid 和 ECard。按可用宽度、文字和字号决定列数，辅助字号可切到摘要行。单一动作使用 ECard(action:)，有独立操作时用静态卡片与同级按钮。 | CardExample、ActionExample |
| 搜索、分类与结果 | 导航内优先 searchable，已有页内工具区可用 EInput。少量互斥条件用 ESegmented，放不下用 EDropdown。筛选后保留输入和清除入口。 | InputExample、SegmentedExample、DropdownExample |
| 编辑与提交 | EForm 包含 EField 和 EInput，错误紧随字段，取消保留原值。提交放在 actions 或系统工具栏，避免重复。弹层沿用 ESheet。 | FormExample、FieldExample、SheetExample |
| 偏好与属性 | 同一滚动页按用途排列多个 ESettingsGroup，ESettingsRow 放开关和选项，ELabelValue 展示只读信息。长值允许换行，可复制值加 ECopyButton。 | SettingsGroupExample、LabelValueExample、CopyButtonExample |
| 加载、空白、失败 | 初次空白给创建入口，无匹配给清除筛选，失败给恢复动作。EStateView 占结果区域，刷新尽量保留旧内容，EProgress 表示局部工作。 | StateViewExample、ProgressExample |

自定义内容从 `@Environment(\.eControlTheme)` 读取 `radius.field`、`radius.card`、`radius.group` 和 `spacing.pageInset(horizontalSizeClass:)`。卡片用 `spacing.cardInset`，分组间用 `spacing.section`，组内用 `spacing.controlGroup`。原生列表和卡片已有的边距、底色与分隔线只应用一次。

3.1.0 起输入框与搜索框跟随 `theme.size.action`，触控下限 44 pt。独立覆盖用 `size.field` 和 `size.search`。文字用 `colors.primary`、`colors.secondary`，遮罩用 `colors.scrim`。

## Mac 组件组合与可选页面模板（AppleAppKit 5.3.0）

macOS 5.1.0 起，一级切换用 `ESegmented`，二级分类用 `EUnderlineTabs(Text("分类"), selection: $selection)`，内容传带唯一 `.tag` 的标签。弹窗默认等宽，紧凑布局传 `layout: .content`。示例见 `UnderlineTabsExample.swift`。

列宽由主题预设。需要与详情栏共享断点时传 `minimumColumnWidth`（含内边距）。原图使用 `iconStyle: .original`，自行指定图像尺寸。`ECardItem` 的 `label` 可放状态和地址，独立操作只放 `actions`。全页状态用 `.page(maxContentWidth:)`，默认 480 pt。多栏工作区由宿主安排导航和尺寸。应用设置使用独立模态框，工作区内只展示当前对象的属性。

先按用户任务确定信息层级、导航、列数和主操作。核对项目锁定版本，优先组合该版本的控件和容器。整页模板可选，只有标题、滚动和操作区都适合时才采用。需要独立分栏、固定工具区或不同阅读顺序时，业务层自行布局。示例目录为 `foundations/apple/packages/macOS/eplayground/Fixtures/`。

自定义内容读取 `@Environment(\.eControlTheme)`。卡片和分组取 `cardRadius`、`spacing.cardInset`，字段取 `fieldRadius`，页面取 `spacing.pageInset`，分区取 `spacing.section`。已有容器负责的内边距、底色和描边只画一次。独立窗口和 `NSHostingView` 沿用主窗口的主题与字号偏好。

| 场景 | 可选组合 | 示例 |
|---|---|---|
| 浏览、查找与管理 | `EManagementPage(title:)` 正文放 `ECardGrid` 或 `ESettingsGroup`。可选 `tools` 插槽先放搜索框 `ESearchField`，再平铺 `ESegmented`、菜单或按钮。搜索占余宽，其他控件按内容宽度排列，放不下自动换行。可省略搜索。标题旁的页级操作放 `actions`。List 或 Table 用 `layout: .fill`，固定操作放 `footer`。 | ManagementPageExample.swift |
| 独立编辑 | `EEditorPage(title:subtitle:)` 正文放 `EField`，actions 依次放取消、保存。默认 640pt 宽度上限，可通过 maxContentWidth 调整、滚动表单和固定操作区。弹窗继续用 `ESheet`。 | EditorPageExample.swift |
| 空白、加载、失败 | `EStateView(...).page()` 独占区域，短内容居中、长说明滚动。已有标题或筛选时内嵌 `EStateView`，保留清空筛选或重试入口。 | StateViewExample.swift |
| 应用设置 | 从主窗口调用 `.eBusinessSettingsSheet`，用 `EBusinessSettingsPanel` 左侧切换分类、右侧编辑。`ESettingsPage` 仅作局部内容容器，不替代模态框。 | SettingsPageExample.swift、BusinessSettingsPanelExample.swift |

需要摘要时用 `ECardGrid(.summary)`，靠图像辨认时用 `ECardGrid(.tile)`，批量对比和多选可用列表或表格。整卡主操作与 `ECardItem` 的悬浮 actions 分开，键盘聚焦和 VoiceOver 同样可用。逐行开关常驻。见 CardGridExample.swift 和 CardItemExample.swift。

沿用主题间距、标题层级和按钮角色。不要在模板内再套整页滚动、重复标题或操作组。交付前检查宽窄窗口、明暗外观、键盘操作、空结果和失败恢复。 功能图标逐个核对当前版本 `foundations/apple/packages/Icons/Lucide.xcassets/lucide-<名称>.imageset`，包括数据驱动的图标名，避免出现问号占位。

3.1.0 起 macOS 内容区图文菜单、按钮、输入框和搜索框共用 `theme.size.action`（默认 36 pt）。菜单式选择器同步最小布局高度，工具栏、纯图标菜单和拆分菜单保留原生尺寸。旧项目需保持输入框高度时核对该版本的 `fieldHeight = 30`。文字用 `colors.text`、`colors.secondaryText`，浮层阴影用 `colors.shadow`。

## 组件使用细则

**5.3.0 接入约定。** 先查消费项目的精确版本，4.x 项目使用对应标签的接口，禁止提前更新版本。下文组件示例采用 5.3.0 命名。迁移对照见 `foundations/apple/Docs/MIGRATION.md`。

- 分段选择统一用 `ESegmented("范围", selection: $mode) { ... }`，内容使用 `.tag` 提供与绑定类型匹配的稳定标签。单项禁用用 `.eSegmentDisabled(flag)`，整组用 `.disabled(flag)`。macOS 默认高 36 pt，iOS 为胶囊形，点击高度至少 44 pt。选中背景由组件滑动，业务不要增加外框、动画或自绘选中样式。
- 输入用 `EInput`，显式输入类型用 `EInputType`。进度用 `EProgress`，分享用 `EShareButton`，Mac 工作区标签用 `ETabs`。
- 功能图标用 `EIcon("star")`，普通图片用 `EImage`。原生 Image 参数用 `Image(lucide: "star")`。保留按钮等组件的 `systemImage` 参数。

涉及内购或订阅，先提醒用户在 App Store Connect 创建对应商品并核对 ID。所有环境只用后台商品，缺失时报告缺项并停用对应购买，禁止模拟商品、写死价格或调试解锁。

先读消费项目的 `Package.resolved`，核对实际 checkout 的 revision。按主指南区分 0.45.0、1.0.0、2.0.x 和 3.0.1，以下能力以所选标签的公开声明为准。发现版本不符时先说明差异，不擅自升级应用。

简短只读说明用锚定触发控件的 `EPopover`，点击外部由系统收起，不加“关闭”“知道了”或 ×。普通菜单和选值用 `EDropdown`。自定义浮层内单选完成后调用 `dismiss()`，多选、滑块等连续调整保持打开。需要明确确认时 SwiftUI 用 `.eAlert`，仅 macOS AppKit 需要原生返回码时用 `EAlert`。复杂表单用 `ESheet`。iOS 紧凑布局若适配为 sheet，按实际呈现提供退出路径，不能只依赖点击外部。

## 功能图标（3.0.1 起）

3.0.1 起 macOS 与 iOS 统一使用 `ELucide` 收录的 Lucide SVG。按钮等图文组件的 `systemImage` 参数使用 Lucide 名称，例如 `EButton("刷新", systemImage: "refresh-cw", iconOnly: true) {}`。自定义内容使用 `Image(lucide: "plus")` 或 `Label("添加", lucide: "plus")`。仅显示图标时仍保留本地化辅助功能名称。

迁移时同步检查常量、枚举、条件分支和动态配置中的旧名称。按语义选择已收录的图标，不能机械替换标点。同步核对 `fallbackSymbol` 和所有复用同一字符串的调用方，例如将 `checkmark` 改为 `check`、`arrow.clockwise` 改为 `refresh-cw`。禁止把 Lucide 名称交给系统符号构造器。品牌 Logo、应用原图、用户内容与系统控件自行绘制的标记保留原样。

在锁定的标签中核对 `foundations/apple/packages/Icons/Lucide.xcassets`。双端原生图片分别使用 `NSImage.lucide(_:)` 和 `UIImage.lucide(_:)`。动态名称缺失会记录错误并显示问号，macOS 允许缺图的入口用 `NSImage.lucideIfAvailable(_:)`。缺图时在基础库安装 EUI 依赖后运行 `node foundations/apple/scripts/import-lucide.mjs icon-name`，传入实际名称。运行 `python3 -B -m unittest discover -s foundations/apple/Tests -p "test_lucide_icons.py"` 检查库内调用和资源，应用仍须验证动态名称与实际打包结果。

## macOS 工作区标签栏（5.3.0 源码）

使用 `ETabs(items:selection:canClose:onAdd:title:)`，标签遵循 `Identifiable`，ID 稳定且唯一，选择绑定为可选 ID。首项不可关闭时固定在滚动区外。省略 `onAdd` 隐藏加号，返回 nil 取消，返回已有 ID 只切换。关闭当前项时先选右侧，若无则选末项，清空后选择为 nil。需要异步确认时用 `canClose` 禁止直接关闭，确认后由宿主更新绑定。页面生命周期由宿主管理。示例见 `foundations/apple/packages/macOS/eplayground/Fixtures/TabsExample.swift`。

<a id="macos-progress"></a>
## macOS 等待与进度选型（当前源码）

以下 macOS 进度接口从 AppleAppKit 0.39.0 起提供。先检查消费项目锁定的版本，按需要阻止的操作范围选择最小宿主，再判断有没有真实进度。

| 场景 | 选用 |
|---|---|
| 仅一个按钮等待 | 使用 EButton 异步动作，避免重复显示进度 |
| 列表行刷新，页面仍可操作 | `EProgress()` 或 `EProgress("正在读取")` |
| 上传、下载等可量化任务 | `EProgress("上传", progress: ratio, hint: detail, onCancel: cancel)`，额外操作放入 actions |
| 当前卡片暂时不可编辑 | 在卡片上挂 `.eProgressView(running, title: Text("正在同步"))`。已知进度传 progress。局部进度环、底色和取消按钮由组件绘制，不额外叠加玻璃胶囊。 |
| 整个窗口必须等待 | 在所属窗口根视图挂 `.eProgressView(running, title: Text("正在导出"), scope: .window, progress: ratio, onCancel: cancel)`。已有 sheet 时优先在里面展示行内进度 |

未知比例省略 progress，已知比例传有限的 0...1。局部遮罩显示百分比，行内和窗口显示进度条。onCancel 只请求取消，清理中传 phase: .cancelling，宿主确认结束后才关闭。示例见 `foundations/apple/packages/macOS/eplayground/Fixtures/ProgressExample.swift`。

macOS 进度范围使用 `EProgressScope`，菜单栏使用 `EMenuBarExtra`。

## macOS 窗口工具栏

页内常驻操作栏先检查锁定版本的 `EControlPlacement` 是否包含 `.contentToolbar`。支持时在 `EActionGroup` 设置 `.eControlPlacement(.contentToolbar)`，次要按钮使用系统无边框样式，主按钮继承主题强调色，危险操作传 `role: .destructive`。升级时为穷举该枚举的代码补齐新分支。窗口工具栏保留 `.toolbar`。

5.0.0 起双端的 `EBadge(count:)` 和 `EBadge(dot:)` 统一悬浮在图标右上角。工具栏与导航栏会为角标预留空间。5.1.3 起 macOS 工具栏对称预留固定间距。隐藏角标时传零或 false，保留 EBadge，避免图标与相邻按钮移动。状态和属性用 `ETag`，需要图标时传 `icon: tone.symbolName`。

2.x 至 4.x 的 `eToolbarBadge(_:)` 最小宽高为 16 pt，多位数按内容扩宽。按钮尺寸和系统工具栏高度沿用原有规则，宿主无需添加尺寸覆盖。

先核对消费项目锁定版本是否包含 `eWindowToolbarActions`。单图标用 `EToolbarIconItem`。文字和图标需要共享系统玻璃时，在撑满窗口的根视图用 `eWindowToolbarActions(compactBelow:moreTitle:primary:leading:trailing:)`。主操作与弹层锚点放 primary，前后放带标题的原生 Button，窄窗自动收进更多。阈值按宿主布局和本地化确定。主操作的 Label 用对应版本的角标接口，不要给组内按钮叠加玻璃、负偏移角标或重复绘制外框。示例见 `foundations/apple/packages/macOS/eplayground/EPlatformHostPreview.swift`。验证宽窄往返、隐藏操作、零和多位数角标及菜单动作。

## macOS 环境主题（当前源码）

- 在 App 创建一份基础主题，给主窗口、菜单栏和独立窗口复用。启用用户偏好时使用 `.eBusinessPreferences(preferences, theme: baseTheme)`，否则使用 `.eControlTheme(baseTheme)`。各组件读取环境主题，避免在子页面重新注入标准值。
- 3.0.1 的标准主题浅色背景与卡片为 #F5F5F7 / #FFFFFF，深色为 #1E1E20 / #2C2C2E。危险色分别为 #C3313E 和 #FF6C78。使用主题语义色，增强对比度按本端主题解析。两端不透明强调底均使用 #076BE3 配白字，普通深色保留系统蓝。跟随用户强调色可设 `baseTheme.accent = Color(nsColor: .controlAccentColor)`。不透明强调色自动推导黑白前景，状态语义单独使用 success、warning、danger。系统焦点环、菜单、搜索按钮和选中材质留给 macOS。
- 侧栏和工具栏用 `.searchable`，内容区用 `ESearchField`，可编辑候选用 `EComboBox`。常规单选和多选用 `EDropdown`，收起时只显示选中值。普通子菜单嵌套 `EDropdown`，含预览和滑块的面板才使用 `EStatusMenuSubmenus`。

- 系统控件的薄封装沿用系统原名，只加 `E` 前缀，如 `Button` 对应 `EButton`。组合组件按用途命名。布局、状态和修饰符直接使用 SwiftUI API，不为命名新增包装。
- 升级前检查锁定版本。原 `EPalette`、`ETypeScale`、`ESpace`、`ERadius` 改读 `@Environment(\.eControlTheme)`，映射见 `foundations/apple/Docs/Mac-Shared-Compositions.md`。
- 独立工具窗通过 `EToolWindow.setContent` 传入同一个偏好对象和未缩放的基础主题。需要继承应用外观的窗口保持 `appearance = nil`，主题管理器保留单窗显式覆盖。
- 字号迁移检查本地及云端持久化值，旧 `extraLarge` 映射至 `large`，避免强制解包。

## 单一专业版与开发者选项（0.37.0）

接入前核对 App Store Connect 的应用、商品 ID、类型、订阅周期和销售地区。开发签名与 TestFlight 走 Apple Sandbox，App Store 正式版走 Production，商品都来自同一后台。模拟器、自动化、预览和归档也禁止使用 `.storekit`、`SKTestSession`、假商品、假权益或固定价格。

应用根在主线程创建一次 `EStoreKitPurchaseStore(configuration: .init(lifetime: …, monthly: …, annual: …))`。只配置业务提供的商品。配置式初始化自动开始监听，前台调用 `refreshEntitlements()`。两端付费墙使用 `EPurchaseStore(storeKitStore:)`。购买结果区分取消、待批准和成功。测试环境不显示生产订阅管理入口。

价格只展示 StoreKit 返回的 `Product.displayPrice`。请求失败或商品缺失时提示不可用并允许重试，不得伪造成功或清除已验签的有效权益。购买、恢复、更新和扩展只认对应环境的已验签交易，业务试用单独计算。macOS 开发者设置用 `EBusinessDeveloperSettings(unlockAll: nil)` 追加业务控件。

检查生成工程的 Run/Test 方案、测试资源、安装包与归档，StoreKit Configuration 必须为 None。启动后用系统日志或已验签环境核对来源，并按实际商店地区核对 ID、币种与价格。发现 `XcodeTest`、`Octane` 或 `.xcode` 时停止购买验收，排查测试配置残留后重启复核。环境或商品无法验证时明确报告，不能凭构建成功放行。

## 控件边框迁移

含 `EControlTheme.borderWidth` 的版本，两端自绘控件统一读取 `theme.borderWidth`（默认 1pt）和 `theme.colors.border`。原 iOS `hairline(displayScale:)` 已移除。卡片悬停等局部描边改写 `colors.border`，`colors.separator` 只用于分隔线。旧版应用先核对依赖，禁止直接调用未发布的接口。

## 从 Playground 查到真实调用

macOS 在基础库根运行 `swift run MacControlsGallery --page toast`，可将页面名改为 `loading`。iOS 按 `foundations/apple/packages/iOS/eplayground/Hosts/IOSControls/project.yml` 生成工程，选 `IOSPlayground` scheme 和目标模拟器，启动后按组件名搜索。区分组件预览与业务应用，不覆盖业务安装；单独报告构建、启动和实际交互结果。

1. 在同版本 Playground 按组件名或用途搜索，查看状态、用法约束和 Swift 示例。跨组件组合看应用场景，涉及权限、登录、同步时再查集成指南和所需宿主配置。
2. 0.45.0 查 `foundations/apple/Sources/iOS/eios-playground/Fixtures/` 与 `foundations/apple/Sources/macOS/emac-playground/Fixtures/`。1.0.0 查 `foundations/apple/Sources/iOS/eplayground/Fixtures/` 与 `foundations/apple/Sources/macOS/eplayground/Fixtures/`。2.0.0 起查 `foundations/apple/packages/iOS/eplayground/Fixtures/` 与 `foundations/apple/packages/macOS/eplayground/Fixtures/`。3.0.1 起，macOS 在「组件概览」检查实际控件和标签增删，iOS 在「主题与设计令牌」检查阅读清单卡片和颜色。搜索 EToast 示例查看自定义图标，macOS 搜索 EProgress、iOS 搜索 ELoading 查看加载范围。再核对对应 UI 模块的公开声明。示例中的定时器、演示数据和预览选项不进入产品。
3. 应用只引入对应平台 Kit，Playground 仅供开发。按 `foundations/apple/Docs/COMPONENT_SPECIFICATIONS.md` 和 `foundations/apple/Docs/DESIGN_TOKENS.md` 核对主题、字号、命中区域与交互状态。

## 先按任务选入口

从 0.35.0 起，耗时操作给 `ESheet` 传 `task: ESheetTask?`。`.running` 可传进度和取消回调，`.failed` 提供关闭与可选重试。传 `nil` 恢复正文和操作区。宿主负责取消任务、立即关闭或恢复上次结果，并忽略旧任务回调。

双端整卡点击用 `ECard(action:)`，移除外层按钮、透明底色与间距补偿。含独立控件时继续用 `ECard { … }`。macOS 自 0.33.0 支持，iOS 自 0.35.0 支持。iOS 正文卡保持实色，仅悬浮操作指定 `.eControlPlacement(.floating)`，由组件处理交互玻璃和降低透明度。

在 App 或独立 scene 根注入 `EControlTheme`。通用颜色、字号、间距、圆角由主题提供。iOS 与 macOS 对齐组件名和通用参数，各自保留触控或键鼠交互、字号和控件密度。工具栏与导航优先使用系统材质，正文和内容卡保持清晰。

当前源码下，macOS 导航搜索用 `.searchable`，行内搜索用 `ESearchField`，候选输入用 `EComboBox`，普通输入选 `EInput`（明文或 `type: .password`，传 `showsClearButton: false` 隐藏清空按钮），iOS 选 `EInput`（type 为 .text、.password 或 .search），布尔选择用 `EToggle`，分组用 `EForm(style: .grouped)`，设置行用 `ESettingsRow`，内容状态用 `EStateView`。版本差异见 `foundations/apple/CHANGELOG.md`。

| 用户任务 | 入口与约束 |
|---|---|
| 单个按钮等待操作完成 | `EButton` 传异步动作。只有多个入口共享忙碌状态时才外置状态。 |
| iOS 行内、局部或整页加载 | 行内 `ELoading()`，局部 `.eLoading(isLoading, title: title)`。整页挂到导航容器。已有弹窗直接嵌入 `ELoading(title)`。取消只请求停止，宿主清理结束再复位。 |
| iOS 任务进度 | `EProgress` 或 `.eProgress`，传 0...1 的 progress，未知可省略。onCancel 只请求取消，清理完成后再复位。 |
| 可错过的短反馈 | 根视图持有 `@State private var toast = EToastCenter()` 并挂载一次 `.eToast(toast)`。子视图复用所属宿主的实例，独立窗口各自持有。 |
| 需要持续阅读、撤销或重试 | 页面持有状态，使用已有字段、内容状态和操作控件。不能把必须处理的错误放进自动消失的提示。 |
| 必须确认或关闭 | SwiftUI 用 `.eAlert`，错误传 error 绑定。仅 AppKit 模态返回码用 `EAlert`。 |
| macOS 设置、帮助、菜单栏 | `EBusinessStandardSettings` 配合 `.eBusinessSettingsSheet`。所有设置入口共用主窗口的模态呈现。简短说明用 `EHelpButton`。菜单栏用 `EMenuBarExtra` 和 `EStatusMenuLayout`，操作和状态由应用提供。 |

短反馈示例：`toast.show("已保存", tone: .success)`、`toast.show("已删除", systemImage: "trash")`。已解析原文用 `toast.show(verbatim: text)`。默认 `.neutral`，另有 `.success`、`.warning`、`.error`。自定义 Lucide 图标 仅替换图标。新消息替换上一条并重新计时两秒，VoiceOver 下保留，macOS 悬停和聚焦也暂停。页面不再另设计时器。

交互动效按反馈、悬停、选择、排序或页面切换选择 `EMotionPreset`，随状态变化使用 `.eMotion`。插入与移除用 `.eTransition`。避免整行闪色和夸张回弹。

## 从 0.31.0 升到 0.32.0

- iOS 旧版没有统一的 `ELoading` 入口。升级时把 `ELoadingSheet` 和 `.eLoadingSheet` 按上表迁移，展示绑定改传布尔值，任务进度改用 `.eProgress`。
- 移除旧 Toast 消息绑定、`ENotice`、`ENoticeCenter`、`ENoticeHost` 和 `EInlineNotice`。逐处判断能否自动消失，保留页面必须展示的信息和业务动作。macOS 的 `EStatusTone.failure` 改为 `.error`，不要批量改写其他枚举的 failure。
- iOS 穷举 `EControlPlacement` 时处理 `.automatic`。升级前继续使用已锁定版本的公开接口。基础库不保留旧名转发，业务迁移由接入项目负责。

## 修改基础库后的验证

新增组件先核对至少两个真实复用场景，现有接口够用时直接组合。在 Mac Playground「主题与令牌」或 iOS Playground「主题与设计令牌」对照卡片与列表，按对应平台规范验收。iOS 完整评审表见 `foundations/apple/Docs/IOS_DESIGN_SYSTEM.md`。

同步更新公开声明、库内调用、测试、示例和双语说明。从仓库根运行对应平台的示例和离线指南同步脚本，修改源文件后先生成，再用下列命令校验。不要直接改生成副本。

```sh
python3 -I foundations/apple/packages/iOS/eplayground/Scripts/sync-examples.py --check
python3 -I foundations/apple/packages/macOS/eplayground/Scripts/sync-examples.py --check
node foundations/apple/packages/macOS/eplayground/Scripts/sync-guides.mjs --ios --check
node foundations/apple/packages/macOS/eplayground/Scripts/sync-guides.mjs --check
```

共享接口分别编译两端。目录测试只能证明资源和索引一致。涉及显示或交互时，从真实入口检查明暗主题、长文案、辅助字号、减少动态效果、降低透明度和取消后恢复。

## 平台接入补充

仅使用锁定版本已公开的入口。组件满足需求时直接使用，不在业务层重写；暂时无法封装时记录最小例外。自定义玻璃按同版本 `foundations/apple/Docs/COMPONENT_SPECIFICATIONS.md` 验收。

单一专业版接入 AppleAppKit 0.37.0 及以上时，配置 `EPurchaseConfiguration`。应用根持有一个 `EStoreKitPurchaseStore`，设置与付费墙共用该实例。应用负责商品 ID、试用规则和功能门槛，基础库负责验签、购买、恢复和订阅更新。主应用与扩展用 `EPurchaseAccess` 计算权限，只共享真实购买记录和期限。
Debug 设置侧栏独立展示开发者选项，右侧用 `EBusinessDeveloperSettings(unlockAll:)` 传入 `nil`，尾随闭包追加业务控件。用 `canManageSubscription` 判断是否展示正式订阅管理入口。

### iOS

- 0.32.0 起，单行 `EToast` 使用胶囊，换行时改为圆角矩形。降低透明度或不支持玻璃时用实色背景。动效优先复用 `.eMotion` 和 `.eTransition`，验证减少动态效果和辅助字号。
- 3.0.1 的 `EIosKit` 默认图标为 20 pt 并随动态字号缩放，触控区域至少 44 × 44 pt，输入框和卡片圆角分别为 12、16 pt。iOS 26 起显式主次按钮和短暂反馈自动使用玻璃，密集内容可显式选 `.content`，系统栏内选 `.navigation`。保持正文和内容卡清晰。
- 0.32.0 起，行内使用 `ELoading()`，局部与整页使用 `.eLoading`，挂载范围决定哪些内容暂不可用。只需单个按钮等待时直接使用异步动作。
- 通用组件的版本分支、原生玻璃、减少透明度和动态字体适配集中在 `EIosKit`；项目表达操作层级和 `eControlPlacement`，不在页面复制 `.glassEffect` / `.glass` 样式分支。内容卡不默认玻璃化，系统导航不重复叠材质。项目专属绘制确需新适配能力时先核对库接口，不用任意 View 包装器绕过边界。
- 遥控器方向盘、镜像控制等业务专用图形可在业务基础组件内自行适配，须记录具体文件、基础库缺口与验证边界；自行实现部分的系统适配、交互和可访问性由项目负责。既有项目按授权范围收敛散落的业务 UI。
- 展示、行为测试与最低/当前最新支持系统的实际交互分别验收；影响玻璃时覆盖 iOS 26 引入节点。按实际目标检查版本、平台依赖、主题装配和通用材质边界。候选或原型不标为稳定复用组件；应用获准升级后须更新锁定版本、重新构建并验证自己的入口。
- `EThemeManager` 管理外观偏好，App、扩展及独立 scene 依实际依赖装配 `EControlTheme`。

### macOS

- 在提供 `EStatusTone.color(_:)` 的版本，状态文字和图标从当前主题取色。普通灰、成功绿、警告琥珀色、危险红共用全局定义。替换 Lucide 图标时仍需明确指定状态。设置行按组放入 `ESettingsGroup`，不逐行绘制圆角。
- 标准设置从主窗口呈现附属模态框，沿用组件的系统材质侧栏。菜单栏、齿轮与 ⌘, 共用一个入口。字段简短说明使用锚定按钮的 `EHelpButton`。
- 悬停与选中采用局部反馈，避免整行闪动和夸张回弹。优先复用 `.eMotion` 和 `.eTransition`，验证键盘焦点与减少动态效果。
- 当前源码的设置组统一用 `ESettingsRow`，先选择对应静态方法，只有缺少合适的内置项时才用 custom。无图标时省略 `systemImage`，不要用空图标占位。标准主题已使用标准密度，仅在确需调整布局时调用 `applyingDensity`，不把字号偏好映射成密度。
- 菜单栏按 `EMenuBarExtra` 和 `EStatusMenuLayout` 组合。普通子菜单嵌套 `EDropdown`，仅为包含滑块或自定义预览的面板使用 `EStatusMenuSubmenus`。后者默认移入立即打开、移出延迟 280 ms 关闭。验证从设备行移入子菜单、键盘操作、关闭菜单后激活窗口。业务状态可叠加在菜单行上，保留辅助功能说明。
- 0.17.0 起，通用设置优先使用 `EBusinessStandardSettings` 与 `.eBusinessSettingsSheet`，购买使用 `.ePaywall` 或同一 `EPaywallView` 嵌入宿主。页面读取 `EControlTheme` 的语义色与字号。项目只装配业务数据和动作，使用自定义分类和开发者扩展入口加入产品专属设置。
### macOS 窗口与分组列表（5.3.0 源码）

- macOS 弹窗使用 `ESheet` 或 `EBusinessSheetHeader` 的 `toolbar` 插槽。复制、分享、帮助等操作直接放入插槽，继承与关闭按钮相同的点击区域和反馈。子组件禁止覆盖 `.eControlPlacement` 或自绘悬停底色。仅系统窗口工具栏使用 `.toolbar`，页内常驻操作组使用 `.contentToolbar`。标题栏和标签共享 `compactActionHeight`（标准 32 pt）。分段选择使用 `ESegmented`，macOS 默认高 36 pt。选中背景由控件滑动，业务只提供绑定和带 `.tag` 的选项。
- 工作区一律使用 `ETabs`。简单页面绑定数组。宿主管理会话时传入只读数组、非可选选择绑定、`addTitle`、`status` 和增删回调，在完成确认后更新数组。不要在外部另画加号。
- 单操作列表用 `EItemGroup(.summary, maxVisibleRows: 3)` 或 `EItemGroup(.compact)`，行用 `EItemRow(systemImage:tint:action:content:)`。分组负责背景、圆角、分隔线和滚动。设置项仍用 `ESettingsGroup`。
- 普通图标用 `EIcon("star")`。原生 Image 参数用 `Image(lucide: "star")`，已有 macOS 图标或图片可取 `.native`，原生菜单着色用 `EImage.menuIcon`，Apple 登录品牌标志专用 `EImage.appleSignInLogo`。

### 统一下拉与设置项（4.0.0，3.x 不可用）

- 先检查项目精确依赖。使用本契约时，两端下拉只用 `EDropdown`。操作菜单传 `EAction`，单选传 `Binding<Value>`，多选传 `Binding<Set<Value>>`，选择模式统一传 `[EDropdownOption<Value>]`。5.3.0 源码的分段选择用 `ESegmented`。
- 设置页只用 `ESettingsGroup` 和 `ESettingsRow` 的 `picker / toggle / value / navigation / action / destructive / input / slider`。普通行禁止手绘背景、分隔线和下拉箭头。进入子页用 navigation，直接执行用 action。
- 个性化优先 `ESettingsRow.custom("标题") { ... }` 替换右侧控件。整行布局无法复用时用 `ESettingsRow.custom { ... }`，分隔线和背景仍由分组负责。选择记忆由业务绑定现有持久化设置，组件不私存值。Lucide 图标使用 `systemImage:`。

### 按钮、文字与操作反馈

- 执行操作统一用 `EButton`，默认显示文字，传 `systemImage` 显示图文，再传 `iconOnly: true` 仅显示图标，弹出操作菜单用 `EDropdown`。AppleAppKit 3.0.1 起，macOS 内容区文字和图文按钮由主题统一绘制，系统工具栏和浮动操作保留原生样式。内容区和弹窗标题栏的普通纯图标按钮和纯图标菜单默认透明，悬停和按下背景分别使用主题的 colors.hover 和 colors.pressed。iOS 普通操作默认透明。3.1.0 起，macOS 内容区图文菜单、按钮、输入框和搜索框默认共用 `theme.size.action`（36 pt），菜单式选择器同步最小布局高度。工具栏、纯图标菜单和拆分菜单保留原生尺寸。下拉单选和多选均传 `EDropdownOption` 列表，触发器只展示当前选择。iOS 自定义复合标签自行布局指示器，纯图标菜单无需添加箭头。macOS 其余悬停、按下和焦点反馈由系统处理，iOS 触控区域至少 44 × 44 pt。持续选中使用 `.eActionSelected(_:)`，业务层无需指定位置、底色或按压样式。
- 执行动作用按钮，列出命令用 `EDropdown`，绑定选值用 `EDropdown`，显示自定义内容用 `EPopover`。只有系统 `.toolbar` 使用 `EToolbarIconItem`。
- 文本的主题语义使用 `EText` 或 `.eText(_:tone:)`；需要保留原生 Text 类型时使用锁定版本提供的 `ETextContent`。
- 3.0.1 的 `EMacKit` 标准密度下内容区文字与图文按钮最小高度为 36 pt，内容图标为 16 pt，控件和卡片圆角分别为 9、12 pt。升级时移除重复的背景、自定义按钮样式和固定高度，并复查窄窗口和大字号。支持 `applyingDensity` 的版本可选 `.compact`、`.standard`、`.comfortable`，密度与字号独立。应用有品牌或密度需求时，从标准主题改相应角色并在窗口或子树注入 `.eControlTheme(theme)`。组件读 `@Environment(\.eControlTheme)`，静态令牌仅反映标准主题。改强调色须同时验证 `onAccent` 在浅色、深色和增加对比度下的可读性。
- AppleAppKit 0.13.0 起，共享业务页面可选用 Mac 业务组件（0.19.0 起并入 `EMacUI`，此前为 `BusinessKitMac`）的设置面板、购买、帮助反馈、文件保存分享、快捷键、评分、账号与同步入口。应用提供自定义页面、商品、偏好保存与权限策略。设置场景及其弹层使用所选版本提供的入口，接口查 `foundations/apple/Docs/Mac-Business-Kit.md`。
- SwiftUI 提示使用 `.eAlert`，AppKit 原生返回码使用 `EAlert`，文件选择使用 `EFileDialog`。
