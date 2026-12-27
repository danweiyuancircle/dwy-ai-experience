# ECardGrid

ID: designkit.mac.card-grid
Module: EMacKit
Platform: macOS 26.0+
Package: 5.0.0

## 用途
在可用宽度内排列设备摘要或应用图标，随窗口宽度调整列数。

## 能力
- 摘要网格 — `ECardGrid(.summary)` 将图标放在标题和补充信息左侧，适合设备和项目。
- 图标网格 — `ECardGrid(.tile)` 将标题放在图标下方，适合应用和素材。
- 自适应布局 — 主题提供卡片间距和内边距，窄面板回到单列。

## 参数、状态与约束
`ECardGridLayout` 决定网格内 `ECardItem` 的排布。需要常驻独立控件时，可放入不带整卡操作的 `ECard`。宿主负责滚动和稳定的项目 ID。示例通过 `.eActionSelected` 标记选中项，并在下方显示名称。

## 验证状态与已知限制
改变窗口宽度，检查两种网格的列数。切换选中项时，原选择应取消。示例只修改本地状态，不连接设备或启动应用。
