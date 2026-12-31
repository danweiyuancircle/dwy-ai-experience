# ESettingsPage

ID: designkit.mac.settings-page
Module: EMacKit
Platform: macOS 26.0+
Package: 5.2.0

## 用途

统一页内留白与滚动。

## 能力
- 页面骨架 — 带标准边距和分区间距的可滚动页面。
- 最大内容宽度 — maxContentWidth 限制宽窗口下的行长。
- 设置 — 点击「打开设置」，由 eBusinessSettingsSheet 在当前窗口呈现独立模态框。EBusinessSettingsPanel 左侧切换通用、文件传输和通知，右侧用 ESettingsGroup 与 ESettingsRow 编辑。示例值仅在本页保留。
- 属性 — 用 properties: true 预览只读 ESettingsPage，阅读宽度上限 640 pt。
