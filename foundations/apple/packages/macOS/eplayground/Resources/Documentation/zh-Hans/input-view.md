# EInput

ID: designkit.mac.input-view
Module: EMacKit
Platform: macOS 26.0+
Package: 5.0.0

## 用途
输入明文或密码。清空时保留焦点，不触发提交。

## 能力
- 输入模式 — 默认明文，type: .password 使用原生 SecureField 遮蔽输入。
- 清空按钮 — 仅在输入框聚焦且有内容时显示，清空后保留焦点。传 showsClearButton: false 隐藏。
- 标题即占位 — title 同时是占位文字和辅助功能名称。
- 标题形式 — 支持 LocalizedStringResource 或 Text。

## 参数、状态与约束
不裁剪空白、不改大小写、不保存历史、不执行业务校验。示例显示 明文输入的提交次数；输入法组合文本必须保留。

示例只持局部 @State，切换组件或重置后恢复。bundle 参数默认 .main；目录显式注入所属资源 bundle，可复制到应用或带资源的 SwiftPM 消费方。预览设置集中在 Playground 顶部弹出层，当前窗口切换组件时保留，仅作用预览子树；系统信息与完整说明/代码默认折叠。

## 验证状态与已知限制
可用：编译示例直接调用公开 API；需宿主能力：窗口、键盘与辅助功能。资源/源码一致性有自动校验；macOS 26 前台交互、IME、VoiceOver、真实材质和跨窗口边缘仍需单独验收，展示状态不代表业务成功。
