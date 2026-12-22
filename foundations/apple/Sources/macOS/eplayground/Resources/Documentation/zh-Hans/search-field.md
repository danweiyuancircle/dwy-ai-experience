# ESearchField

ID: designkit.mac.search-field
Module: EMacKit
Platform: macOS 26.0+
Package: 0.11.0

## 用途
在内容区按关键词筛选设备或文件。试试输入 Mac，再点右侧清空按钮。

## 能力
- 原生搜索 — NSSearchField 管理放大镜、清空按钮、焦点和键盘操作。
- 全局主题 — 跟随宿主字号、尺寸档和搜索区最小高度。
- 绑定 — 组件更新查询词，筛选和异步请求由宿主负责。

## 参数、状态与约束
工具栏和侧边栏优先使用系统 searchable。明文和密码使用 EInputView。组件不保存搜索历史。
