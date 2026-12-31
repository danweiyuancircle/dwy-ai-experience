# EProActionButton

ID: designkit.mac.pro-action-button
Module: EMacKit
Platform: macOS 26.0+
Package: 5.2.0

## 用途
对照 EProActionButton 和 eProLock 在锁定与解锁时的外观。

## 能力
- 位置 — 锁标可放在图标或卡片右上角、列表行末尾、行内文字旁或主按钮文字旁。
- 操作 — 锁定时可点击，忙碌和禁用时不能重复触发。
- 菜单 — 为 EAction 传入 lockedHint 后，锁标占用原图标位置。

## 参数、状态与约束
传入当前权益状态和本地化提示。执行实际操作前由宿主检查权益。

## 验证状态与已知限制
两组示例仅记录点击次数，外观跟随预览设置，不发起购买。
