# EShareButton

ID: designkit.mac.share-button
Module: DesignKitMac
Platform: macOS 26.0+
Package: 0.11.0
API 起始版本：AppleAppKit 0.18.0

## 用途
为链接、文件或生成的内容打开系统分享菜单。

## 能力
- 系统服务 — ShareLink 提供隔空投送、邮件和已安装的分享扩展，不写死第三方。
- 延迟内容 — ESharedFile 在用户选择目标后才生成文件，生成失败则终止分享。

## 参数、状态与约束
传入本地化标题和 URL 或 ESharedFile。需要单独的“保存到…”入口时用 BusinessKitMac 的 MacFileActions。
