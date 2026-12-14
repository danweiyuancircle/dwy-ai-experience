# EProgress

ID: designkit.mac.progress
Module: EMacUI
Platform: macOS 26.0+
Package: 0.11.0

## 用途
展示外部任务的定量或不定量进度与明确操作。

## 能力
- 用法 — 用 onCancel 发起一次取消请求，需要阻断时使用 .eProgress。
- 确定进度 — EProgressValue 只接受 0 到 1 的有限值。
- 不确定进度 — progress 为 nil 时显示不确定指示。
- 显式操作 — 取消传 onCancel，其他操作放在 actions 插槽。

## 参数、状态与约束
用 EProgressValue 校验有限的 0...1 数值。请求取消不等于取消完成；示例等待独立确认，不启动真实任务。

示例只持局部 @State，切换组件或重置后恢复。bundle 参数默认 .main；目录显式注入所属资源 bundle，可复制到应用或带资源的 SwiftPM 消费方。预览设置集中在 Playground 顶部弹出层，当前窗口切换组件时保留，仅作用预览子树；系统信息与完整说明/代码默认折叠。

## 验证状态与已知限制
可用：编译示例直接调用公开 API；需宿主能力：窗口、键盘与辅助功能。资源/源码一致性有自动校验；macOS 26 前台交互、IME、VoiceOver、真实材质和跨窗口边缘仍需单独验收，展示状态不代表业务成功。
