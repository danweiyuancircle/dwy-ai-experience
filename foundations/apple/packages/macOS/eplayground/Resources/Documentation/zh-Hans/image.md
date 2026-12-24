# EImage

ID: designkit.mac.image
Module: EMacKit
Platform: macOS 26.0+
Package: 3.0.1

## 用途
展示Lucide SVG或资源图片。

## 能力
- 字体 — 主题提供符号字号和字重。
- 场景 — 工具栏使用主题的工具栏图标尺寸。

## 参数、状态与约束
Lucide SVG用 EImage(systemName:)，普通资源图片用 EImage(_:bundle:)，保留原始尺寸。独立表达含义的图标应有本地化辅助功能名称，装饰图标应从辅助功能树隐藏。
