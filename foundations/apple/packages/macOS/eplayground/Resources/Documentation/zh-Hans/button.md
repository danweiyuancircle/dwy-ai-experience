# EButton

ID: designkit.mac.button
Module: EMacKit
Platform: macOS 26.0+
Package: 5.2.0

## 用途
触发明确操作，保留原生主次、危险、忙碌和禁用语义。

## 能力
- 内容操作栏 — 给页内操作组设置 `.eControlPlacement(.contentToolbar)`，次要按钮无边框。试用添加、刷新和收藏，观察计数、忙碌和开关状态。切换预览强调色可对照主操作与危险操作。
- 标签 — 只传标题显示文字，传 systemImage 显示图文，增加 iconOnly: true 仅显示图标。标题保留为辅助功能名称和悬停提示。
- 强调度 — 文字和图文按钮默认使用 secondary，跟随系统样式。主操作用 primary。内容区和弹窗标题栏的普通纯图标按钮默认透明，悬停和按下背景分别使用主题的 colors.hover 和 colors.pressed。星标使用独立的原生 Toggle。
- 角色 — ButtonRole.destructive 将着色切换为危险色。
- 忙碌 — 显示小型进度并仅禁用当前按钮。使用 systemImage 的按钮在原图标位置转圈，保持按钮尺寸。
- 异步动作 — 传入 async 闭包时按钮自动转圈、忽略连点，动作返回后恢复。
- 自定义标签 — ViewBuilder 标签可放 Lucide SVG 或图片，仅图标时必须提供可访问名称。

## 参数、状态与约束
异步动作自行处理失败反馈；多个入口共享状态时用 isBusy。忙碌仅禁用此按钮；示例只增加局部计数。

示例只持局部 @State，切换组件或重置后恢复。bundle 参数默认 .main；目录显式注入所属资源 bundle，可复制到应用或带资源的 SwiftPM 消费方。预览设置集中在 Playground 顶部弹出层，当前窗口切换组件时保留，仅作用预览子树；系统信息与完整说明/代码默认折叠。

## 验证状态与已知限制
可用：编译示例直接调用公开 API；需宿主能力：窗口、键盘与辅助功能。资源/源码一致性有自动校验；macOS 26 前台交互、IME、VoiceOver、真实材质和跨窗口边缘仍需单独验收，展示状态不代表业务成功。
