# ETabBar

ID: designkit.mac.tab-bar
Module: EMacKit
Platform: macOS 26.0+
Package: 4.1.0

## 用途
在同一窗口中添加、切换和关闭工作页。

## 能力
- 宿主管理 — 使用数组和非可选选择绑定时，onAdd 和 onClose 只发出请求。宿主确认后更新会话。status 提供读屏和悬停标题。
- 编辑 — 加号调用 onAdd，返回空值取消，已有 ID 只选中。
- 固定 — canClose 返回 false 禁止关闭，首项不可关闭时固定在左侧。
- 导航 — 支持左右键、删除键和全部标签菜单，选中项跟随滚动。

## 参数、状态与约束
绑定数组和可选选中 ID，保持 ID 稳定且唯一。关闭当前页先选右邻，再选左邻，无剩余页时清空选择。页面内容和资源由宿主管理。
