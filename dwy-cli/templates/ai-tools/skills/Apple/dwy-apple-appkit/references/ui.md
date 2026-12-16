# AppleAppKit 组件选型与迁移

先读消费项目的 `Package.resolved`，核对实际 checkout 的 revision。下表按 0.33.0 编写。维护基础库时使用当前源码，维护应用时使用锁定版本的示例和公开声明。发现版本不符时先说明差异，不擅自升级应用。

## 单一专业版与开发者选项（0.37.0）

应用根在主线程创建一次 `EStoreKitPurchaseStore(configuration: .init(lifetime: …, monthly: …, annual: …))`。未上架的周期省略。配置式初始化自动开始监听，前台调用 `refreshEntitlements()`。两端付费墙使用 `EPurchaseStore(storeKitStore:)`。购买结果区分取消、待批准和成功。测试环境不显示生产订阅管理入口。

macOS 的 `EBusinessDeveloperSettings(unlockAll:)` 通过尾随闭包追加应用控件。传 nil 可只放应用控件。iOS 使用 `EDeveloperUnlockRow(isOn:)`。仅在 DEBUG 下绑定 `debugUnlockAll`，关闭立即恢复真实权益。应用扩展用 `EPurchaseAccess` 合并真实购买、业务试用与独立开关，不持久化调试后的 isPro。

## 控件边框迁移

含 `EControlTheme.borderWidth` 的版本，两端自绘控件统一读取 `theme.borderWidth`（默认 1pt）和 `theme.colors.border`。原 iOS `hairline(displayScale:)` 已移除。卡片悬停等局部描边改写 `colors.border`，`colors.separator` 只用于分隔线。旧版应用先核对依赖，禁止直接调用未发布的接口。

## 从 Playground 查到真实调用

1. 在同版本 Playground 按组件名或用途搜索，查看状态、用法约束和 Swift 示例。跨组件组合看应用场景，涉及权限、登录、同步时再查集成指南和所需宿主配置。
2. 没有运行界面时，直接查 `apple/Sources/iOS/eios-playground/Fixtures/` 或 `apple/Sources/macOS/emac-playground/Fixtures/`。搜索 EToast 示例查看自定义图标，搜索 ELoading 示例查看加载范围。再核对对应 UI 模块的公开声明。示例中的定时器、演示数据和预览选项不进入产品。
3. 应用只引入所需 UI 产品，Playground 仅供开发。按 `apple/Docs/COMPONENT_SPECIFICATIONS.md` 和 `apple/Docs/DESIGN_TOKENS.md` 核对主题、字号、命中区域与交互状态。

## 先按任务选入口

从 0.35.0 起，耗时操作给 `ESheet` 传 `task: ESheetTask?`。`.running` 可传进度和取消回调，`.failed` 提供关闭与可选重试。传 `nil` 恢复正文和操作区。宿主负责取消任务、立即关闭或恢复上次结果，并忽略旧任务回调。

双端整卡点击用 `ECard(action:)`，移除外层按钮、透明底色与间距补偿。含独立控件时继续用 `ECard { … }`。macOS 自 0.33.0 支持，iOS 自 0.35.0 支持。iOS 正文卡保持实色，仅悬浮操作指定 `.eControlPlacement(.floating)`，由组件处理交互玻璃和降低透明度。

在 App 或独立 scene 根注入 `EControlTheme`。通用颜色、字号、间距、圆角由主题提供。iOS 与 macOS 对齐组件名和通用参数，各自保留触控或键鼠交互、字号和控件密度。工具栏与导航优先使用系统材质，正文和内容卡保持清晰。

当前源码下，输入统一选 `ETextField`（type 为 .text、.password 或 .search），布尔选择用 `EToggle`，分组用 `EForm(style: .grouped)`，设置行用 `ESettingsRow`，内容状态用 `EStateView`。版本差异见 `apple/CHANGELOG.md`。

| 用户任务 | 入口与约束 |
|---|---|
| 单个按钮等待操作完成 | `EButton` 传异步动作。只有多个入口共享忙碌状态时才外置状态。 |
| 行内、局部或整页加载 | 行内 `ELoading()`，局部 `.eLoading(isLoading, title: title)`。iOS 整页挂到导航容器，macOS 窗口独占加 `scope: .window`。已有弹窗直接嵌入 `ELoading(title)`。取消只请求停止，宿主清理结束再复位。 |
| 任务进度 | `EProgress` 或 `.eProgress`，传 0...1 的 progress，未知可省略。onCancel 只请求取消，清理完成后再复位。 |
| 可错过的短反馈 | 根视图持有 `@State private var toast = EToastCenter()` 并挂载一次 `.eToast(toast)`。子视图复用所属宿主的实例，独立窗口各自持有。 |
| 需要持续阅读、撤销或重试 | 页面持有状态，使用已有字段、内容状态和操作控件。不能把必须处理的错误放进自动消失的提示。 |
| 必须确认或关闭 | SwiftUI 用 `.eAlert`，错误传 error 绑定。仅 AppKit 模态返回码用 `EAlert`。 |
| macOS 设置、帮助、菜单栏 | `EBusinessStandardSettings` 配合 `.eBusinessSettingsSheet`，简短说明用 `EHelpButton`。菜单栏用 `EStatusMenu` 系列，操作和状态由应用提供。 |

短反馈示例：`toast.show("已保存", tone: .success)`、`toast.show("已删除", systemImage: "trash")`。已解析原文用 `toast.show(verbatim: text)`。默认 `.neutral`，另有 `.success`、`.warning`、`.error`。自定义 SF Symbol 仅替换图标。新消息替换上一条并重新计时两秒，VoiceOver 下保留，macOS 悬停和聚焦也暂停。页面不再另设计时器。

交互动效按反馈、悬停、选择、排序或页面切换选择 `EMotionPreset`，随状态变化使用 `.eMotion`。插入与移除用 `.eTransition`。避免整行闪色和夸张回弹。

## 从 0.31.0 升到 0.32.0

- 旧版没有统一的 `ELoading` 入口。升级时把 `ELoadingSheet` 和 `.eLoadingSheet` 按上表迁移，展示绑定改传布尔值，任务进度改用 `.eProgress`。
- 移除旧 Toast 消息绑定、`ENotice`、`ENoticeCenter`、`ENoticeHost` 和 `EInlineNotice`。逐处判断能否自动消失，保留页面必须展示的信息和业务动作。macOS 的 `EStatusTone.failure` 改为 `.error`，不要批量改写其他枚举的 failure。
- iOS 穷举 `EControlPlacement` 时处理 `.automatic`。升级前继续使用已锁定版本的公开接口。基础库不保留旧名转发，业务迁移由接入项目负责。

## 修改基础库后的验证

同步更新公开声明、库内调用、测试、示例和双语说明。从仓库根运行对应平台的示例和离线指南同步脚本，修改源文件后先生成，再用下列命令校验。不要直接改生成副本。

```sh
python3 -I apple/Sources/iOS/eios-playground/Scripts/sync-examples.py --check
python3 -I apple/Sources/macOS/emac-playground/Scripts/sync-examples.py --check
node apple/Sources/macOS/emac-playground/Scripts/sync-guides.mjs --ios --check
node apple/Sources/macOS/emac-playground/Scripts/sync-guides.mjs --check
```

共享接口分别编译两端。目录测试只能证明资源和索引一致。涉及显示或交互时，从真实入口检查明暗主题、长文案、辅助字号、减少动态效果、降低透明度和取消后恢复。
