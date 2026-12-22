# Mac 设计规范与组件复用

- 在提供 `EStatusTone.color(_:)` 的版本，状态文字和图标从当前主题取色。普通灰、成功绿、警告琥珀色、危险红共用全局定义。替换 SF Symbol 时仍需明确指定状态。设置行按组放入 `EBusinessSettingsGroup`，不逐行绘制圆角。

- AppleAppKit 项目先按 `dwy-apple-appkit` 的组件选型与迁移指南查同版本 `EMacPlayground`。窗口、菜单栏和设置共享入口注入的主题与外观偏好。标准主题的配色以接入版本为准。
- 标准设置从主窗口呈现附属模态框，沿用组件的系统材质侧栏。菜单栏、齿轮与 ⌘, 共用一个入口。字段简短说明使用锚定按钮的 `EHelpButton`。
- 悬停与选中采用局部反馈，避免整行闪动和夸张回弹。优先复用 `.eMotion` 和 `.eTransition`，验证键盘焦点与减少动态效果。

- 短反馈使用 `EToast`。局部阻断用 `.eProgressView(running, title: title)`，仅独占当前窗口时加 `scope: .window`。取消回调只请求停止，清理结束后再关闭。

- 当前源码的设置组统一用 `ESettingsRow`，按 value、isOn、action 或 control 选择内容。无图标时省略 `systemImage`，不要用空图标占位。标准主题已使用标准密度，仅在确需调整布局时调用 `applyingDensity`，不把字号偏好映射成密度。
- 菜单栏按 `dwy-apple-appkit` 的 `EMenuBarExtra` 和 `EStatusMenuLayout` 组合。普通子菜单嵌套 `EMenu`，仅为包含滑块或自定义预览的面板使用 `EStatusMenuSubmenus`。后者默认移入立即打开、移出延迟 280 ms 关闭。验证从设备行移入子菜单、键盘操作、关闭菜单后激活窗口。业务状态可叠加在菜单行上，保留辅助功能说明。

- 0.17.0 起，通用设置优先使用 `EBusinessStandardSettings` 与 `.eBusinessSettingsSheet`，购买使用 `.ePaywall` 或同一 `EPaywallView` 嵌入宿主。页面读取 `EControlTheme` 的语义色与字号。项目只装配业务数据和动作，使用自定义分类和开发者扩展入口加入产品专属设置。

- 使用 EMacKit 0.34.0 及以上时，弹窗采用 `ESheet` 的正文、`toolbar` 和 `footer`。切换加载、结果和错误时验证标题、关闭和底部操作位置不变，长内容仅在正文滚动。
- 评审自定义 `.glass`、`.glassEffect` 或 `.floating` 时，先确认它悬浮在哪块可见内容上，并检查父容器是否把样式传给无关子控件。系统导航、工具栏和 sheet 采用平台外观；表单、列表和弹窗内部操作使用标准控件。分别验证可见外形与命中范围。使用 AppleAppKit 时参照其 `foundations/apple/Docs/COMPONENT_SPECIFICATIONS.md` 的 Liquid Glass 适用范围。[Apple HIG · Materials](https://developer.apple.com/design/human-interface-guidelines/materials)

- 先核对项目采用的设计规范、基础库产品及锁定版本。组件满足需求时必须直接复用。抽取时按架构 Skill 区分通用控件、可复用业务与应用窗口状态。
- 规范应明确默认主题、语义 token、主次/危险/忙碌状态、键鼠路径、焦点/窗口归属和可访问性；具体配色与尺寸由项目/基础库文档维护，不硬编码进通用 Skill。
- 与 iOS 同用途的组件遵循 `dwy-apple-appkit` 的双端命名约定。`EMacKit` 负责桌面窗口、工具栏、控件尺寸、键鼠与焦点行为，优先采用 macOS 原生能力。系统已有玻璃背景的区域避免重复叠加材质。
- 控件保留原生 ButtonRole、Binding、键盘与可访问名称。尺寸明确区分字形和命中；忙碌时保留名称，危险语义不被品牌 tint 覆盖，focus 与 selected 可共存。
- 并排操作按钮和菜单触发器按 `dwy-apple-appkit` 的同组配色规则验收。系统窗口工具栏使用原生整组外观。
- 执行操作统一用 `EButton`，默认显示文字，传 `systemImage` 显示图文，再传 `iconOnly: true` 仅显示图标，弹出操作菜单用 `EMenu`。macOS 文字和图文按钮使用系统按钮背景。内容区和弹窗标题栏的普通纯图标按钮和纯图标菜单默认透明，悬停反馈交给系统。iOS 普通操作默认透明。macOS 的 `EMenu` 与 `EPicker` 保留系统指示器，只有长选中值需要限制宽度时才传 `selectedLabel`。iOS 文字菜单与下拉式 `EPicker` 使用单向下箭头。选项逐项设置与绑定类型一致的 `tag`。iOS 自定义复合标签自行布局指示器，纯图标菜单无需添加箭头。macOS 其余悬停、按下和焦点反馈由系统处理，iOS 触控区域至少 44 × 44 pt。持续选中使用 `.eActionSelected(_:)`，业务层无需指定位置、底色或按压样式。
- 执行动作用按钮，列出命令用 `EMenu`，绑定选值用 `EPicker`，显示自定义内容用 `EPopover`。只有系统 `.toolbar` 使用 `EToolbarIconItem`。
- 公共文案保留原生可本地化类型或 Text/Label builder，库资源使用所属 target 的 bundle。主题使用稳定值配置；Environment、本地化与更新策略按可用的 Apple SwiftUI Skill 查证，不把闭包或高频业务更新塞入全局主题。
- 自绘建议框、popover 和确认呈现需验证滚动裁剪、窗口移动/缩放、屏幕边缘、首次点击、焦点恢复与取消；平台窗/应用生命周期留明确宿主，不由通用控件查找全局首个窗口。
- 页面按 `dwy-apple-appkit` 的顺序使用 `E` 组件。先直接使用锁定版本已有的组件，缺少组合时先组合现有 `E` 组件；仍无法满足时才在新 `E` 组件内部薄封装 SwiftUI/AppKit。通用能力进基础库，产品专属组合进 `BusinessUI/` 或既有同职责目录。悬停样式可以由动作组件内部的共用修饰器实现，页面使用组件入口。
- 工具栏、菜单、窗口与弹层通过相应 `E` 入口接入，组件保留系统键鼠、焦点、菜单和窗口行为。锁定版本确实没有入口且当前无法完成封装时，按通用 Skill 记录最小例外。`BizFoundation` 保持纯逻辑，组件通过值、Binding 和动作回调接入，任务、授权与危险操作语义留在业务层。
- 独立示例只验证公开产品的可用性；最低系统、产物最低版本/架构和实际应用窗口仍分别验收。设计候选与原型不标为稳定组件；不因共享控件升级修改用户数据、全局隐私设置或产品业务权限。
- 文本的主题语义使用 `EText` 或 `.eText(_:tone:)`；需要保留原生 Text 类型时使用锁定版本提供的 `ETextContent`。具体替换清单见 `dwy-apple-appkit` Skill。
- 当前源码的 `EMacKit` 普通浅色默认使用白色主区、浅冷灰侧栏和蓝底白字，普通深色保留系统蓝和 AppKit 动态颜色，正文使用系统语义字体。支持 `applyingDensity` 的版本可选 `.compact`、`.standard`、`.comfortable`，密度与字号独立。应用有品牌或密度需求时，从标准主题改相应角色并在窗口或子树注入 `.eControlTheme(theme)`。组件读 `@Environment(\.eControlTheme)`，静态令牌仅反映标准主题。改强调色须同时验证 `onAccent` 在浅色、深色和增加对比度下的可读性。
- AppleAppKit 0.13.0 起，共享业务页面可选用 Mac 业务组件（0.19.0 起并入 `EMacKit`，此前为 `BusinessKitMac`）的设置面板、购买、帮助反馈、文件保存分享、快捷键、评分、账号与同步入口。应用提供自定义页面、商品、偏好保存与权限策略。设置场景及其弹层使用所选版本提供的入口，接口查 `foundations/apple/Docs/Mac-Business-Kit.md`。
- macOS 菜单式 `EPicker` 从 AppleAppKit 0.13.1 起支持 `selectedLabel`，用于按选中值布局收起按钮。长文案可设置 `maxLabelWidth`，菜单项保持完整文案与原生单选勾选。

- 从 0.35.0 起，耗时操作给 `ESheet` 传 `task: ESheetTask?`。`.running` 可传进度和取消回调，`.failed` 提供关闭与可选重试。传 `nil` 恢复正文和操作区。宿主负责取消任务、立即关闭或恢复上次结果，并忽略旧任务回调。 任务期间隐藏标题栏关闭和业务操作，Esc 走取消或失败关闭。
