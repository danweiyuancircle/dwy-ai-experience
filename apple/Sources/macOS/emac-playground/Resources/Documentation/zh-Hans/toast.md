# EToast

ID: designkit.mac.toast
Module: EMacUI
Platform: macOS 26.0+
Package: 0.11.0

## 用途
通过外部消息 Binding 展示简短非关键成功提示。

## 能力
- 短暂消息 — 绑定 EToastMessage?，自动清除。
- 自动消失 — dismissAfter 默认两秒，替换消息会重新计时。
- 原文或本地化 — 运行时文字用 EToastMessage(verbatim:)。
- 公告 — 消息会向辅助技术播报，dismissTitle 为关闭动作命名。
- 窗口位置 — 对内容根视图使用 `.eToast`，提示浮在底边上方，文字跟随主题正文字号。

## 参数、状态与约束
两秒计时在悬停、焦点或 VoiceOver 时暂停；替换和销毁取消旧任务。重要失败使用 ENotice。相同文字的再次消息也有新身份。

示例只持局部 @State，切换组件或重置后恢复。bundle 参数默认 .main；目录显式注入所属资源 bundle，可复制到应用或带资源的 SwiftPM 消费方。预览设置集中在 Playground 顶部弹出层，当前窗口切换组件时保留，仅作用预览子树；系统信息与完整说明/代码默认折叠。

## 验证状态与已知限制
可用：编译示例直接调用公开 API；需宿主能力：窗口、键盘与辅助功能。资源/源码一致性有自动校验；macOS 26 前台交互、IME、VoiceOver、真实材质和跨窗口边缘仍需单独验收，展示状态不代表业务成功。
