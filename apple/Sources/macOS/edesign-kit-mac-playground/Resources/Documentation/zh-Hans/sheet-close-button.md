# ESheetCloseButton

ID: designkit.mac.sheet-close-button
Module: DesignKitMac
Platform: macOS 26.0+
Package: 0.11.0
API 起始版本：AppleAppKit 0.14.1

## 用途
在弹窗中提供带辅助功能名称的紧凑关闭按钮。

## 能力
- 点击范围 — 使用系统圆形按钮，主题默认采用加大尺寸，实际外观随 macOS 调整。
- 键盘与辅助功能 — 支持 Escape 和本地化辅助功能名称。

## 参数、状态与约束
传入本地化名称和关闭回调，弹窗的展示状态由宿主持有。
