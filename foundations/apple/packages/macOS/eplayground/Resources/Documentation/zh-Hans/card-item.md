# ECardItem

ID: designkit.mac.card-item
Module: EMacKit
Platform: macOS 26.0+
Package: 5.1.3

## 用途
让卡片主体执行主操作，同时为设备或项目提供独立的辅助操作。

## 能力
- 内容 — 传入标题和 `EIcon` 或图片，按需添加一行补充信息。
- 独立操作 — 在 `actions` 闭包中放入按钮。指针悬停、键盘聚焦或启用 VoiceOver 时可用。
- 布局 — 单独使用时默认显示摘要，放进 `ECardGrid(.tile)` 后切换为图标卡。

## 参数、状态与约束
`action` 只处理卡片主体点击。`detail` 和 `actions` 均可省略。独立按钮与主体按钮同级。宿主负责确认、导航和数据更新。

## 验证状态与已知限制
点击卡片主体应增加动作次数。使用侧边按钮应切换在线状态，次数保持不变。示例仅模拟本地状态，键盘和 VoiceOver 交互需在前台窗口验证。
