# ECopyButton

ID: designkit.mac.copy-action
Module: EMacKit
Platform: macOS 26.0+
Package: 0.11.0
API 起始版本：AppleAppKit 0.18.0

## 用途
把值复制到系统剪贴板，并原位确认。

## 能力
- 确认 — 图标变为对勾并自动恢复，VoiceOver 播报确认文案。
- 剪贴板 — 先清空旧类型，粘贴方不会读到上一次的富文本。

## 参数、状态与约束
传入值、本地化的操作名和确认文案。可通过 onFailure 提示写入失败。页面自行提示时检查 EPasteboard.copy 的返回值。
