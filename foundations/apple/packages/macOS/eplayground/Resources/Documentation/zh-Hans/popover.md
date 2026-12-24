# EPopover

ID: designkit.mac.popover
Module: EMacKit
Platform: macOS 26.0+
Playground Package: 4.1.0

## 用途
在触发控件旁显示原生浮层，用于简短选择或与当前操作相关的内容。

## 能力
- 图标入口 — 传入本地化名称和 Lucide SVG，使用主题规定的图标按钮。
- 自定义入口 — 把提供的 `show` 回调接到按钮。页面也要控制开关时传入 `isPresented` 绑定。
- 关闭方式 — 选中后调用内容收到的 `dismiss` 回调。点击浮层外部由系统处理。

## 参数、状态与约束
- 默认锚定触发控件的边界。省略 `arrowEdge` 时由 SwiftUI 决定箭头方向。
- 内容按实际任务设置尺寸和留白。示例使用 `EChoicePicker` 的 `.radioGroup` 展示系统单选按钮。
