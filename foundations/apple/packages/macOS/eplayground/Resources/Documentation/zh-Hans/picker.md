# ESegmented

ID: designkit.mac.picker
Module: EMacKit
Platform: macOS 26.0+
Package: 5.0.0

## 用途
在页面中直接展示少量互斥选项。

## 能力
- 主题 — macOS 分段默认高 36 pt，沿用主题强调色。
- 选择 — 使用 ESegmented，传入选择绑定和带稳定 .tag 的简短标签。
- 动画 — 选中背景随选择滑动，由组件处理动画。

## 参数、状态与约束
单项禁用用 .eSegmentDisabled()，整组禁用用 .disabled(true)。tag 必须稳定，类型与绑定值一致。下拉选择统一用 EDropdown。

## 验证状态与已知限制
可用：编译示例直接调用公开 API；需宿主能力：窗口、键盘与辅助功能。资源/源码一致性有自动校验；macOS 26 前台交互、IME、VoiceOver、真实材质和跨窗口边缘仍需单独验收，展示状态不代表业务成功。
