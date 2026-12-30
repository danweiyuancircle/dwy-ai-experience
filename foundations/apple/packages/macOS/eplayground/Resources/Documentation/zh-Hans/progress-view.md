# EProgress

ID: designkit.mac.progress-view
Module: EMacKit
Platform: macOS 26.0+
Package: 5.1.3

## 用途
展示外部任务的定量或不定量进度与明确操作。

## 能力
- 行内等待 — 列表行刷新或已有弹窗内等待时用 EProgress()，可传标题，不阻止其他操作。
- 任务进度 — 已知总量时传 progress: 0...1 展示进度条。hint 放说明，actions 放其他操作。
- 局部加载 — 仅当前区域不能编辑时，把 .eProgressView 挂在该区域，其他区域仍可操作。局部卡片使用主题色进度环，传入有效进度时同时显示百分比。
- 窗口加载 — 整个窗口必须等待时，在窗口根视图使用 .eProgressView 并传 scope: .window。
- 取消 — onCancel 只请求一次取消。宿主清理完成后再关闭等待状态。

## 参数、状态与约束
用 EProgressValue 校验有限的 0...1 数值。请求取消不等于取消完成；示例等待独立确认，不启动真实任务。

示例只持局部 @State，切换组件或重置后恢复。bundle 参数默认 .main；目录显式注入所属资源 bundle，可复制到应用或带资源的 SwiftPM 消费方。预览设置集中在 Playground 顶部弹出层，当前窗口切换组件时保留，仅作用预览子树；系统信息与完整说明/代码默认折叠。

## 验证状态与已知限制
可用：编译示例直接调用公开 API；需宿主能力：窗口、键盘与辅助功能。资源/源码一致性有自动校验；macOS 26 前台交互、IME、VoiceOver、真实材质和跨窗口边缘仍需单独验收，展示状态不代表业务成功。
