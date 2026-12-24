# ESettingsGroup

ID: designkit.mac.settings-row
Module: EMacKit
Platform: macOS 26.0+
Package: 3.1.0

## 用途
将标准和自定义 ESettingsRow 放入同一分组，统一分隔线、内边距和圆角。

## 能力
- 标准行 — 使用 picker、toggle、input、slider 或 value。picker 内置 EDropdown，支持单值或 Set。
- 整行操作 — 按用途使用 navigation、action 或 destructive。
- 自定义 — custom 传标题可替换尾部控件，custom { … } 可替换整行。

## 参数、状态与约束
每行只传一次标题。行间分隔线由分组绘制。需要记忆时将选项绑定到宿主偏好设置。

## 验证状态与已知限制
可用：编译示例直接调用公开 API；需宿主能力：窗口、键盘与辅助功能。资源/源码一致性有自动校验；macOS 26 前台交互、IME、VoiceOver、真实材质和跨窗口边缘仍需单独验收，展示状态不代表业务成功。
