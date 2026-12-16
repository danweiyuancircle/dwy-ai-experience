# iOS 系统外观与 Liquid Glass

- 0.32.0 起，单行 `EToast` 使用胶囊，换行时改为圆角矩形。降低透明度或不支持玻璃时用实色背景。动效优先复用 `.eMotion` 和 `.eTransition`，验证减少动态效果和辅助字号。

- iOS 26+ 使用适配 SDK 构建时，先检查系统导航、工具栏、控件和弹层的原生外观；自定义背景可能遮挡系统效果。根据产品设计适配，勿给所有内容叠加玻璃。
- 支持 `EControlPlacement.automatic` 的 EIOSUI 版本默认跟随系统蓝。iOS 26 起显式主次按钮和短暂反馈自动使用玻璃，密集内容可显式选 `.content`，系统栏内选 `.navigation`。保持正文和内容卡清晰。
- 仅在适合的自定义控件使用系统玻璃 API。最低支持 iOS 26 的项目无需为旧系统另写材质分支，仍须适配降低透明度和增强对比度。
- 在受影响的目标系统检查深浅色、减少透明度、增加对比度、动态字体、触控区域和内容遮挡。记录 SDK、系统、设备及实际交互与视觉验证；只编译或截图空白不能证明通过。
- 具体行为以 Apple 官方文档及当前 SDK 为准：https://developer.apple.com/documentation/technologyoverviews/adopting-liquid-glass
