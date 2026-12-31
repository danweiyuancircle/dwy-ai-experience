# ESheet

ID: designkit.mac.sheet
Module: EMacKit
Platform: macOS 26.0+
Playground Package: 5.3.0

## 用途
在当前窗口用原生 Sheet 承载短任务或自定义设置。

## 能力
- 标题栏 — 输入名称后可复制。复制和关闭按钮共用紧凑点击区域（标准 32 pt）与悬停、键盘聚焦反馈。操作直接放入 toolbar 插槽，由标题栏统一设置样式。
- 从 0.35.0 起，耗时操作给 `ESheet` 传 `task: ESheetTask?`。`.running` 可传进度和取消回调，`.failed` 提供关闭与可选重试。传 `nil` 恢复正文和操作区。宿主负责取消任务、立即关闭或恢复上次结果，并忽略旧任务回调。
- 原生呈现 — eSheet 接收布尔值或条目绑定，随内容决定弹窗尺寸。
- 统一布局 — ESheet 将标题和底部操作留在滚动正文之外。
- 关闭按钮 — 传入 `onClose` 后，标题栏显示 `ESheetCloseButton`，支持 Escape 和本地化辅助功能名称。
- 标准业务设置 — eBusinessSettingsSheet 复用同一呈现和标题栏。示例装配 EBusinessStandardSettings，包含「帮助与反馈」和「关于」。

## 参数、状态与约束
需要取消编辑时，先把修改留在草稿里。带滚动正文的弹窗可参照示例给出适合内容的尺寸。点击「显示弹窗」后可在标题栏看到关闭按钮。点击关闭、按 Esc 或点击「取消」都会丢弃草稿，去掉首尾空白后，名称非空且有变化时才能按回车保存。自定义标题栏可以直接使用 `ESheetCloseButton`。简短确认用 EAlert，需要与主窗口并行操作的工具用 EToolWindow。

## 验证状态与已知限制
草稿只保存在示例中。选择反馈渠道可打开邮件草稿、跳转链接或复制联系方式。在原生窗口检验键盘、取消和设置分类切换。
