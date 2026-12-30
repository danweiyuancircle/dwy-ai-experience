# EImage

ID: designkit.mac.image
Module: EMacKit
Platform: macOS 26.0+
Package: 5.1.3

## 用途
显示资源图片或已解码的图片。

## 能力
- 资源图片 — 通过名称从资源包加载。
- 解码图片 — 展示 NSImage，保留图片本身的色彩与比例。

## 参数、状态与约束
已解码的图片用 EImage(nsImage:)，需要原生 SwiftUI Image 时取 native。
