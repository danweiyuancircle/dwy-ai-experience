# ESheet

ID: designkit.mac.sheet
Module: EMacUI
Platform: macOS 26.0+
Package: 0.11.0

## 用途
在当前窗口用原生 Sheet 承载短任务或自定义设置。

## 能力
- 原生呈现 — eSheet 接收布尔值或条目绑定，随内容决定弹窗尺寸。
- 统一布局 — ESheet 将标题和底部操作留在滚动正文之外。
- 关闭按钮 — 传入 `onClose` 后，标题栏显示 `ESheetCloseButton`，支持 Escape 和本地化辅助功能名称。
- 标准业务设置 — eBusinessSettingsSheet 复用同一呈现和标题栏。示例装配 EBusinessStandardSettings，包含「帮助与反馈」和「关于」。

## 参数、状态与约束
需要取消编辑时，先把修改留在草稿里。带滚动正文的弹窗可参照示例给出适合内容的尺寸。点击「显示弹窗」后可在标题栏看到关闭按钮。点击关闭、按 Esc 或点击「取消」都会丢弃草稿，按回车会保存。自定义标题栏可以直接使用 `ESheetCloseButton`。简短确认用 EAlert，需要与主窗口并行操作的工具用 EToolWindow。

## 验证状态与已知限制
示例只写入本地视图状态。在原生窗口检验键盘、取消和设置分类切换。
