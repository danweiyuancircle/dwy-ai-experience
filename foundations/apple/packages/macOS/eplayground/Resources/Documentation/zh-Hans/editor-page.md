# EEditorPage

ID: designkit.mac.editor-page
Module: EMacKit
Platform: macOS 26.0+
Package: 5.1.2

## 用途
编辑草稿时统一标题、可滚动字段和固定底部操作区。

## 能力
- 字段 — 直接放入 EField 和 EInput，页面已提供 EForm。
- 底部操作 — 先放取消，再放主按钮保存，页面已提供 EActionGroup。

## 参数、状态与约束
草稿与已保存数据分开维护。示例取消时恢复上次保存值，名称为空或未变化时禁用保存。接入业务时由宿主执行实际保存。
