# EStatusMenuLayout

ID: designkit.mac.status-menu-layout
Module: EMacKit
Platform: macOS 26.0+
Package: 0.11.0

## 用途
排列菜单栏菜单的标题、正文和底部操作。

## 能力
- 标题和正文 — 两块都由调用方提供。
- 底部 — 设置和退出放在分隔线下面。
- 本地预览 — 示例里的退出不结束应用。

## 参数、状态与约束
滚动、菜单呈现和真正的退出路径由宿主持有。这个预览只改本地文字。
