# EChoicePicker

ID: designkit.mac.picker
Module: EMacKit
Platform: macOS 26.0+
Package: 4.1.0

## 用途
在页面中直接展示少量互斥选项。

## 能力
- 主题 — 分段选择跟随主题尺寸档和强调色，显式 actionControlSize 优先。实际高度与圆角由系统绘制。
- 分段 — .segmented 将短选项并排放置。
- 单选按钮 — .radioGroup 示例与分段共用同一绑定。内联列表用 .inline。

## 参数、状态与约束
tag 必须稳定，类型与绑定值一致。下拉选择统一用 EDropdown。

## 验证状态与已知限制
可用：编译示例直接调用公开 API；需宿主能力：窗口、键盘与辅助功能。资源/源码一致性有自动校验；macOS 26 前台交互、IME、VoiceOver、真实材质和跨窗口边缘仍需单独验收，展示状态不代表业务成功。
