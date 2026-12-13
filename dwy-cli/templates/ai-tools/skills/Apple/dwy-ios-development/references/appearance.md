# iOS 系统外观与 Liquid Glass

- 0.32.0 起，单行 `EToast` 使用胶囊，换行时改为圆角矩形。降低透明度或不支持玻璃时用实色背景。动效优先复用 `.eMotion` 和 `.eTransition`，验证减少动态效果和辅助字号。

- iOS 26+ 使用适配 SDK 构建时，先检查系统导航、工具栏、控件和弹层的原生外观；自定义背景可能遮挡系统效果。根据产品设计适配，勿给所有内容叠加玻璃。
- 支持 `EControlPlacement.automatic` 的 EIOSUI 版本默认跟随系统蓝。iOS 26 起主次按钮、标准菜单入口和短暂反馈自动使用玻璃，密集内容可显式选 `.content`，系统栏内选 `.navigation`。保持正文和内容卡清晰。
- 仅在适合的自定义控件使用系统玻璃 API，检查 SDK 和运行时可用性；iOS 18 保留可用、可读的原生或项目既有外观，不将普通透明背景称作 Liquid Glass。iOS 18 之后的下一代公开大版本为 iOS 26，不创建 iOS 19–25 的正式系统测试矩阵。
- 在受影响的目标系统检查深浅色、减少透明度、增加对比度、动态字体、触控区域和内容遮挡。记录 SDK、系统、设备及实际交互与视觉验证；只编译或截图空白不能证明通过。
- 具体行为以 Apple 官方文档及当前 SDK 为准：https://developer.apple.com/documentation/technologyoverviews/adopting-liquid-glass
