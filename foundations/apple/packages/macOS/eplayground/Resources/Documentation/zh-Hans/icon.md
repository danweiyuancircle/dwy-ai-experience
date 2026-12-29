# EIcon

ID: designkit.mac.icon
Module: EMacKit
Platform: macOS 26.0+
Package: 5.1.2

## 用途
展示 Lucide SVG 功能图标。

## 能力
- 字体 — 主题提供符号字号和字重。
- 场景 — 工具栏使用主题的工具栏图标尺寸。

## 参数、状态与约束
功能图标用 EIcon("star")，资源图片用 EImage(_:bundle:)，原生 Image 参数用 Image(lucide: "star")。独立表达含义的图标应有本地化辅助功能名称，装饰图标应从辅助功能树隐藏。
