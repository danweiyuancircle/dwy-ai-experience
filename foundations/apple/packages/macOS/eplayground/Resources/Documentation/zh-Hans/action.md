# EAction

ID: designkit.mac.action
Module: EMacKit
Platform: macOS 26.0+
Package: 3.1.0

## 用途
在 EDropdown 中声明操作项。

## 能力
- 标签 — 提供本地化标题，可搭配 Lucide 图标。
- 角色 — 禁用项保持可见。示例中的危险操作会清零计数。

## 参数、状态与约束
只在操作闭包中执行命令。记录选中值用 EDropdown 的 selection 绑定。

## 验证状态与已知限制
可用：编译示例直接调用公开 API；需宿主能力：窗口、键盘与辅助功能。资源/源码一致性有自动校验；macOS 26 前台交互、IME、VoiceOver、真实材质和跨窗口边缘仍需单独验收，展示状态不代表业务成功。
