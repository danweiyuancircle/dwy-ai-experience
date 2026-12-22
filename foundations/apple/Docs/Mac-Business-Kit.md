# EMacUI

`EMacUI` 是 AppleAppKit 中可选的 macOS 业务 UI 产品。它把应用设置、购买、支持和账号页面组合进 `EMacUI` 的主题与控件。App 选择要使用的页面，并提供自己的内容、商品及服务。

在仓库根目录运行 `swift run MacBusinessGallery`，可预览共享界面和接入示例。示例账号和购买为本地模拟，文件保存、分享和偏好选择使用系统及基础库实现。示例源码位于 `foundations/apple/Examples/MacBusiness/Sources/MacBusinessGallery/`。

## 买断与订阅（0.37.0）

在主线程创建一次服务，应用根持有该实例。仅买断时省略两个周期。价格来自 StoreKit。

```swift
let purchases = EStoreKitPurchaseStore(configuration: .init(
    lifetime: "example.pro.lifetime", monthly: "example.pro.monthly", annual: "example.pro.annual"
))
let paywall = EPurchaseStore(storeKitStore: purchases)
#if DEBUG
let developer = EBusinessDeveloperSettings(unlockAll: Bindable(purchases).debugUnlockAll) {
    Text("Diagnostics")
}
#endif
```

配置式初始化自动加载。前台刷新调用 `try await purchases.refreshEntitlements()`。授权检查用 `isPurchased`，同步到扩展用 `purchasedProductIDs` 和 `subscriptionExpirationDate`。试用由应用提供到期时间，交给 `EPurchaseAccess` 计算。测试开关只覆盖显示与使用权限，开启期间禁止购买和恢复。传 `unlockAll: nil` 仅展示自定义内容。

## 接入顺序

以下名称自 0.22.0 起适用，默认生成模板使用同版 API。0.21.0 及更早版本使用旧名称，升级时见 `foundations/apple/Docs/UI_FOUNDATION_IMPLEMENTATION.md` 的命名迁移说明。

macOS 弹窗的显式关闭入口使用 `ESheetCloseButton`，与标题同行。宿主提供本地化名称和关闭回调。组件保留 Esc 和扩大的点击区域，关闭和相邻操作共用反馈。普通图标操作使用 `EButton` 并传 `iconOnly: true`。

1. macOS target 链接 `EMacUI`，使用一个 `EBusinessPreferences` 实例。在主窗口、SwiftUI `Settings` 场景以及独立 AppKit 宿主根视图注入 `.eBusinessPreferences(preferences, theme:)`。已有自定义配色可以传入应用的 `EControlTheme`。
2. 使用 `.eBusinessSettingsSheet(isPresented:standard:)` 打开主窗口所属的原生弹框。普通项目给 `EBusinessStandardSettings` 传 preferences、shortcuts、解锁状态与操作、开发者选项、帮助反馈和关于配置。多分类使用玻璃侧栏，单分类直接展示正文。普通设置行可省略图标，控件读取当前环境主题。额外业务分类使用 `customSections`，已有特殊存储或反馈流程可使用内容构造入口。
3. 购买入口通过 `.ePaywall(isPresented:configuration:store:onUnlocked:)` 挂到所属窗口。用 `EPaywallConfiguration` 配置标题、方案、权益和法律链接，从 StoreKit 商品取得实际价格。
4. 各商品的 `EPaywallPlan.billing` 对应 `.monthly`、`.annual` 或 `.lifetime`，只传入实际经营的档位。每个商品的价格、可购买状态、恢复结果和有效权益由同一购买服务提供。新项目模板以一个实际配置的买断商品为例，三档示例见 MacBusinessGallery。宿主应在设置弹框关闭后再展示付费弹框。
5. Debug 构造 `EBusinessDeveloperSettings(unlockAll:)`，提供只影响本机调试的权益绑定，其他开发选项通过其内容闭包追加。Release 使用 `EBusinessDeveloperSettings()`。把隐私链接放进帮助与反馈页，关于页使用 `EBusinessAboutSettings` 自动展示应用图标、名称、版本和评分，不在外层重复添加品牌页头。账号、同步和独有工具按业务需要作为扩展。

快捷键页支持两种接入。使用 `EBusinessShortcutStore` 时，宿主声明命令并在对应菜单、按钮或后台回调执行它。已有物理键码或账号范围存储的项目使用 `EBusinessShortcutsView` 的分组绑定入口，把改键和显式清除写回原存储；全局监听时机由宿主决定。两种方式共用原生录制器，无需新增系统监听权限。

| 能力 | 共享入口 | 应用提供 |
| --- | --- | --- |
| 语言、外观、字号 | `EBusinessPreferences`、`EBusinessGeneralSettings` | 支持语言、主题，或绑定既有偏好存储 |
| 购买、恢复与解锁 | `EPurchaseStore` 配 `ELifetimeStore`、`EStoreKitPurchaseStore` 或自有服务 | 商品 ID、推荐方案、权益要求和解锁后的操作 |
| 帮助与反馈 | `EHelpCenter` | 在应用内显示 FAQ，文档链接交给系统浏览器。传入 `contacts` 后通过 `EFeedbackCenter` 展示渠道。作为 sheet 展示时传入 `onClose` |
| 文件分享与另存为 | `EFileActions(fileName:load:)` | 提供文件名和数据加载闭包。已有文件由应用持有访问权直到操作结束 |
| 诊断分享 | `EFileActions.logs(appName:)` | 独立使用显示分享按钮。设置页直接放入 `EFileActions.logs(appName: "Example", settingsTitle: Text("Diagnostics"))`，可用 `detail` 提供副标题。整行打开系统分享面板，无需再套按钮。启动时用 `EAppLog.bootstrap(config:)` 配置应用独立日志目录 |
| 快捷键 | `EBusinessShortcutsView`、`EBusinessShortcutStore` | 动作与默认组合。全局热键交给 App 提供的注册器，应用内动作使用得到的 `KeyboardShortcut` |
| 评分 | `EBusinessReviewRow`、`EBusinessReviewPrompter` | App Store 评分地址、触发事件、次数和冷却时间 |
| 登录与同步状态 | `EBusinessAccountView`、`EBusinessSyncView` | `EAuthSessionStore`、登录入口以及 `ESyncCoordinator` 或既有状态快照 |

## 反馈入口迁移（0.43.0）

破坏性变更。将 `EFeedbackContacts` 替换为 `EFeedbackCenter(contacts:)`。`EBusinessHelpSettings` 移除 `feedback`、`showFeedback` 和 `feedbackOptions`，改用 `contacts: [EFeedbackContact] = []`。原先关闭反馈的场景传入空数组。`EHelpCenter` 和设置页可以复用同一份渠道配置。预设渠道和自定义动作见 [意见反馈](COMPONENT_SPECIFICATIONS.md#11b-意见反馈)。

## 诊断分享（0.43.0）

破坏性变更。将 `EFileActions.logs(fileNamePrefix:)` 改为 `EFileActions.logs(appName: "MacBusinessGallery")`，传入实际应用名称。诊断入口移除了独立的“另存为”按钮，通用文件操作不变。

分享的 ZIP 包含当前应用日志和 `diagnostics.json`。诊断信息包括应用名称、版本、构建号、macOS 版本、硬件型号、芯片和总内存。应用应使用专属日志目录，避免将用户文件混入归档。由用户在系统分享面板选择目标或取消。

## 应用自定义

`EMacGlobalHotkey` 提供系统级热键注册。调用方传入 macOS 虚拟键码与 `NSEvent.ModifierFlags`，并在应用级状态持有返回的实例。注册失败会抛错，松键时在主线程调用动作。禁用或改绑前显式调用 `invalidate()`，确保旧组合立即释放。需要跟随连接、前后台或功能开关时，由宿主根据状态建立或释放注册。注册使用系统热键接口，无需监听所有按键或申请辅助功能权限。

`EBusinessShortcutStore` 的全局设置仍通过 `applyGlobal` 接入。其设置按字符保存，`EMacGlobalHotkey` 接收物理键码，宿主应采用与其录入方式一致的转换。只需要固定组合时可直接使用 `EMacGlobalHotkey`。`MacBusinessGallery` 提供显式启停示例，并用热键调前主窗。

使用云端偏好的应用可以用 `EBusinessGeneralSettings(languages:language:appearance:textSize:)` 接回自己的写入流程，并把生效的字号和语言注入各自窗口。登录、注销、同步开始和停止沿用应用的生命周期管理。

从已受限的操作打开购买时，在 `onUnlocked` 接收变更后的权益。业务操作等所属弹框关闭再继续，应用可根据返回的商品与自己的权益规则决定是否执行。

在消费 App 验收浅色、深色和增加对比度外观，检查菜单和快捷键、焦点恢复、权限弹框、文件访问与 StoreKit 沙盒购买。使用外部账号时另做登录与切号同步测试。
