# iOS 基础组件展示

最低 iOS 26。应用仅消费 `EIosKit` 公开产品，不依赖 ADBox 或 Mac UI。

在仓库根运行：

```sh
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodegen generate --spec foundations/apple/packages/iOS/eplayground/Hosts/IOSControls/project.yml
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild -project foundations/apple/packages/iOS/eplayground/Hosts/IOSControls/IOSControls.xcodeproj -scheme IOSControls -destination 'platform=iOS Simulator,name=YOUR_EXISTING_SIMULATOR' test
```

将 `YOUR_EXISTING_SIMULATOR` 替换为已有 iOS 26 或更新版本模拟器名称。`IOSControlsTests` 包含 `foundations/apple/Tests/EIosKitTests`；macOS 的 `swift test` 不代表这些 UIKit 测试已执行。

展示包含主题、按钮所有层级/角色/忙碌/禁用、菜单、Optional 单选、禁用与动态候选、分段、开关、普通/密码/搜索输入、字段错误、表单动作区、卡片、设置行、标签值、内容状态、状态 badge、无按钮轻提示、定量/不定量进度及取消阶段。数据均保存在展示视图的内存状态中，不调用业务服务。更改系统语言可查看中英文资源。

`IOSControlsUITests` 从实际界面验证：键盘输入保留空白并立即回写绑定、分段切换回写绑定、全宽主按钮左右边缘各仅触发一次。界面上的动作次数和选值来自展示状态，不需要产品调试旁路。

可访问性验证应覆盖长文本、375/393/430pt、辅助字号、横竖屏、iPad、安全区/键盘、VoiceOver、外接键盘、减少透明度/动态效果与增加对比度。iOS 26 起主次操作默认使用原生玻璃，选择普通材质可对照常规样式。构建与布局测试不能替代输入法、密码 AutoFill、触摸边缘及动态材质的现场验收。

字段用 `ETextField`，密码传 `type: .password`，搜索传 `type: .search`，前后附件用 leading 和 trailing。宿主拥有键盘收起、提交与取消，组件不替业务校验或 trim 输入。

每个页面或窗口用 `@State private var toast = EToastCenter()` 持有状态，在根视图挂载一次 `.eToast(toast)`。调用 `toast.show("已复制")` 或 `toast.show("已删除", systemImage: "trash")`，动态原文用 `toast.show(verbatim: text)`。支持 `.neutral`（默认）、`.success`、`.warning`、`.error`。图标可替换为 Lucide SVG，颜色跟随状态。新消息替换旧消息，重新计时两秒。VoiceOver 下保留提示。持续信息和操作由页面提供。

传入 `--feedback-preview` 可直接预览反馈组件，附加 `--feedback-dark` 验证深色。UI 回归 `testFeedbackToastsDismissWithoutActions` 检查两种外观下的轻提示与自动消失。

`EProgressValue` 在外部边界拒绝无效值；任务取消请求与真实取消结果分别由业务回写，组件不启动或取消业务任务。

系统提示、确认和错误使用 `.eAlert`，取消不执行业务动作。错误原文通过可选绑定传入，关闭清空。见 `foundations/apple/Docs/IOS_DESIGN_SYSTEM.md`。

`--dialogs-preview` 可直接预览三类弹框。UI 回归覆盖中英文提示与关闭再开、确认/取消与调用次数、危险按钮，以及错误原文和关闭后的绑定清理；操作只修改内存计数，不删除文件或调用业务服务。

## 组件 Playground

同一工程的 `IOSPlayground` target（scheme `IOSPlayground`，入口 `foundations/apple/packages/iOS/eplayground/Hosts/IOSControls/PlaygroundApp/IOSPlaygroundApp.swift`）承载 `EIOSPlayground` 产品：组件目录、详情预览、示例状态切换与重置、能力与约束说明、可复制 Swift 示例、主题与令牌、动效、应用场景和离线指南。不含在 `IOSControls` 的 UITest 目标内，不改变其界面层级。

```sh
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodegen generate --spec foundations/apple/packages/iOS/eplayground/Hosts/IOSControls/project.yml
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild -project foundations/apple/packages/iOS/eplayground/Hosts/IOSControls/IOSControls.xcodeproj -scheme IOSPlayground -destination 'platform=iOS Simulator,name=YOUR_EXISTING_SIMULATOR' build
```

或在 Xcode 打开 `foundations/apple/packages/iOS/eplayground/Hosts/IOSControls/IOSControls.xcodeproj`，选择 `IOSPlayground` scheme 运行。iPhone 为单栏导航，iPad 宽屏为双栏。目录、文档、搜索逻辑的测试在 macOS 执行 `swift test --filter EIOSPlaygroundTests`；视图渲染、复制与自适应布局需在模拟器或真机人工确认。详见 `foundations/apple/packages/iOS/eplayground/README.md`。
