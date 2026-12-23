# EToggle

ID: designkit.mac.toggle
Module: EMacKit
Platform: macOS 26.0+
Package: 0.11.0

## 用途
用原生开关表达即时布尔选择。

## 能力
- 用法 — 勾选框使用 style: .checkbox。
- 二态设置 — 绑定 Bool，采用原生开关样式。
- 可访问标题 — title 即辅助功能名称，需要隐藏视觉标签时用 labelsHidden。
- 标题形式 — 支持 LocalizedStringResource，或保留 bundle 与 verbatim 语义的 Text。

## 参数、状态与约束
Binding 表示选择，不表示远端保存成功。隐藏视觉标签后仍须保留可访问名称。

示例只持局部 @State，切换组件或重置后恢复。bundle 参数默认 .main；目录显式注入所属资源 bundle，可复制到应用或带资源的 SwiftPM 消费方。预览设置集中在 Playground 顶部弹出层，当前窗口切换组件时保留，仅作用预览子树；系统信息与完整说明/代码默认折叠。

## 验证状态与已知限制
可用：编译示例直接调用公开 API；需宿主能力：窗口、键盘与辅助功能。资源/源码一致性有自动校验；macOS 26 前台交互、IME、VoiceOver、真实材质和跨窗口边缘仍需单独验收，展示状态不代表业务成功。
