# ECopyAction

ID: designkit.mac.copy-action
Module: DesignKitMac
Platform: macOS 26.0+
Package: 0.11.0
API 起始版本：AppleAppKit 0.18.0

## 用途
把值复制到系统剪贴板，并原位确认。

## 能力
- 确认 — 图标变为对勾并自动恢复，VoiceOver 播报确认文案。
- 剪贴板 — 先清空旧类型，粘贴方不会读到上一次的富文本。

## 参数、状态与约束
传入值、本地化的操作名和确认文案。页面自己显示轻提示时直接用 EPasteboard.copy。
