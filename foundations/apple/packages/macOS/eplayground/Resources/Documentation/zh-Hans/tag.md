# ETag

ID: designkit.mac.tag
Module: EMacKit
Platform: macOS 26.0+
Package: 5.3.0

## 用途
用非交互标签标注分类或状态。

## 能力
- 警告标签 — 文字和图标使用 warning，背景使用 warningSurface。
- 分类 — 默认只显示文字，适合 Pro 等属性。
- 状态 — 可传入 Lucide 图标，辅助说明状态。
- 主题 — 普通、主色、成功、警告和错误五种语义色跟随深浅模式。

## 参数、状态与约束
用标题说明状态，避免只靠颜色区分。需要点击操作时用按钮，未读计数用 EBadge。

## 验证状态与已知限制
目录测试校验示例源码一致性。实际布局和 VoiceOver 朗读需在运行中的 macOS 应用核对。
