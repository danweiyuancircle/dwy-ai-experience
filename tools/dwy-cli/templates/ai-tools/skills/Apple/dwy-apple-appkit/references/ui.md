# AppleAppKit 组件选型与迁移

涉及内购或订阅，先提醒用户在 App Store Connect 创建对应商品并核对 ID。所有环境只用后台商品，缺失时报告缺项并停用对应购买，禁止模拟商品、写死价格或调试解锁。

先读消费项目的 `Package.resolved`，核对实际 checkout 的 revision。下表按 0.33.0 编写。维护基础库时使用当前源码，维护应用时使用锁定版本的示例和公开声明。发现版本不符时先说明差异，不擅自升级应用。

<a id="macos-progress"></a>
## macOS 等待与进度选型（当前源码）

以下 macOS 进度接口从 AppleAppKit 0.39.0 起提供。先检查消费项目锁定的版本，按需要阻止的操作范围选择最小宿主，再判断有没有真实进度。

| 场景 | 选用 |
|---|---|
| 仅一个按钮等待 | 使用 EButton 异步动作，避免重复显示进度 |
| 列表行刷新，页面仍可操作 | `EProgressView()` 或 `EProgressView("正在读取")` |
| 上传、下载等可量化任务 | `EProgressView("上传", progress: ratio, hint: detail, onCancel: cancel)`，额外操作放入 actions |
| 当前卡片暂时不可编辑 | 在卡片上挂 `.eProgressView(running, title: Text("正在同步"))` |
| 整个窗口必须等待 | 在所属窗口根视图挂 `.eProgressView(running, title: Text("正在导出"), scope: .window, progress: ratio, onCancel: cancel)`。已有 sheet 时优先在里面展示行内进度 |

未知比例省略 progress，已知比例传有限的 0...1。局部遮罩显示百分比，行内和窗口显示进度条。onCancel 只请求取消，清理中传 phase: .cancelling，宿主确认结束后才关闭。示例见 `foundations/apple/Sources/macOS/emac-playground/Fixtures/ProgressViewExample.swift`。

迁移时将 ELoading、EProgress 合并到 EProgressView，将 .eLoading、.eProgress 合并到 .eProgressView，ELoading.Scope 改为 EProgressScope。EIcon、EShareButton、EStatusMenu 分别改为 EImage、EShareLink、EMenuBarExtra。iOS 沿用原接口。

## macOS 窗口工具栏（当前源码）

先核对消费项目锁定版本是否包含 `eWindowToolbarActions`。单图标用 `EToolbarIconItem`。文字和图标需要共享系统玻璃时，在撑满窗口的根视图用 `eWindowToolbarActions(compactBelow:moreTitle:primary:leading:trailing:)`。主操作与弹层锚点放 primary，前后放带标题的原生 Button，窄窗自动收进更多。阈值按宿主布局和本地化确定。主操作的 Label 用 `eToolbarBadge(_:)`，不要给组内按钮叠加玻璃、负偏移角标或重复绘制外框。示例见 `foundations/apple/Sources/macOS/emac-playground/EPlatformHostPreview.swift`。验证宽窄往返、隐藏操作、零和多位数角标及菜单动作。

## macOS 环境主题（当前源码）

- 在 App 创建一份基础主题，给主窗口、菜单栏和独立窗口复用。启用用户偏好时使用 `.eBusinessPreferences(preferences, theme: baseTheme)`，否则使用 `.eControlTheme(baseTheme)`。各组件读取环境主题，避免在子页面重新注入标准值。
- 当前标准主题普通浅色使用冷白配色，macOS 为白色主区和浅冷灰侧栏，iOS 为浅冷灰分组底和白色卡片。两端不透明强调底均使用 #076BE3 配白字，普通深色保留系统蓝。跟随用户强调色可设 `baseTheme.accent = Color(nsColor: .controlAccentColor)`。不透明强调色自动推导黑白前景，状态语义单独使用 success、warning、danger。系统焦点环、菜单、搜索按钮和选中材质留给 macOS。
- 侧栏和工具栏用 `.searchable`，内容区用 `ESearchField`，可编辑候选用 `EComboBox`。常规单选用 `EPicker`，长语言名需限制收起宽度时才传 selectedLabel 和 maxLabelWidth。普通子菜单嵌套 `EMenu`，含预览和滑块的面板才使用 `EStatusMenuSubmenus`。

- 系统控件的薄封装沿用系统原名，只加 `E` 前缀，如 `Button` 对应 `EButton`、`Picker` 对应 `EPicker`。组合组件按用途命名。布局、状态和修饰符直接使用 SwiftUI API，不为命名新增包装。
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

1. 在同版本 Playground 按组件名或用途搜索，查看状态、用法约束和 Swift 示例。跨组件组合看应用场景，涉及权限、登录、同步时再查集成指南和所需宿主配置。
2. 没有运行界面时，直接查 `foundations/apple/Sources/iOS/eios-playground/Fixtures/` 或 `foundations/apple/Sources/macOS/emac-playground/Fixtures/`。搜索 EToast 示例查看自定义图标，macOS 搜索 EProgressView、iOS 搜索 ELoading 查看加载范围。再核对对应 UI 模块的公开声明。示例中的定时器、演示数据和预览选项不进入产品。
3. 应用只引入所需 UI 产品，Playground 仅供开发。按 `foundations/apple/Docs/COMPONENT_SPECIFICATIONS.md` 和 `foundations/apple/Docs/DESIGN_TOKENS.md` 核对主题、字号、命中区域与交互状态。

## 先按任务选入口

从 0.35.0 起，耗时操作给 `ESheet` 传 `task: ESheetTask?`。`.running` 可传进度和取消回调，`.failed` 提供关闭与可选重试。传 `nil` 恢复正文和操作区。宿主负责取消任务、立即关闭或恢复上次结果，并忽略旧任务回调。

双端整卡点击用 `ECard(action:)`，移除外层按钮、透明底色与间距补偿。含独立控件时继续用 `ECard { … }`。macOS 自 0.33.0 支持，iOS 自 0.35.0 支持。iOS 正文卡保持实色，仅悬浮操作指定 `.eControlPlacement(.floating)`，由组件处理交互玻璃和降低透明度。

在 App 或独立 scene 根注入 `EControlTheme`。通用颜色、字号、间距、圆角由主题提供。iOS 与 macOS 对齐组件名和通用参数，各自保留触控或键鼠交互、字号和控件密度。工具栏与导航优先使用系统材质，正文和内容卡保持清晰。

当前源码下，macOS 导航搜索用 `.searchable`，行内搜索用 `ESearchField`，候选输入用 `EComboBox`，普通输入选 `EInputView`（明文或 `type: .password`，传 `showsClearButton: false` 隐藏清空按钮），iOS 选 `ETextField`（type 为 .text、.password 或 .search），布尔选择用 `EToggle`，分组用 `EForm(style: .grouped)`，设置行用 `ESettingsRow`，内容状态用 `EStateView`。版本差异见 `foundations/apple/CHANGELOG.md`。

| 用户任务 | 入口与约束 |
|---|---|
| 单个按钮等待操作完成 | `EButton` 传异步动作。只有多个入口共享忙碌状态时才外置状态。 |
| iOS 行内、局部或整页加载 | 行内 `ELoading()`，局部 `.eLoading(isLoading, title: title)`。整页挂到导航容器。已有弹窗直接嵌入 `ELoading(title)`。取消只请求停止，宿主清理结束再复位。 |
| iOS 任务进度 | `EProgress` 或 `.eProgress`，传 0...1 的 progress，未知可省略。onCancel 只请求取消，清理完成后再复位。 |
| 可错过的短反馈 | 根视图持有 `@State private var toast = EToastCenter()` 并挂载一次 `.eToast(toast)`。子视图复用所属宿主的实例，独立窗口各自持有。 |
| 需要持续阅读、撤销或重试 | 页面持有状态，使用已有字段、内容状态和操作控件。不能把必须处理的错误放进自动消失的提示。 |
| 必须确认或关闭 | SwiftUI 用 `.eAlert`，错误传 error 绑定。仅 AppKit 模态返回码用 `EAlert`。 |
| macOS 设置、帮助、菜单栏 | `EBusinessStandardSettings` 配合 `.eBusinessSettingsSheet`，简短说明用 `EHelpButton`。菜单栏用 `EMenuBarExtra` 和 `EStatusMenuLayout`，操作和状态由应用提供。 |

短反馈示例：`toast.show("已保存", tone: .success)`、`toast.show("已删除", systemImage: "trash")`。已解析原文用 `toast.show(verbatim: text)`。默认 `.neutral`，另有 `.success`、`.warning`、`.error`。自定义 SF Symbol 仅替换图标。新消息替换上一条并重新计时两秒，VoiceOver 下保留，macOS 悬停和聚焦也暂停。页面不再另设计时器。

交互动效按反馈、悬停、选择、排序或页面切换选择 `EMotionPreset`，随状态变化使用 `.eMotion`。插入与移除用 `.eTransition`。避免整行闪色和夸张回弹。

## 从 0.31.0 升到 0.32.0

- iOS 旧版没有统一的 `ELoading` 入口。升级时把 `ELoadingSheet` 和 `.eLoadingSheet` 按上表迁移，展示绑定改传布尔值，任务进度改用 `.eProgress`。
- 移除旧 Toast 消息绑定、`ENotice`、`ENoticeCenter`、`ENoticeHost` 和 `EInlineNotice`。逐处判断能否自动消失，保留页面必须展示的信息和业务动作。macOS 的 `EStatusTone.failure` 改为 `.error`，不要批量改写其他枚举的 failure。
- iOS 穷举 `EControlPlacement` 时处理 `.automatic`。升级前继续使用已锁定版本的公开接口。基础库不保留旧名转发，业务迁移由接入项目负责。

## 修改基础库后的验证

同步更新公开声明、库内调用、测试、示例和双语说明。从仓库根运行对应平台的示例和离线指南同步脚本，修改源文件后先生成，再用下列命令校验。不要直接改生成副本。

```sh
python3 -I foundations/apple/Sources/iOS/eios-playground/Scripts/sync-examples.py --check
python3 -I foundations/apple/Sources/macOS/emac-playground/Scripts/sync-examples.py --check
node foundations/apple/Sources/macOS/emac-playground/Scripts/sync-guides.mjs --ios --check
node foundations/apple/Sources/macOS/emac-playground/Scripts/sync-guides.mjs --check
```

共享接口分别编译两端。目录测试只能证明资源和索引一致。涉及显示或交互时，从真实入口检查明暗主题、长文案、辅助字号、减少动态效果、降低透明度和取消后恢复。
