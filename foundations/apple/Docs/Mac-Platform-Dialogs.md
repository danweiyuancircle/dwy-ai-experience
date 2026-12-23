# macOS 平台对话框与窗口

`EMacKit` 提供 `ESheet`、`EAlert`、`EFileDialog`、`EToolWindow` 和 `ESettingsWindowChrome`。系统适配在 `foundations/apple/packages/macOS/ekit/UI/Design/` 集中维护。

## 对话框

`EAlert` 接受宿主已解析的标题、说明与操作数组，返回原生 `NSApplication.ModalResponse`。按钮顺序不变；`.destructive` 不绑定 Return，`.cancel` 使用 Escape。表单内容放 `accessoryView`，校验通过 `setActionEnabled(_:at:)` 更新，密码在对话框结束后由宿主清空。

SwiftUI 错误弹框使用 `.eAlert(_:error:dismissTitle:)`。传入非 nil 消息后显示原生弹框，关闭时清空绑定，重试由业务另行发起。

## 模态弹框与侧栏

需要独占输入的弹框使用系统模态：SwiftUI `.sheet`、`.alert`、`.confirmationDialog`，或 AppKit `beginSheet` / `runModal`。macOS sheet 附着在所属窗口上，系统负责窗口级输入隔离、焦点和辅助功能；确认按钮用 `.keyboardShortcut(.defaultAction)`，取消按钮用 `.keyboardShortcut(.cancelAction)`。应用级 `Commands` 中会修改底页数据的命令，由宿主按同一呈现状态禁用。

表单在窗口内容上用 `.eSheet(isPresented:)` 或 `.eSheet(item:)` 呈现，正文可用 `ESheet` 统一标题、滚动区和底部操作。底部已有取消按钮时可省略标题栏关闭入口；需要在取消时放弃修改的表单由宿主维护草稿。设置使用 `.eBusinessSettingsSheet` 复用原生呈现和标题栏，由 `EBusinessSettingsPanel` 管理侧栏和分类正文。

从 0.34.0 起，弹窗宿主给同一流程指定稳定尺寸。用 `ESheet(title:layout:onClose:)` 的正文闭包切换状态，可选 `toolbar` 和 `footer` 留在正文之外。默认 `.scroll` 给表单提供滚动和边距，`.center` 用于状态提示，高度不足时滚动，`.fill` 用于预览和自带滚动的内容。

从 0.35.0 起，耗时操作给 `ESheet` 传 `task: ESheetTask?`。`.running` 可传进度和取消回调，`.failed` 提供关闭与可选重试。传 `nil` 恢复正文和操作区。宿主负责取消任务、立即关闭或恢复上次结果，并忽略旧任务回调。

不用 overlay、ZStack 或透明拦截层在内容区叠加模拟模态。AppleAppKit 0.10.0 / 0.10.1 的 `eWindowOverlay` 已在 0.11.0 移除：页内叠加须自行拦截鼠标、键盘、快捷键、菜单与焦点，范围难以完整覆盖。迁移时把面板内容放入 `.sheet`，删除宿主为页内弹框补的菜单阻断与事件监听。

在 SwiftUI 原生分栏的侧栏内容上使用 `.ePreventsSidebarCollapse()`，让所属分栏项保持展开。侧栏宽度和工具栏入口仍由宿主管理。

## 文件与目录选择

`EFileDialog.chooseFile` 保留类型过滤，`chooseDirectory` 仅选择目录，两者取消返回 nil。组件只负责系统选择器展示，不读取所选文件、不存书签、不调用 `stopAccessingSecurityScopedResource()`。系统选择器产生的隐式 scope 和后续显式 scope 均由业务原有生命周期管理。

## 窗口宿主

确认操作使用 `EAlert`。`EToolWindow` 提供可缩放的独立工具窗，通过 `setContent` 安装内容。需要 AppKit 面板行为时，宿主使用 `NSPanel`，显式设置关闭策略，负责任务取消、代理和授权的生命周期。

工具窗与主窗口共用偏好时调用 `window.setContent(preferences: preferences, theme: baseTheme) { … }`。传入未应用字号的主题，避免二次缩放。独立工具窗只需传 `theme`。Mac 首启默认跟随系统，已有偏好不变。需要其他默认值时在应用初始化阶段调用 `configureDefault`。移除 `EThemeManager.isSystemStatusBarWindow`，不再遍历并改写窗口外观。希望随应用变化的 AppKit 窗口应保持 `appearance = nil`。

窗口内容默认接入共享控件主题；语言、locale 和应用主题实例由宿主显式注入。SwiftUI Settings 场景通过 `ESettingsWindowChrome` 在挂载后应用统一标题栏与缩放策略。

`EMainWindow(id:)` 统一 Window 菜单和 Dock 的主窗恢复。SwiftUI 场景使用同一个 ID，并把 `main.marker` 放进场景内容的 `.background`。AppKit 宿主直接设置目标窗的 `identifier = main.identifier`。显式菜单入口调用 `main.show { openWindow(id: sceneID) }`，优先调前同 ID 的非最小化窗口，其次恢复已最小化窗口，最后由宿主新建。工具窗和设置窗使用各自的标识。

要接管 Dock 重开，在宿主的 `NSApplicationDelegate.applicationShouldHandleReopen(_:hasVisibleWindows:)` 中返回 `main.handleDockReopen(in: sender, hasVisibleWindows: flag, open: openMain)`。宿主须在主场景挂载时保存可用的开窗动作，使动作在旧窗关闭后仍可调用。仍有可见窗时由 AppKit 处理激活。

## 开发预览

`EMacPlayground` 的 `ESheet` 页面可以打开通用表单和标准业务设置。独立 `EPlatformHostPreview()` 可以测试原生窗口的焦点、确认框、目录选择器和工具窗，也可作为 `EPlayground(projectTitle:)` 的宿主示例内容使用。
