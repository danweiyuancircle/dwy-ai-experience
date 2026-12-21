# EMacUI 独立展示

最低 macOS 26、Apple Silicon；通过可选公开产品 `EMacPlayground` 展示 `EMacUI`，不引用 ADBox。由根 `Package.swift` 的 `MacControlsGallery` executable target 构建。

默认入口装配 `EPlayground()`。屏幕顶部菜单栏的四格图标打开真实状态菜单；悬停“外观”可切换整个应用的外观，点击底部“设置”会回到主窗口并打开设置 sheet。主窗口齿轮和 ⌘, 进入同一面板。菜单栏、主窗口和设置共用一份应用偏好。

在“通用组合组件”中选择 `EHelpButton`，可分别在页面和 sheet 内打开锚定问号的说明。在“基础组件”的“原生基础组件”中选择 `EProgressView`，点击“运行 5 秒任务”查看当前窗口的模态进度，并体验取消与完成。

目录支持检索、状态预览、局部明暗/语言/字号覆盖，并提供双语用法和可复制 Swift。详情页的预览覆盖只作用于演示区域。维护入口与同源校验见 `foundations/apple/Sources/macOS/emac-playground/README.md`。

通过 `swift run MacControlsGallery --page designkit.mac.sheet` 可直接打开 Sheet 示例。普通表单提供键盘保存与取消，业务设置展示标准侧栏分类及「帮助与反馈」「关于」。

通过 `swift run MacControlsGallery --platform-host-preview` 直接打开平台对话框示例。打开 sheet 后，验证输入框焦点、Return 触发 Done、Escape 触发 Cancel；点击底页或按 Command-B 不得增加底页计数，关闭后应恢复。此示例不执行文件修改。

可本地化文字传 `LocalizedStringResource`；原文传 `Text(verbatim:)`，组合框动态原文标题使用 `EComboBox(verbatim:text:suggestions:onEditingEnded:onCommit:)`。资源属于消费项目时在资源上明确 bundle；库不读取 ADBox 本地化单例。

建议输入采用 `NSComboBox`，显式 `completes=false`，弹出窗口/滚动/屏幕定位/辅助功能由 AppKit 管理；输入只更新绑定，失焦回调与显式提交分开。候选变动不写业务历史。上下键循环、中文输入法候选优先、Esc保留原文、鼠标选择仅提交一次，以及窗口上下边缘/ScrollView内弹出仍需前台交互验收；离屏单元测试不证明这些行为。

每个页面或窗口用 `@State private var toast = EToastCenter()` 持有状态，在根视图挂载一次 `.eToast(toast)`。调用 `toast.show("已复制")` 或 `toast.show("已删除", systemImage: "trash")`，动态原文用 `toast.show(verbatim: text)`。支持 `.neutral`（默认）、`.success`、`.warning`、`.error`。图标可替换为 SF Symbol，颜色跟随状态。新消息替换旧消息，重新计时两秒。VoiceOver 下保留提示。持续信息和操作由页面提供。

任务进度必须先通过 `EProgressValue` 校验，非法外部值由业务转成错误，不显示伪造百分比。

当前定向测试覆盖原生配置、输入/提交/失焦边界、候选稳定性、长文案、四种外观的静态品牌对比、进度边界、提示生命周期策略与带插值的独立资源bundle/locale。macOS 26 运行、真实 VoiceOver、输入法、屏幕边缘、颜色合成与完整示例 GUI 验收仍需单独记录。
