# EStatusMenuRow

ID: designkit.mac.status-menu-row
Module: EMacKit
Platform: macOS 26.0+
Package: 3.1.0

## 用途
在系统菜单栏面板内呈现紧凑的操作或子菜单入口。

## 能力
- 选中反馈 — 单行操作和带副标题的双行操作都读取当前主题的字号与悬停色。
- 子菜单 — 含滑块和预览的自定义面板用 `eStatusMenuSubmenu`。普通多级命令用嵌套 `EDropdown`。

## 参数、状态与约束
宿主提供动作、选中状态及快捷键绑定。示例中的外观选项仅更新本行显示的值。
