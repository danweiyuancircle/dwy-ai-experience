import Foundation

/// 组件说明：用途、支持的能力清单、用法约束。每条必须单行且中英文都有，由目录测试检查。
/// 能力项必须能在对应 `foundations/apple/packages/iOS/ekit/UI/Design` 公开 API 中找到依据，不写未实现的愿景。
public struct IOSPlaygroundDocumentation: Sendable {
    public let summary: IOSPlaygroundText
    public let capabilities: [IOSPlaygroundText]
    public let constraints: [IOSPlaygroundText]
}

private func t(_ en: String, _ zh: String) -> IOSPlaygroundText { IOSPlaygroundText(en: en, zh: zh) }

extension IOSPlaygroundComponent {
    public var documentation: IOSPlaygroundDocumentation {
        switch self {
        case .proActionButton:
            IOSPlaygroundDocumentation(
                summary: t("Compare locked and unlocked actions with eProLock and EProActionButton.",
                           "对照 eProLock 和 EProActionButton 在锁定与解锁时的外观。"),
                capabilities: [
                    t("Use icon, tile, row, inline or primary placement.", "支持图标、卡片、列表行、行内和主操作五个位置。"),
                    t("A locked menu action uses its icon slot for the lock.", "菜单项锁定时，锁标占用原图标位置。"),
                    t("Busy buttons prevent repeated taps.", "忙碌中的专业操作按钮阻止重复点击。")
                ],
                constraints: [
                    t("The host checks access. Both samples only count taps.", "权益由宿主检查。两组示例只记录点击次数。")
                ])
        case .button:
            IOSPlaygroundDocumentation(
                summary: t("Trigger an explicit action with native emphasis, role, busy and disabled semantics.",
                           "用原生层级、角色、忙碌和禁用语义触发明确操作。"),
                capabilities: [
                    t("Use iconOnly: true to hide the title while keeping the accessible name.", "传入 iconOnly: true 隐藏标题并保留辅助功能名称。"),
                    t("Outside navigation bars, text and icon-with-text labels are at least 80 pt wide.", "导航栏外，文字和图文按钮的标签最小宽度为 80 pt。"),
                    t("Emphasis: primary, secondary, plain.", "层级：primary、secondary、plain。"),
                    t("Native ButtonRole such as destructive uses the danger color.", "原生 ButtonRole（如 destructive）使用危险色。"),
                    t("isBusy blocks repeat taps and shows progress in place of a system image.",
                      "isBusy 阻止重复点击，图文按钮在原图标位置显示进度。"),
                    t("An async action runs once per tap: the button spins, ignores repeats and recovers when it returns.",
                      "传入 async 动作时按钮代管忙碌：转圈、忽略连点，返回后恢复。"),
                    t("Fills the width inside EActionGroup; 44 pt minimum height.", "在 EActionGroup 中铺满宽度；最小高度 44 pt。"),
                    t("On iOS 26+, primary and secondary actions use native glass by default.", "iOS 26 起主次操作默认使用原生玻璃，低优先级文字操作保持轻量。"),
                ],
                constraints: [
                    t("Async actions handle their own failure feedback; use isBusy when several entries share one state.",
                      "异步动作自行处理失败反馈；多个入口共享状态时用 isBusy。"),
                    t("Use .content for plain controls and .navigation in system bars. Reduce Transparency disables custom glass.",
                      "普通内容可指定 .content，系统栏指定 .navigation。降低透明度时回到常规样式。"),
                ])
        case .icon:
            IOSPlaygroundDocumentation(
                summary: t("Display a Lucide SVG using the scene theme.", "用当前主题展示 Lucide SVG 图标。"),
                capabilities: [
                    t("Accepts a Lucide icon name such as circle-check.", "传入 Lucide 图标名，如 circle-check。"),
                    t("Reads its size from the theme.", "图标尺寸取自主题。"),
                    t("Scales with Dynamic Type.", "跟随系统动态字体缩放。"),
                ],
                constraints: [
                    t("Give meaningful standalone symbols an accessibility name.", "独立表达含义的图标应提供辅助功能名称。"),
                ])
        case .keyboardButton:
            IOSPlaygroundDocumentation(
                summary: t("Ask the system keyboard to focus an existing field.", "让系统键盘聚焦已有输入框。"),
                capabilities: [
                    t("Focuses a SwiftUI FocusState.", "可聚焦 SwiftUI 的 FocusState。"),
                    t("Can request the keyboard for a UIKit key input.", "也可以向 UIKit 输入控件请求键盘。"),
                    t("Shows only the keyboard symbol.", "只显示键盘符号。"),
                ],
                constraints: [
                    t("The host owns the field. This button does not create or validate input.",
                      "输入框由宿主持有。这个按钮不创建输入框，也不校验内容。"),
                ])
        case .copyAction:
            IOSPlaygroundDocumentation(
                summary: t("Copy a value to the system pasteboard with in-place confirmation.", "把值复制到系统剪贴板并原位确认。"),
                capabilities: [
                    t("The icon switches to a checkmark and resets by itself.", "图标变为对勾并自动恢复。"),
                    t("Plays the system success haptic and announces the confirmation to VoiceOver.", "触发系统成功触感，并向 VoiceOver 播报确认文案。"),
                    t("Writing never reads the pasteboard, so it does not trigger the paste permission prompt.", "只写入不读取剪贴板，不会触发系统粘贴权限提示。"),
                ],
                constraints: [
                    t("Use EPasteboard.copy directly when the page shows its own toast.", "页面自己显示轻提示时直接用 EPasteboard.copy。"),
                ])
        case .feedbackCenter:
            IOSPlaygroundDocumentation(
                summary: t("Let people choose how to contact support.", "让用户选择反馈渠道。"),
                capabilities: [
                    t("Email includes the app name and version.", "邮件自动附带应用名和版本。"),
                    t("Offer Discord, QQ groups and WeChat alongside email.", "还可配置 Discord、QQ 群和微信。"),
                    t("Use the default button or provide a custom label.", "可使用默认按钮或自定义标签。"),
                ],
                constraints: [
                    t("An empty contact list hides the entry.", "渠道列表为空时隐藏入口。"),
                ])
        case .shareButton:
            IOSPlaygroundDocumentation(
                summary: t("Open the system share sheet for a link, file or generated content.", "为链接、文件或生成的内容打开系统分享面板。"),
                capabilities: [
                    t("ShareLink provides AirDrop, Messages, Save to Files and installed extensions.", "ShareLink 提供隔空投送、信息、存储到文件和已安装的扩展。"),
                    t("ESharedFile generates the file only after a target is chosen.", "ESharedFile 在选择目标后才生成文件。"),
                    t("Emphasis and width match EButton, including full width inside EActionGroup.", "层级和宽度与 EButton 一致，在 EActionGroup 中铺满。"),
                ],
                constraints: [
                    t("Do not hard-code third-party share buttons or SDKs.", "不写死第三方分享按钮，不接 SDK。"),
                ])
        case .menu:
            IOSPlaygroundDocumentation(
                summary: t("EDropdown presents single selection, multiple selection and actions.",
                           "EDropdown 统一提供单选、多选和操作菜单。"),
                capabilities: [
                    t("Bind one value or a Set and provide EDropdownOption values.", "绑定单值或 Set，并提供 EDropdownOption 选项。"),
                    t("Use EAction for commands with optional Lucide icons and destructive roles.", "用 EAction 声明操作，可选 Lucide 图标和危险角色。"),
                    t("Disabled options remain visible.", "禁用项保持可见。"),
                ],
                constraints: [
                    t("Bind to persistent storage to remember the selection across launches.", "需要重启后记忆时，绑定到持久化状态。"),
                    t("Keep option values unique. Removing an option does not change the binding.", "选项值保持唯一，移除候选不会自动改写绑定值。"),
                ])
        case .menuItem:
            IOSPlaygroundDocumentation(
                summary: t("Native menu item with theme colors.", "沿用主题色的原生菜单项。"),
                capabilities: [
                    t("Ordinary items inherit the menu accent.", "常规菜单项继承菜单强调色。"),
                    t("A warning tone uses the warning color.", "警告状态使用主题警告色。"),
                    t("Destructive roles use danger color and native semantics.", "危险角色使用主题危险色及原生语义。"),
                ],
                constraints: [t("Provide a localized title and the action to perform.", "提供本地化标题和所需动作。")])
        case .swipeAction:
            IOSPlaygroundDocumentation(
                summary: t("Native swipe action for a list row.", "列表行的原生滑动操作。"),
                capabilities: [
                    t("Used inside a swipeActions closure.", "在 swipeActions 闭包中使用。"),
                    t("Status tones use the current theme.", "状态色来自当前主题。"),
                    t("A destructive role takes precedence over a status tone.", "危险角色优先于状态色。"),
                ],
                constraints: [t("The row controls the edge, full swipe and confirmation.", "滑动方向、整滑触发及确认流程由所在行控制。")])
        case .actionGroup:
            IOSPlaygroundDocumentation(
                summary: t("Vertical action area whose buttons fill the available width.", "纵向动作区，其中按钮铺满可用宽度。"),
                capabilities: [
                    t("Stacks EButton children vertically with the standard control spacing.", "按标准控件间距纵向排列 EButton。"),
                    t("Child buttons expand to full width through the environment.", "子按钮通过环境值铺满宽度。"),
                    t("Works with mixed emphasis, destructive and disabled buttons.", "支持混合层级、危险和禁用按钮。"),
                ],
                constraints: [
                    t("The caller supplies roles and submit/cancel behavior explicitly.", "角色与提交/取消行为由调用方显式提供。"),
                ])
        case .picker:
            IOSPlaygroundDocumentation(
                summary: t("Segmented single selection.", "分段单选。"),
                capabilities: [
                    t("Use ESegmented for a few mutually exclusive choices.", "少量互斥选项用 ESegmented。"),
                    t("Apply .eSegmentDisabled() to a tagged option or .disabled(true) to the whole control.", "单项禁用用 .eSegmentDisabled()，整组禁用用 .disabled(true)。"),
                    t("The selection binding reflects the active segment.", "当前分段由绑定值决定。"),
                ],
                constraints: [
                    t("Use a stable tag matching the selection type. Use EDropdown for dropdowns.", "tag 必须稳定且类型与绑定值一致。下拉选择统一用 EDropdown。"),
                ])
        case .toggle:
            IOSPlaygroundDocumentation(
                summary: t("Native switch bound to a Boolean, tinted by the brand accent.", "绑定 Boolean 的原生开关，用品牌强调色着色。"),
                capabilities: [
                    t("Accent follows light, dark and increased-contrast pairs.", "强调色跟随明、暗和高对比度配对。"),
                    t("44 pt minimum row height with a localizable label.", "行高至少 44 pt，标签可本地化。"),
                    t("Disabled state through the standard .disabled modifier.", "禁用状态使用标准 .disabled。"),
                ],
                constraints: [
                    t("The binding reflects the user's choice only; background commits are the caller's job.",
                      "绑定只表达用户选择，后台提交由调用方管理。"),
                ])
        case .textField:
            IOSPlaygroundDocumentation(
                summary: t("Text, secure password and search input with leading and trailing accessories.", "统一文本、密码和搜索输入，支持前后附件。"),
                capabilities: [
                    t("Title and optional prompt are separate Text values.", "标题和可选 prompt 是独立的 Text。"),
                    t("isInvalid draws the danger border.", "isInvalid 绘制危险色边框。"),
                    t("FocusState, submitLabel and onSubmit keep native behavior.", "FocusState、submitLabel 和 onSubmit 保持原生行为。"),
                ],
                constraints: [
                    t("It does not trim, truncate, validate or store history.", "不 trim、截断、校验或保存历史。"),
                ])
        case .field:
            IOSPlaygroundDocumentation(
                summary: t("Form field that combines label, editor, hint and error.", "组合标签、编辑器、提示和错误的表单字段。"),
                capabilities: [
                    t("Optional hint text below the editor.", "编辑器下方可选提示文字。"),
                    t("Error text replaces the hint and adds a warning icon.", "错误文字取代提示并带警示图标。"),
                    t("Any editor can be the content slot.", "内容槽可放任意编辑器。"),
                ],
                constraints: [
                    t("Give the inner editor its own accessibility title; the label alone is decorative.",
                      "内部编辑器需有自己的可访问标题，外部标签只是装饰。"),
                    t("It never clears the value or moves focus automatically.", "不自动清值或移动焦点。"),
                ])
        case .form:
            IOSPlaygroundDocumentation(
                summary: t("Edit a device name in a scrolling form. Cancel restores the saved name.", "编辑表单使用自适应页边距，取消时恢复已保存的设备名称。"),
                capabilities: [
                    t("Insets are 16 pt compact and 24 pt regular.", "页边距 compact 16 pt、regular 24 pt。"),
                    t("Keyboard dismisses interactively when scrolling.", "滚动时键盘可交互收起。"),
                    t("Use style: .grouped for system sections.", "使用 style: .grouped 呈现系统分组。"),
                ],
                constraints: [
                    t("Save requires a changed, nonblank name. Busy locks editing. Switch back to Normal to leave the error preview.",
                      "名称不能为空或与已保存值相同。忙碌时锁定编辑，切回正常状态可退出错误演示。"),
                    t("Only the embedded preview limits height. The host owns FocusState and keyboard toolbar.",
                      "仅嵌套预览限制高度。FocusState 与键盘工具栏由宿主负责。"),
                ])
        case .card:
            IOSPlaygroundDocumentation(
                summary: t("Use a static card or make the whole card one button with ECard(action:).", "默认展示内容，传入 ECard(action:) 后整卡可点击。"),
                capabilities: [
                    t("Standard card inset and 16 pt corner radius.", "标准卡片内边距与 16 pt 圆角。"),
                    t("Follows light, dark and increased contrast.", "随明、暗和高对比度变化。"),
                    t("Only floating actions use interactive glass on iOS 26+ when transparency is allowed.", "仅 .floating 整卡操作在 iOS 26 及以上使用交互玻璃，降低透明度时恢复实色。"),
                ],
                constraints: [
                    t("Use a static card for independent controls. Keep content cards opaque.", "内含独立控件时用静态卡片，正文卡片保持实色。"),
                ])
        case .settingsRow:
            IOSPlaygroundDocumentation(
                summary: t("Single-page settings with ESettingsRow for General, File Transfers and Notifications.", "单页设置用 ESettingsRow 分为通用、文件传输和通知三组。"),
                capabilities: [
                    t("The group manages dividers, insets and corners.", "分组统一管理分隔线、内边距和圆角。"),
                    t("Use picker, toggle, input, slider and value for standard rows.", "常用行直接用 picker、toggle、input、slider 和 value。"),
                    t("Use navigation, action or destructive for tappable rows.", "整行点击用 navigation、action 或 destructive。"),
                    t("Use custom for a trailing control or a complete custom row.", "用 custom 自定义尾部控件或整行。"),
                ],
                constraints: [
                    t("Edit all eight preferences in place. Changes affect only this preview.", "八项偏好在同一页直接修改，仅对当前示例生效。"),
                    t("Supply the label once and let the group draw the dividers.", "标题只传一次，行间分隔线交给分组。"),
                ])
        case .labelValue:
            IOSPlaygroundDocumentation(
                summary: t("Read-only label and value pair.", "只读的标签与值。"),
                capabilities: [
                    t("Value text is selectable.", "值文字可选择。"),
                    t("Long values wrap and keep line breaks.", "长值自动换行并保留换行符。"),
                    t("Secondary caption style for the label.", "标签使用次级说明样式。"),
                ],
                constraints: [
                    t("Pass user text with Text(verbatim:) so it is not looked up as a localization key.",
                      "用户原文用 Text(verbatim:)，避免被当作本地化 key。"),
                ])
        case .badge:
            IOSPlaygroundDocumentation(
                summary: t("Wrap a view in EBadge to show a count or a dot.", "用 EBadge 包裹视图，展示数字角标或圆点。"),
                capabilities: [
                    t("Hide non-positive counts and cap the display at 99+ by default.", "非正数自动隐藏，默认超过 99 显示 99+。"),
                    t("VoiceOver keeps the full count.", "辅助功能保留完整数量。"),
                    t("Warning badges use warningFill with black or white digits chosen for contrast.", "警告角标使用 warningFill 鲜橙底色，按对比度选择黑色或白色数字。"),
                    t("Counts float at the top trailing corner, including in navigation bars.", "内容区和导航栏的数字都悬浮在右上角。"),
                ],
                constraints: [
                    t("Use a custom button label outside the fixed-size iconOnly slot.", "用按钮的自定义标签，避免放进 iconOnly 的固定尺寸图标槽。"),
                    t("Describe the meaning of a dot on its host.", "在宿主的辅助功能描述中说明圆点含义。"),
                ])
        case .tag:
            IOSPlaygroundDocumentation(
                summary: t("Label a category or status with a non-interactive tag.", "用非交互标签标注分类或状态。"),
                capabilities: [
                    t("Choose neutral, primary, success, warning or error.", "支持普通、主色、成功、警告和错误五种语义色。"),
                    t("Warning tags use warning text on warningSurface.", "警告标签使用 warning 文字和 warningSurface 浅底。"),
                    t("Use text alone for categories.", "分类可仅显示文字。"),
                    t("Add a Lucide icon to clarify status.", "可用 Lucide 图标辅助表达状态。"),
                ],
                constraints: [
                    t("Explain the status in words as well as color.", "用文字说明状态，避免只靠颜色区分。"),
                ])
        case .stateView:
            IOSPlaygroundDocumentation(
                summary: t("Placeholder for idle, loading, success, empty and failure content.", "用于空闲、加载、成功、空和失败内容的占位。"),
                capabilities: [
                    t("Five explicit EContentState values with matching icons.", "五种显式 EContentState 及对应图标。"),
                    t("Loading shows a progress indicator.", "加载状态显示进度指示。"),
                    t("Optional detail and an actions slot.", "可选说明文字和操作槽。"),
                ],
                constraints: [
                    t("State must come from the business layer; an empty collection is never read as success.",
                      "状态由业务层明确提供，空集合不会被推断为成功。"),
                    t("Retry actions are supplied by the caller; nothing retries automatically.",
                      "重试操作由调用方提供，不自动重试。"),
                ])
        case .videoPlayer:
            IOSPlaygroundDocumentation(
                summary: t("Native video playback view.", "原生视频播放视图。"),
                capabilities: [
                    t("Uses system playback controls.", "使用系统播放控件。"),
                    t("Accepts a player owned by the caller.", "接收调用方持有的播放器。"),
                    t("Can display an empty player before media is available.", "媒体就绪前可以显示空播放器。"),
                ],
                constraints: [t("The preview loads no media. The host manages playback and audio.", "示例不加载媒体。播放和音频由宿主管理。")])
        case .toast:
            IOSPlaygroundDocumentation(
                summary: t("Show one brief message without buttons.", "展示一条无按钮、不阻塞操作的短提示。"),
                capabilities: [
                    t("Neutral, success, warning or error.", "默认普通，支持成功、警告和错误。"),
                    t("Pass a Lucide icon name to systemImage.", "systemImage 传入 Lucide 图标名，保留状态颜色。"),
                    t("Replacement restarts the two-second timer.", "新消息替换上一条，重新计时两秒。"),
                ],
                constraints: [
                    t("Attach .eToast(toast) once. VoiceOver pauses dismissal. Keep actions on the page.",
                      "根视图挂载一次 .eToast(toast)。VoiceOver 下暂停计时，业务操作由页面提供。"),
                ])
        case .loading:
            IOSPlaygroundDocumentation(
                summary: t("Show an inline spinner or block a view while its task runs.", "行内显示加载状态，或在任务期间临时锁定局部内容或整页。"),
                capabilities: [
                    t("Use ELoading() alone or add a title.", "ELoading() 只显示转圈，也可传入说明文字。"),
                    t("Attach .eLoading to a section or the root navigation container.", "在局部容器或根导航容器上挂载 .eLoading。"),
                    t("Short containers use a compact card with a tinted spinner.", "高度有限时使用紧凑圆角卡片和主题色转圈，空间充足时保留竖排面板。"),
                    t("An optional cancel action stays available while content is disabled.", "加载期间禁用底层操作，可选的取消按钮仍可用。")
                ],
                constraints: [
                    t("Clear the loading flag when the task finishes, including failure and cancellation.", "成功、失败或取消清理完成后由宿主关闭加载。"),
                    t("Use EProgress for measured progress.", "有明确进度时使用 EProgress。")
                ])
        case .progress:
            IOSPlaygroundDocumentation(
                summary: t("Task progress with optional determinate value and cancel action.", "带可选定量值和取消操作的任务进度。"),
                capabilities: [
                    t("Pass progress in 0...1. Use .eProgress to block interaction.", "传入 0...1 的 progress，用 .eProgress 阻断操作。"),
                    t("Indeterminate when progress is nil.", "progress 为 nil 时不定量。"),
                    t("Phases: running, cancelling, cancelled, succeeded, failed.", "阶段：running、cancelling、cancelled、succeeded、failed。"),
                    t("Cancel button only while running.", "取消按钮仅在 running 时显示。"),
                ],
                constraints: [
                    t("EProgressValue rejects NaN, infinity and out-of-range fractions and returns nil.",
                      "EProgressValue 拒绝 NaN、无穷和越界值，返回 nil。"),
                    t("The component never starts or cancels work; a cancel request is not a cancelled result.",
                      "组件不启动或取消任务；取消请求不等于已取消。"),
                ])
        case .alert:
            IOSPlaygroundDocumentation(
                summary: t("Native alerts and confirmations via .eAlert.", "使用 .eAlert 呈现提示、确认和错误。"),
                capabilities: [
                    t("Use isPresented for visibility.", "用 isPresented 控制显示。"),
                    t("Specify cancel and destructive roles.", "显式指定取消和危险角色。"),
                    t("Dismissing clears the error binding.", "关闭后清空错误绑定。"),
                ],
                constraints: [t("Capture the target before presenting.", "展示前固定操作目标。")])
        case .popover:
            IOSPlaygroundDocumentation(
                summary: t("Native popover anchored to a button.", "锚定到按钮的原生浮层。"),
                capabilities: [
                    t("Use a themed icon button or create a trigger that calls show.", "可用主题图标按钮，也可自定义调用 show 的触发器。"),
                    t("Pass a binding for external control or use the built-in state.", "可传入绑定由页面控制，也可使用组件内置状态。"),
                    t("Dismiss after a single choice. Keep multiple selections and sliders open.", "单选后调用 dismiss()，多选或调节滑块时保持打开。")
                ],
                constraints: [
                    t("Read-only popovers dismiss on outside tap without a Close button.", "只读浮层点外部关闭，不放关闭按钮。"),
                    t("Compact layouts use the system presentation. Choose compactAdaptation: .popover only for small content that fits.",
                      "紧凑布局默认由系统适配。只有内容足够简短时才指定 compactAdaptation: .popover。")
                ]
            )
        case .sheet:
            IOSPlaygroundDocumentation(
                summary: t("Browse nearby devices or edit a name in a native sheet.", "在原生任务弹层中浏览附近设备或编辑设备名称。"),
                capabilities: [
                    t("Defaults to full height and accepts native detents for browsing.", "默认全高，可传原生高度档位用于浏览。"),
                    t("Only Save commits a valid name. Cancel or swipe down discards the draft.", "保存才写入有效名称，取消或下拉关闭会舍弃草稿。"),
                    t("Optional toolbar actions can refresh content or save a form.", "可在工具栏添加刷新、保存等操作。"),
                    t("Use task for loading and retry. Clear it to show the result.", "task 控制加载与失败重试，清空后显示结果。"),
                    t("Saving can disable both the close button and swipe dismissal.", "保存期间可同时禁用关闭按钮和下拉关闭。"),
                ],
                constraints: [
                    t("Present it with SwiftUI sheet and let the caller own the data and save result.", "通过 .eSheet 呈现，数据和保存结果由调用方管理。"),
                ])
        }
    }
}
