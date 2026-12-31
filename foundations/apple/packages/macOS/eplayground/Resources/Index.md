# EMacKit Playground · 5.3.0

Platform: macOS 26.0+ · Module: EMacKit · Product: EMacPlayground

Generated from compiled fixtures and bundled Markdown. Runtime GUI, IME, VoiceOver and dynamic material acceptance are separate.

## designkit.mac.button

Source: `foundations/apple/packages/macOS/eplayground/Fixtures/ButtonExample.swift`

# EButton

ID: designkit.mac.button
Module: EMacKit
Platform: macOS 26.0+
Package: 5.3.0

## Purpose
Trigger an explicit action with native primary, secondary, plain, destructive, busy and disabled semantics.

## Capabilities
- Content toolbar — apply `.eControlPlacement(.contentToolbar)` to an inline action group for borderless secondary buttons. Try adding, refreshing and toggling the star. Change the preview accent to compare primary and destructive actions.
- Label — pass a title for text, add systemImage for an icon and text, or set iconOnly to true to show only the icon. The title remains the accessibility name and tooltip.
- Emphasis — text and labeled buttons default to secondary and follow the system style. Use primary for the main action. Standard icon-only buttons in content and sheet headers use colors.hover on hover and colors.pressed while pressed. The star is an independent native Toggle.
- Role — ButtonRole.destructive switches the tint to the danger color.
- Busy — shows a small spinner and disables this button. For a systemImage button, the spinner replaces the icon and keeps the button size stable.
- Async action — pass an async closure and the button spins, ignores repeated clicks and recovers when the action returns.
- Custom label — a ViewBuilder label accepts Lucide SVGs or images; icon-only labels need an accessibility name.

## Parameters, state and constraints
Async actions handle their own failure feedback; use isBusy when several entries share one state. Busy blocks only this button; the fixture increments a local count.

The fixture owns only local @State and resets on component changes or reset. Its bundle parameter defaults to .main; the catalog explicitly injects its own resource bundle. Copy into an app or resource-bearing SwiftPM consumer. Preview settings live in one window-level popover and persist while switching components, affecting only the preview subtree. System information and full documentation/code start collapsed.

## Validation status and known limits
Available: compiled fixtures use public APIs. Requires host capabilities: windows, keyboard and accessibility. Resource/source consistency is checked automatically. macOS 26 foreground interaction, IME, VoiceOver, dynamic materials and cross-window edges require separate acceptance; displayed state is not business success.

# EButton

ID: designkit.mac.button
Module: EMacKit
Platform: macOS 26.0+
Package: 5.3.0

## 用途
触发明确操作，保留原生主次、危险、忙碌和禁用语义。

## 能力
- 内容操作栏 — 给页内操作组设置 `.eControlPlacement(.contentToolbar)`，次要按钮无边框。试用添加、刷新和收藏，观察计数、忙碌和开关状态。切换预览强调色可对照主操作与危险操作。
- 标签 — 只传标题显示文字，传 systemImage 显示图文，增加 iconOnly: true 仅显示图标。标题保留为辅助功能名称和悬停提示。
- 强调度 — 文字和图文按钮默认使用 secondary，跟随系统样式。主操作用 primary。内容区和弹窗标题栏的普通纯图标按钮默认透明，悬停和按下背景分别使用主题的 colors.hover 和 colors.pressed。星标使用独立的原生 Toggle。
- 角色 — ButtonRole.destructive 将着色切换为危险色。
- 忙碌 — 显示小型进度并仅禁用当前按钮。使用 systemImage 的按钮在原图标位置转圈，保持按钮尺寸。
- 异步动作 — 传入 async 闭包时按钮自动转圈、忽略连点，动作返回后恢复。
- 自定义标签 — ViewBuilder 标签可放 Lucide SVG 或图片，仅图标时必须提供可访问名称。

## 参数、状态与约束
异步动作自行处理失败反馈；多个入口共享状态时用 isBusy。忙碌仅禁用此按钮；示例只增加局部计数。

示例只持局部 @State，切换组件或重置后恢复。bundle 参数默认 .main；目录显式注入所属资源 bundle，可复制到应用或带资源的 SwiftPM 消费方。预览设置集中在 Playground 顶部弹出层，当前窗口切换组件时保留，仅作用预览子树；系统信息与完整说明/代码默认折叠。

## 验证状态与已知限制
可用：编译示例直接调用公开 API；需宿主能力：窗口、键盘与辅助功能。资源/源码一致性有自动校验；macOS 26 前台交互、IME、VoiceOver、真实材质和跨窗口边缘仍需单独验收，展示状态不代表业务成功。

```swift
#if os(macOS)
import SwiftUI
import EMacKit

/// 独立可复制示例；默认使用应用 bundle，Playground 显式注入其资源 bundle。
struct ButtonExample: View {
    private let bundle: Bundle
    private let isBusy: Bool
    @State private var count = 0
    @State private var isFavorite = false
    @State private var refreshes = 0

    init(bundle: Bundle = .main, isBusy: Bool = false) {
        self.bundle = bundle
        self.isBusy = isBusy
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            EButton(resource("Primary action"), systemImage: "check", emphasis: .primary, isBusy: isBusy) { count += 1 }
                .accessibilityIdentifier("playground.designkit.mac.button.primary")
            EButton(resource("Secondary action"), systemImage: "folder") { count += 1 }
            EButton(resource("Destructive action"), systemImage: "trash", role: .destructive) { count += 1 }
            EButton(resource("Disabled action"), action: {}).disabled(true)
            EActionGroup {
                EButton(resource("Add item"), systemImage: "plus", iconOnly: true, isBusy: isBusy) { count += 1 }
                    .accessibilityIdentifier("playground.designkit.mac.button.icon")
                EDropdown(resource("Actions"), systemImage: "ellipsis") {
                    EAction(resource("Add item")) { count += 1 }
                }
                EButton(resource("Add item"), systemImage: "plus") { count += 1 }
            }
            Text(resource("Content toolbar")).font(.headline)
            EActionGroup {
                EButton(resource("Add item"), systemImage: "plus", isBusy: isBusy) { count += 1 }
                    .accessibilityIdentifier("playground.designkit.mac.button.toolbar.add")
                // 异步动作：按钮自己转圈、忽略连点，结束后恢复。把自己的刷新方法放在闭包里。
                EButton(resource("Refresh"), systemImage: "refresh-cw", isBusy: isBusy) {
                    try? await Task.sleep(for: .seconds(1))
                    refreshes += 1
                }
                .accessibilityIdentifier("playground.designkit.mac.button.refresh")
                Toggle(isOn: $isFavorite) {
                    Label { Text(resource("Favorite")) } icon: { Image(lucide: "star") }
                }
                .toggleStyle(.button)
                .labelStyle(.iconOnly)
                .help(Text(resource("Favorite")))
                .accessibilityIdentifier("playground.designkit.mac.button.favorite")
            }
            .eControlPlacement(.contentToolbar)
            Text("Refresh count: \(refreshes)", bundle: bundle)
                .accessibilityIdentifier("playground.designkit.mac.button.refreshResult")
            Text("Action count: \(count)", bundle: bundle).accessibilityIdentifier("playground.designkit.mac.button.result")
        }
    }

    private func resource(_ value: String.LocalizationValue) -> LocalizedStringResource {
        LocalizedStringResource(value, bundle: .atURL(bundle.bundleURL))
    }
}
#endif
```

## designkit.mac.pro-action-button

Source: `foundations/apple/packages/macOS/eplayground/Fixtures/ProActionButtonExample.swift`

# EProActionButton

ID: designkit.mac.pro-action-button
Module: EMacKit
Platform: macOS 26.0+
Package: 5.3.0

## Purpose
Compare locked and unlocked actions using EProActionButton and eProLock.

## Capabilities
- Placement — Place a lock on the corner of an icon or tile, at the end of a row, or beside an inline or primary label.
- Actions — A locked action remains clickable. Busy and disabled controls ignore further clicks.
- Menu — EAction uses its single icon slot for the lock when lockedHint is present.

## Parameters, state and constraints
Supply the current entitlement and a localized hint. The host checks access before carrying out an action.

## Validation status and known limits
Both samples count clicks locally and follow the preview appearance. Neither initiates a purchase.

# EProActionButton

ID: designkit.mac.pro-action-button
Module: EMacKit
Platform: macOS 26.0+
Package: 5.3.0

## 用途
对照 EProActionButton 和 eProLock 在锁定与解锁时的外观。

## 能力
- 位置 — 锁标可放在图标或卡片右上角、列表行末尾、行内文字旁或主按钮文字旁。
- 操作 — 锁定时可点击，忙碌和禁用时不能重复触发。
- 菜单 — 为 EAction 传入 lockedHint 后，锁标占用原图标位置。

## 参数、状态与约束
传入当前权益状态和本地化提示。执行实际操作前由宿主检查权益。

## 验证状态与已知限制
两组示例仅记录点击次数，外观跟随预览设置，不发起购买。

```swift
#if os(macOS)
import SwiftUI
import EMacKit

/// 两组只展示锁标与交互，实际操作前由宿主检查权益。
struct ProActionButtonExample: View {
    var bundle: Bundle = .main
    var isBusy = false
    @State private var count = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Action count: \(count)", bundle: bundle)
            preview(locked: true)
            Divider()
            preview(locked: false)
        }
    }

    private func preview(locked: Bool) -> some View {
        let hint = Text("Requires Pro", bundle: bundle)
        return VStack(alignment: .leading, spacing: 12) {
            (locked ? Text("Locked", bundle: bundle) : Text("Unlocked", bundle: bundle)).font(.headline)
            HStack(spacing: 16) {
                EButton(Text("Favorite", bundle: bundle), iconOnly: true, action: record) { EIcon("star") }
                    .eProLock(locked, placement: .icon, hint: hint)
                EButton(emphasis: .secondary, action: record) {
                    VStack {
                        EIcon("folder")
                        Text("Downloads", bundle: bundle)
                    }
                    .padding(12)
                    .eProLock(locked, placement: .tile, hint: hint)
                }
                EDropdown(Text("Actions", bundle: bundle)) {
                    EAction(Text("Save", bundle: bundle), systemImage: "check", lockedHint: locked ? hint : nil, action: record)
                }
            }
            EButton(emphasis: .secondary, action: record) {
                Text("Edit name", bundle: bundle).eProLock(locked, placement: .row, hint: hint)
            }
            EButton(emphasis: .secondary, action: record) {
                Text("Secondary action", bundle: bundle).eProLock(locked, placement: .inline, hint: hint)
            }
            EButton(emphasis: .primary, action: record) {
                Text("Primary action", bundle: bundle).eProLock(locked, placement: .primary, hint: hint)
            }
            EProActionButton(Text("Save", bundle: bundle), isLocked: locked, lockedHint: hint,
                             isBusy: isBusy, action: record)
        }
    }

    private func record() { count += 1 }
}
#endif
```

## designkit.mac.icon

Source: `foundations/apple/packages/macOS/eplayground/Fixtures/IconExample.swift`

# EIcon

ID: designkit.mac.icon
Module: EMacKit
Platform: macOS 26.0+
Package: 5.3.0

## Purpose
Display a Lucide SVG icon.

## Capabilities
- Typography — the theme supplies the symbol's point size and weight.
- Placement — a toolbar uses the theme's toolbar glyph size.

## Parameters, state and constraints
Use EIcon("star") for Lucide icons, EImage(_:bundle:) for assets, and Image(lucide: "star") for native Image parameters. Give a meaningful standalone icon a localized accessibility label. Hide decorative icons from accessibility.

# EIcon

ID: designkit.mac.icon
Module: EMacKit
Platform: macOS 26.0+
Package: 5.3.0

## 用途
展示 Lucide SVG 功能图标。

## 能力
- 字体 — 主题提供符号字号和字重。
- 场景 — 工具栏使用主题的工具栏图标尺寸。

## 参数、状态与约束
功能图标用 EIcon("star")，资源图片用 EImage(_:bundle:)，原生 Image 参数用 Image(lucide: "star")。独立表达含义的图标应有本地化辅助功能名称，装饰图标应从辅助功能树隐藏。

```swift
#if os(macOS)
import SwiftUI
import EMacKit

/// 独立状态图标使用产品本地化名称，字号和字重由当前主题提供。
struct IconExample: View {
    var bundle: Bundle = .main

    var body: some View {
        EIcon("star")
            .accessibilityLabel(Text("Custom icon", bundle: bundle))
    }
}
#endif
```

## designkit.mac.image

Source: `foundations/apple/packages/macOS/eplayground/Fixtures/ImageExample.swift`

# EImage

ID: designkit.mac.image
Module: EMacKit
Platform: macOS 26.0+
Package: 5.3.0

## Purpose
Display a bundled asset or a decoded image.

## Capabilities
- Assets — load a named image from a bundle.
- Decoded images — display an NSImage without applying the icon theme.

## Parameters, state and constraints
Use EImage(nsImage:) for decoded images. Use native when a SwiftUI Image is required.

# EImage

ID: designkit.mac.image
Module: EMacKit
Platform: macOS 26.0+
Package: 5.3.0

## 用途
显示资源图片或已解码的图片。

## 能力
- 资源图片 — 通过名称从资源包加载。
- 解码图片 — 展示 NSImage，保留图片本身的色彩与比例。

## 参数、状态与约束
已解码的图片用 EImage(nsImage:)，需要原生 SwiftUI Image 时取 native。

```swift
#if os(macOS)
import AppKit
import SwiftUI
import EMacKit

/// 使用宿主应用的真实图像演示按比例缩放。
struct ImageExample: View {
    var body: some View {
        EImage(nsImage: NSApplication.shared.applicationIconImage)
            .native.resizable().scaledToFit().frame(width: 48, height: 48)
            .accessibilityHidden(true)
    }
}
#endif
```

## designkit.mac.sheet

Source: `foundations/apple/packages/macOS/eplayground/Fixtures/SheetExample.swift`

# ESheet

ID: designkit.mac.sheet
Module: EMacKit
Platform: macOS 26.0+
Playground Package: 5.3.0

## Purpose
Present a short task or custom settings in the current window’s native sheet.

## Capabilities
- Header — Type a name to enable Copy. Copy and Close share the same compact hit area (32 pt by default) and hover or keyboard focus feedback. Place actions directly in the toolbar slot and let the header set their style.
- In AppleAppKit 0.35.0 or later, pass a running or failed task to replace the body and actions. Clear it to show the result.
- Native presentation — eSheet accepts a Boolean or item binding and fits the presentation to its content.
- Shared layout — ESheet keeps the title and footer outside the scrollable body.
- Close button — `onClose` adds `ESheetCloseButton` to the title bar. The button has a localized accessible name and responds to Escape.
- Standard business settings — eBusinessSettingsSheet uses the same presentation and title bar. The preview uses EBusinessStandardSettings, including Help and Feedback and About.

## Parameters, state and constraints
Keep edits in a draft when Cancel needs to discard them. Set an appropriate frame for a scrollable sheet, as the example does. Choose Show sheet to see the close button in the title bar. The close button, Escape, and Cancel discard the draft. Return saves a nonempty change after trimming surrounding whitespace. A custom title bar can use `ESheetCloseButton` directly. Use EAlert for short confirmations and EToolWindow for tools that can remain open while work continues.

## Validation status and known limits
Draft edits stay in the preview. Selecting a feedback channel can open a mail draft or a link, or copy the displayed contact. Foreground keyboard, cancel and settings selection should be checked in a native window.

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

```swift
#if os(macOS)
import SwiftUI
import EMacKit

struct SheetExample: View {
    @Environment(\.eControlTheme) private var theme
    private let bundle: Bundle
    @State private var draft: NameDraft?
    @State private var showsSettings = false
    @State private var name = ""
    init(bundle: Bundle = .main) {
        self.bundle = bundle
    }

    var body: some View {
        VStack(alignment: .leading, spacing: theme.spacing.group) {
            EActionGroup {
                EButton(resource("Show sheet")) {
                    draft = NameDraft(name)
                }
                .accessibilityIdentifier("playground.designkit.mac.sheet.show-form")
                EButton(resource("Show business settings")) {
                    showsSettings = true
                }
                    .accessibilityIdentifier("playground.designkit.mac.sheet.show-settings")
            }
            if !name.isEmpty {
                Text(verbatim: name).accessibilityIdentifier("playground.designkit.mac.sheet.saved-name")
            }
        }
        .eSheet(item: $draft) { draft in
            @Bindable var draft = draft
            ESheet(title: Text("Edit name", bundle: bundle), onClose: { self.draft = nil }) {
                EField(Text("Name", bundle: bundle)) {
                    EInput(Text("Name", bundle: bundle), text: $draft.name)
                        .accessibilityIdentifier("playground.designkit.mac.sheet.name")
                }
            } toolbar: {
                ECopyButton(draft.trimmedName, title: resource("Copy name"), confirmation: resource("Copied"))
                    .disabled(draft.trimmedName.isEmpty)
            } footer: {
                EActionGroup {
                    EButton(resource("Cancel"), role: .cancel) { self.draft = nil }
                        .accessibilityIdentifier("playground.designkit.mac.sheet.cancel")
                    EButton(resource("Save"), emphasis: .primary) {
                        name = draft.trimmedName
                        self.draft = nil
                    }
                    .disabled(!draft.canSave)
                    .keyboardShortcut(.defaultAction)
                    .accessibilityIdentifier("playground.designkit.mac.sheet.save")
                }
                .frame(maxWidth: .infinity, alignment: .trailing)
            }
            .frame(width: 400, height: 240)
        }
        .eBusinessSettingsSheet(isPresented: $showsSettings) {
            BusinessSettingsPanelExample { showsSettings = false }
        }
    }

    private func resource(_ value: String.LocalizationValue) -> LocalizedStringResource {
        LocalizedStringResource(value, bundle: .atURL(bundle.bundleURL))
    }
}

@Observable final class NameDraft: Identifiable {
    private let original: String
    var name: String
    var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }
    var canSave: Bool { !trimmedName.isEmpty && trimmedName != original }

    init(_ name: String) {
        original = name
        self.name = name
    }
}
#endif
```

## designkit.mac.popover

Source: `foundations/apple/packages/macOS/eplayground/Fixtures/PopoverExample.swift`

# EPopover

ID: designkit.mac.popover
Module: EMacKit
Platform: macOS 26.0+
Playground Package: 5.3.0

## Purpose
Show a short selection or contextual content in a native popover anchored to its trigger.

## Capabilities
- Icon trigger — use a localized title and Lucide SVG to create a themed icon button.
- Custom trigger — pass the supplied `show` action to a button. Supply an `isPresented` binding when the caller also controls presentation.
- Closing — read-only content dismisses on outside click without a Close button. Call `dismiss()` after a single choice. Keep multiple selections and sliders open while editing.

## Parameters, state and constraints
- The popover attaches to the trigger's bounds by default. Omit `arrowEdge` to let SwiftUI choose its direction.
- Size and pad the content for the task. The ESegmented example closes the popover after the selection changes.

# EPopover

ID: designkit.mac.popover
Module: EMacKit
Platform: macOS 26.0+
Playground Package: 5.3.0

## 用途
在触发控件旁显示原生浮层，用于简短选择或与当前操作相关的内容。

## 能力
- 图标入口 — 传入本地化名称和 Lucide SVG，使用主题规定的图标按钮。
- 自定义入口 — 把提供的 `show` 回调接到按钮。页面也要控制开关时传入 `isPresented` 绑定。
- 关闭方式 — 只读内容点击外部关闭，不放关闭按钮。单选完成调用 `dismiss()`。多选和滑块调整时保持打开。

## 参数、状态与约束
- 默认锚定触发控件的边界。省略 `arrowEdge` 时由 SwiftUI 决定箭头方向。
- 内容按实际任务设置尺寸和留白。示例使用 `ESegmented`，选择改变后关闭浮层。

```swift
#if os(macOS)
import SwiftUI
import EMacKit

@MainActor
struct PopoverExample: View {
    private enum Quality: String, CaseIterable {
        case smooth = "Smooth"
        case hd = "HD"
        case ultra = "Ultra HD"
    }

    var bundle: Bundle = .main
    @State private var quality = Quality.smooth
    @State private var showsDetails = false

    private func resource(_ key: String.LocalizationValue) -> LocalizedStringResource {
        LocalizedStringResource(key, bundle: .atURL(bundle.bundleURL))
    }

    var body: some View {
        HStack {
            EPopover(resource("Quality"), systemImage: "sliders-horizontal") { dismiss in
                ESegmented(resource("Quality"), selection: Binding(get: { quality }, set: {
                    quality = $0
                    dismiss()
                })) {
                    ForEach(Quality.allCases, id: \.self) { option in
                        Text(LocalizedStringKey(option.rawValue), bundle: bundle).tag(option)
                    }
                }
                .labelsHidden()
                .frame(minWidth: 130, alignment: .leading)
                .padding()
            }

            EPopover(isPresented: $showsDetails) { show in
                EButton(resource("Show details"), action: show)
            } content: { _ in
                Text("Current quality: \(bundle.localizedString(forKey: quality.rawValue, value: nil, table: nil))", bundle: bundle)
                    .padding()
            }
        }
    }
}
#endif
```

## designkit.mac.help-button

Source: `foundations/apple/packages/macOS/eplayground/Fixtures/HelpButtonExample.swift`

# EHelpButton

ID: designkit.mac.help-button
Module: EMacKit
Platform: macOS 26.0+
Package: 5.3.0

## Purpose
Place short contextual help beside the setting or action it explains.

## Capabilities
- Anchored explanation — clicking the question mark opens a native popover in the current page or sheet.
- Accessible name — the localized title describes the subject to VoiceOver and appears on hover.
- Keyboard dismissal — Escape closes the explanation. The system handles clicks outside the popover.

## Parameters, state and constraints
Supply a localized title and a short message. The button inherits the surrounding control placement and theme. Choose Show sheet to try the same help inside a modal.

# EHelpButton

ID: designkit.mac.help-button
Module: EMacKit
Platform: macOS 26.0+
Package: 5.3.0

## 用途
在设置项或操作旁放置问号按钮，就近解释它的作用。

## 能力
- 锚定说明 — 点击问号后，在当前页面或弹框的按钮旁显示原生浮层。
- 可访问名称 — 本地化标题向 VoiceOver 说明帮助主题，指针悬停也会显示该标题。
- 键盘关闭 — 按 Esc 关闭说明，点击浮层外部由系统处理。

## 参数、状态与约束
提供本地化标题和一段简短正文。按钮继承所在区域的主题和控件尺寸。点击「打开弹窗」可体验模态框内的帮助。

```swift
#if os(macOS)
import SwiftUI
import EMacKit

/// 同一个设置行在普通页面和原生 sheet 中展示各自锚定的帮助。
struct HelpButtonExample: View {
    private let bundle: Bundle
    @State private var showDetails = true
    @State private var showsSheet = false

    init(bundle: Bundle = .main) {
        self.bundle = bundle
    }

    var body: some View {
        VStack(alignment: .leading) {
            settingsRow
            EButton(resource("Show sheet")) { showsSheet = true }
                .accessibilityIdentifier("playground.designkit.mac.help-button.sheet")
        }
        .eSheet(isPresented: $showsSheet) {
            ESheet(title: Text("Show details", bundle: bundle), layout: .center, onClose: { showsSheet = false }) {
                settingsRow
            }
            .frame(width: 340, height: 160)
        }
    }

    private var settingsRow: some View {
        HStack {
            EToggle(Text("Show details", bundle: bundle), isOn: $showDetails)
            EHelpButton(resource("About showing details"),
                        message: resource("Displays additional information below each item."))
                .accessibilityIdentifier("playground.designkit.mac.help-button.trigger")
        }
    }

    private func resource(_ value: String.LocalizationValue) -> LocalizedStringResource {
        LocalizedStringResource(value, bundle: .atURL(bundle.bundleURL))
    }
}
#endif
```

## designkit.mac.copy-action

Source: `foundations/apple/packages/macOS/eplayground/Fixtures/CopyButtonExample.swift`

# ECopyButton

ID: designkit.mac.copy-action
Module: EMacKit
Platform: macOS 26.0+
Package: 5.3.0
API available since: AppleAppKit 0.18.0

## Purpose
Copy a value to the system pasteboard with in-place confirmation.

## Capabilities
- Confirmation — the icon switches to a checkmark and resets by itself; VoiceOver announces the confirmation text.
- Pasteboard — previous pasteboard types are cleared so paste targets never read stale rich content.

## Parameters, state and constraints
Pass the value, a localized action name and a localized confirmation. Use onFailure to report a failed write. Check the result of EPasteboard.copy when the page shows its own toast.

# ECopyButton

ID: designkit.mac.copy-action
Module: EMacKit
Platform: macOS 26.0+
Package: 5.3.0
API 起始版本：AppleAppKit 0.18.0

## 用途
把值复制到系统剪贴板，并原位确认。

## 能力
- 确认 — 图标变为对勾并自动恢复，VoiceOver 播报确认文案。
- 剪贴板 — 先清空旧类型，粘贴方不会读到上一次的富文本。

## 参数、状态与约束
传入值、本地化的操作名和确认文案。可通过 onFailure 提示写入失败。页面自行提示时检查 EPasteboard.copy 的返回值。

```swift
#if os(macOS)
import SwiftUI
import EMacKit

/// 复制后原位显示对勾，并向 VoiceOver 播报确认文案。
struct CopyButtonExample: View {
    var bundle: Bundle = .main

    var body: some View {
        HStack(spacing: 8) {
            Text(verbatim: "192.168.1.2").textSelection(.enabled)
            ECopyButton("192.168.1.2", title: resource("Copy IP address"), confirmation: resource("Copied"))
                .accessibilityIdentifier("playground.designkit.mac.copy-action")
        }
    }

    private func resource(_ value: String.LocalizationValue) -> LocalizedStringResource {
        LocalizedStringResource(value, bundle: .atURL(bundle.bundleURL))
    }
}
#endif
```

## designkit.mac.share-link

Source: `foundations/apple/packages/macOS/eplayground/Fixtures/ShareButtonExample.swift`

# EShareButton

ID: designkit.mac.share-link
Module: EMacKit
Platform: macOS 26.0+
Package: 5.3.0
API available since: AppleAppKit 0.18.0

## Purpose
Open the system share menu for a link, file or generated content.

## Capabilities
- System services — ShareLink provides AirDrop, Mail and installed share extensions; nothing is hard-coded.
- Lazy content — ESharedFile generates the file only after the user picks a target; a failure cancels the share.

## Parameters, state and constraints
Pass a localized title and a URL or ESharedFile. Use EMacKit EFileActions for a separate Save As entry.

# EShareButton

ID: designkit.mac.share-link
Module: EMacKit
Platform: macOS 26.0+
Package: 5.3.0
API 起始版本：AppleAppKit 0.18.0

## 用途
为链接、文件或生成的内容打开系统分享菜单。

## 能力
- 系统服务 — ShareLink 提供隔空投送、邮件和已安装的分享扩展，不写死第三方。
- 延迟内容 — ESharedFile 在用户选择目标后才生成文件，生成失败则终止分享。

## 参数、状态与约束
传入本地化标题和 URL 或 ESharedFile。需要单独的“保存到…”入口时用 EMacKit 的 EFileActions。

```swift
#if os(macOS)
import SwiftUI
import EMacKit

/// 系统分享菜单：链接直接分享，文件在用户选择目标后才生成。
struct ShareButtonExample: View {
    var bundle: Bundle = .main

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            EShareButton(resource("Share link"), url: URL(string: "https://www.apple.com")!)
            EShareButton(resource("Share log"), file: ESharedFile(fileName: "playground-log.txt") {
                Data("Generated when a share target is chosen.\n".utf8)
            }, emphasis: .primary)
        }
    }

    private func resource(_ value: String.LocalizationValue) -> LocalizedStringResource {
        LocalizedStringResource(value, bundle: .atURL(bundle.bundleURL))
    }
}
#endif
```

## designkit.mac.menu

Source: `foundations/apple/packages/macOS/eplayground/Fixtures/DropdownExample.swift`

# EDropdown

ID: designkit.mac.menu
Module: EMacKit
Platform: macOS 26.0+
Package: 5.3.0

## Purpose
Use one dropdown for single selection, multiple selection or commands.

## Capabilities
- Single selection — Bind a value and provide EDropdownOption values. The optional example includes a nil option and a removable choice.
- Multiple selection — Bind a Set. Select the same option again to remove it.
- Commands — Declare EAction items, groups and nested EDropdown menus. Open Mixed menu, More actions, then Appearance.
- Split trigger — primaryAction runs the main command. The indicator opens alternatives.
- Icons — Pass a Lucide name to systemImage. Provide an accessibility label for icon-only triggers.

## Parameters, state and constraints
Keep option values unique. Removing an option leaves the binding unchanged. This demo uses local state. Bind to persistent state for selection across launches. Closing a menu must not run a command.

## Validation status and known limits
Available: compiled fixtures use public APIs. Requires host capabilities: windows, keyboard and accessibility. Resource/source consistency is checked automatically. macOS 26 foreground interaction, IME, VoiceOver, dynamic materials and cross-window edges require separate acceptance; displayed state is not business success.

# EDropdown

ID: designkit.mac.menu
Module: EMacKit
Platform: macOS 26.0+
Package: 5.3.0

## 用途
下拉单选、多选和操作菜单统一用 EDropdown。

## 能力
- 单选 — 绑定单值并传入 EDropdownOption 列表。示例提供空值和可动态移除的候选。
- 多选 — 绑定 Set，再次选择同一项可取消。
- 命令 — 用 EAction、分组和嵌套 EDropdown 组合多级操作。依次打开混合菜单、更多操作和外观。
- 分离按钮 — primaryAction 执行主操作，点击箭头打开其他命令。
- 图标 — systemImage 接受 Lucide 图标名。纯图标触发器要提供辅助功能标签。

## 参数、状态与约束
选项值必须唯一。候选被移除时绑定值保持不变。示例只用本地状态，跨启动记忆需绑定持久化状态。取消菜单不执行操作。

## 验证状态与已知限制
可用：编译示例直接调用公开 API；需宿主能力：窗口、键盘与辅助功能。资源/源码一致性有自动校验；macOS 26 前台交互、IME、VoiceOver、真实材质和跨窗口边缘仍需单独验收，展示状态不代表业务成功。

```swift
#if os(macOS)
import SwiftUI
import EMacKit

/// 独立可复制示例；默认使用应用 bundle，Playground 显式注入其资源 bundle。
struct DropdownExample: View {
    @Environment(\.eControlTheme) private var theme
    private let bundle: Bundle
    @State private var count = 0
    @State private var enabled = false
    @State private var dark = false
    @State private var selected: String?
    @State private var marked: Set<Int> = [0]
    @State private var includeOption = true
    private let isEmpty: Bool

    init(bundle: Bundle = .main, isEmpty: Bool = false) {
        self.isEmpty = isEmpty
        self.bundle = bundle
    }

    private var options: [EDropdownOption<String?>] {
        if isEmpty { return [] }
        var choices: [EDropdownOption<String?>] = [
            EDropdownOption(nil, resource("No selection")),
            EDropdownOption("first", resource("First option"), systemImage: "star"),
            EDropdownOption("disabled", resource("Disabled option"), systemImage: "lock", disabled: true),
        ]
        if includeOption { choices.append(EDropdownOption("dynamic", resource("Dynamic option"))) }
        return choices
    }

    var body: some View {
        VStack(alignment: .leading, spacing: theme.spacing.group) {
            EDropdown(resource("Choose an option"), selection: $selected, options: options)
                .accessibilityIdentifier("playground.designkit.mac.menu.single")
            EToggle(resource("Include dynamic option"), isOn: $includeOption, style: .checkbox)
                .disabled(isEmpty)
            Text(verbatim: selected ?? "nil").accessibilityIdentifier("playground.designkit.mac.menu.selection")
            EDropdown(resource("Multiple selection"), selection: $marked, options: isEmpty ? [] : [
                EDropdownOption(0, resource("First")),
                EDropdownOption(1, resource("Second")),
            ])
            EActionGroup {
                EDropdown(resource("Actions"), systemImage: "sliders-horizontal") {
                    EAction(resource("Run action")) { count += 1 }
                }.accessibilityIdentifier("playground.designkit.mac.menu.icon-trigger")
                EDropdown(resource("Run action"), systemImage: "camera", primaryAction: { count += 1 }) {
                    EAction(resource("Save")) { count += 2 }
                }.accessibilityIdentifier("playground.designkit.mac.menu.split-trigger")
            }
            .controlSize(.small)
            EDropdown(resource("Text-only menu")) {
                EAction(resource("Run action")) { count += 1 }
                EAction(resource("Disabled action")) {}.disabled(true)
            }.accessibilityIdentifier("playground.designkit.mac.menu.text-only")
            EDropdown(resource("Icon menu")) {
                EAction(resource("Run action"), systemImage: "play") { count += 1 }
                EAction(resource("Disabled action"), systemImage: "eye-off") {}.disabled(true)
                EAction(resource("Destructive action"), systemImage: "trash", role: .destructive) { count += 1 }
            }.accessibilityIdentifier("playground.designkit.mac.menu.with-icons")
            EDropdown {
                Section {
                    EAction(resource("Run action")) { count += 1 }
                    EAction(resource("Save"), systemImage: "download") { count += 1 }
                    EAction(resource("Disabled action")) {}.disabled(true)
                } header: { Text("Actions", bundle: bundle) }
                Toggle(isOn: $enabled) {
                    Label { Text("Enabled", bundle: bundle) } icon: { Image(lucide: "bell") }
                }
                EDropdown {
                    EAction(resource("Retry"), systemImage: "refresh-cw") { count += 1 }
                    EDropdown(resource("Appearance")) {
                        Toggle(isOn: $dark) {
                            Label { Text("Dark", bundle: bundle) } icon: { Image(lucide: "moon") }
                        }
                    }
                } label: {
                    Label { Text("More actions", bundle: bundle) } icon: { Image(lucide: "folder") }
                }
                Divider()
                EAction(resource("Destructive action"), role: .destructive) { count += 1 }
            } label: {
                Label { Text("Mixed menu", bundle: bundle) } icon: { Image(lucide: "circle-ellipsis") }
            }.accessibilityIdentifier("playground.designkit.mac.menu.trigger")
            Text("Action count: \(count)", bundle: bundle).accessibilityIdentifier("playground.designkit.mac.menu.result")
            Text(dark ? LocalizedStringKey("Dark") : LocalizedStringKey("Light"), bundle: bundle)
            Text(enabled ? LocalizedStringKey("On") : LocalizedStringKey("Off"), bundle: bundle)
        }
    }

    private func resource(_ value: String.LocalizationValue) -> LocalizedStringResource {
        LocalizedStringResource(value, bundle: .atURL(bundle.bundleURL))
    }
}
#endif
```

## designkit.mac.action

Source: `foundations/apple/packages/macOS/eplayground/Fixtures/ActionExample.swift`

# EAction

ID: designkit.mac.action
Module: EMacKit
Platform: macOS 26.0+
Package: 5.3.0

## Purpose
Declare a command inside EDropdown.

## Capabilities
- Label — Use a localized title and optional Lucide icon.
- Role — The disabled command stays visible. The destructive command resets the example counter.

## Parameters, state and constraints
Execute work only in the action closure. For persistent selection use the selection binding on EDropdown.

## Validation status and known limits
Available: compiled fixtures use public APIs. Requires host capabilities: windows, keyboard and accessibility. Resource/source consistency is checked automatically. macOS 26 foreground interaction, IME, VoiceOver, dynamic materials and cross-window edges require separate acceptance; displayed state is not business success.

# EAction

ID: designkit.mac.action
Module: EMacKit
Platform: macOS 26.0+
Package: 5.3.0

## 用途
在 EDropdown 中声明操作项。

## 能力
- 标签 — 提供本地化标题，可搭配 Lucide 图标。
- 角色 — 禁用项保持可见。示例中的危险操作会清零计数。

## 参数、状态与约束
只在操作闭包中执行命令。记录选中值用 EDropdown 的 selection 绑定。

## 验证状态与已知限制
可用：编译示例直接调用公开 API；需宿主能力：窗口、键盘与辅助功能。资源/源码一致性有自动校验；macOS 26 前台交互、IME、VoiceOver、真实材质和跨窗口边缘仍需单独验收，展示状态不代表业务成功。

```swift
#if os(macOS)
import SwiftUI
import EMacKit

/// 由 EDropdown 展示动作，角色与禁用状态由 EAction 声明。
struct ActionExample: View {
    var bundle: Bundle = .main
    @State private var count = 0

    var body: some View {
        VStack {
            EDropdown(Text("Actions", bundle: bundle)) {
                EAction(Text("Run action", bundle: bundle), systemImage: "play") { count += 1 }
                EAction(Text("Disabled action", bundle: bundle), systemImage: "lock") {}.disabled(true)
                Divider()
                EAction(Text("Destructive action", bundle: bundle), systemImage: "trash", role: .destructive) { count = 0 }
            }
            Text("Action count: \(count)", bundle: bundle)
        }
    }
}
#endif
```

## designkit.mac.status-menu-layout

Source: `foundations/apple/packages/macOS/eplayground/Fixtures/StatusMenuLayoutExample.swift`

# EStatusMenuLayout

ID: designkit.mac.status-menu-layout
Module: EMacKit
Platform: macOS 26.0+
Package: 5.3.0

## Purpose
Lay out a menu bar menu with a header, body and footer.

## Capabilities
- Header and body — the caller supplies both regions.
- Footer — settings and quit items sit below a divider.
- Local preview — the example quit action does not terminate the app.

## Parameters, state and constraints
The host owns scrolling, menu presentation and the real quit route. This preview only changes local text.

# EStatusMenuLayout

ID: designkit.mac.status-menu-layout
Module: EMacKit
Platform: macOS 26.0+
Package: 5.3.0

## 用途
排列菜单栏菜单的标题、正文和底部操作。

## 能力
- 标题和正文 — 两块都由调用方提供。
- 底部 — 设置和退出放在分隔线下面。
- 本地预览 — 示例里的退出不结束应用。

## 参数、状态与约束
滚动、菜单呈现和真正的退出路径由宿主持有。这个预览只改本地文字。

```swift
#if os(macOS)
import SwiftUI
import EMacKit

/// 状态菜单内容只展示布局。退出动作不结束应用，方便在 Playground 里反复看。
struct StatusMenuLayoutExample: View {
    @State private var opened = false

    var body: some View {
        EStatusMenuLayout(footer: [
            .settings(title: "Settings") { opened = true },
            .quit(action: { opened = false })
        ]) {
            Text("ADBox")
                .font(.headline)
                .padding(12)
        } content: {
            Text(opened ? "Settings requested" : "Menu content")
                .padding(12)
        }
        .frame(width: 240)
    }
}
#endif
```

## designkit.mac.status-menu-row

Source: `foundations/apple/packages/macOS/eplayground/Fixtures/StatusMenuRowExample.swift`

# EStatusMenuRow

ID: designkit.mac.status-menu-row
Module: EMacKit
Platform: macOS 26.0+
Package: 5.3.0

## Purpose
Provide a compact action or submenu entry in a status menu.

## Capabilities
- Selection — a one-line action or a title with a subtitle shares the theme’s typography and hover feedback.
- Submenu — use `eStatusMenuSubmenu` for panels with sliders or previews. Nest `EDropdown` for ordinary commands.

## Parameters, state and constraints
The host supplies the action, selection and any shortcut binding. The example updates a local choice displayed in the row.

# EStatusMenuRow

ID: designkit.mac.status-menu-row
Module: EMacKit
Platform: macOS 26.0+
Package: 5.3.0

## 用途
在系统菜单栏面板内呈现紧凑的操作或子菜单入口。

## 能力
- 选中反馈 — 单行操作和带副标题的双行操作都读取当前主题的字号与悬停色。
- 子菜单 — 含滑块和预览的自定义面板用 `eStatusMenuSubmenu`。普通多级命令用嵌套 `EDropdown`。

## 参数、状态与约束
宿主提供动作、选中状态及快捷键绑定。示例中的外观选项仅更新本行显示的值。

```swift
#if os(macOS)
import SwiftUI
import EMacKit

struct StatusMenuRowExample: View {
    @Environment(\.eControlTheme) private var theme
    @State private var submenus = EStatusMenuSubmenus<String>()
    @State private var dark = false
    @State private var size = 16.0

    var body: some View {
        EStatusMenuRow(title: Text("Appearance", bundle: .module), systemImage: "contrast",
                       subtitle: dark ? Text("Dark", bundle: .module) : Text("Light", bundle: .module),
                       isSelected: submenus.selection == "appearance", showsSubmenu: true) {
            submenus.select("appearance")
        }
        .eStatusMenuSubmenu("appearance", in: submenus) {
            VStack(spacing: theme.spacing.controlGroup) {
                Text("Aa").font(.system(size: size))
                    .foregroundStyle(theme.colors.text)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .background(theme.colors.surface, in: RoundedRectangle(cornerRadius: theme.fieldRadius))
                    .environment(\.colorScheme, dark ? .dark : .light)
                Slider(value: $size, in: 12...32) { Text("Text size", bundle: .module) }
                choice(Text("Light", bundle: .module), symbol: "sun", dark: false)
                choice(Text("Dark", bundle: .module), symbol: "moon", dark: true)
            }
            .padding(theme.spacing.group).frame(width: 220)
        }
        .frame(width: 240)
        .onDisappear { submenus.select(nil) }
    }

    private func choice(_ title: Text, symbol: String, dark: Bool) -> some View {
        EStatusMenuRow(title: title, systemImage: symbol, isSelected: self.dark == dark) {
            self.dark = dark
            submenus.select(nil)
        }
    }
}
#endif
```

## designkit.mac.action-group

Source: `foundations/apple/packages/macOS/eplayground/Fixtures/ActionGroupExample.swift`

# EActionGroup

ID: designkit.mac.action-group
Module: EMacKit
Platform: macOS 26.0+
Package: 5.3.0

## Purpose
Group related actions in content, toolbar or floating placement.

## Capabilities
- Grouped actions — lays out related buttons in one row with configurable spacing.
- Glass container — spacing also sets the glass merge threshold for floating buttons.
- Scope — for a few related actions only, not whole-page content.

## Parameters, state and constraints
The group does not own routes, keyboard shortcuts or task state. Floating uses a shared native glass sampling area.

The fixture owns only local @State and resets on component changes or reset. Its bundle parameter defaults to .main; the catalog explicitly injects its own resource bundle. Copy into an app or resource-bearing SwiftPM consumer. Preview settings live in one window-level popover and persist while switching components, affecting only the preview subtree. System information and full documentation/code start collapsed.

## Validation status and known limits
Available: compiled fixtures use public APIs. Requires host capabilities: windows, keyboard and accessibility. Resource/source consistency is checked automatically. macOS 26 foreground interaction, IME, VoiceOver, dynamic materials and cross-window edges require separate acceptance; displayed state is not business success.

# EActionGroup

ID: designkit.mac.action-group
Module: EMacKit
Platform: macOS 26.0+
Package: 5.3.0

## 用途
组合内容区、工具栏或浮动区域中的相关操作。

## 能力
- 操作组 — 把相关按钮排在一行，间距可配置。
- 玻璃容器 — spacing 同时决定浮动按钮的玻璃合并阈值。
- 范围 — 只用于少量相关操作，不包裹整页内容。

## 参数、状态与约束
不拥有路由、快捷键或任务状态。浮动场景共享原生玻璃采样区域。

示例只持局部 @State，切换组件或重置后恢复。bundle 参数默认 .main；目录显式注入所属资源 bundle，可复制到应用或带资源的 SwiftPM 消费方。预览设置集中在 Playground 顶部弹出层，当前窗口切换组件时保留，仅作用预览子树；系统信息与完整说明/代码默认折叠。

## 验证状态与已知限制
可用：编译示例直接调用公开 API；需宿主能力：窗口、键盘与辅助功能。资源/源码一致性有自动校验；macOS 26 前台交互、IME、VoiceOver、真实材质和跨窗口边缘仍需单独验收，展示状态不代表业务成功。

```swift
#if os(macOS)
import SwiftUI
import EMacKit

/// 独立可复制示例；默认使用应用 bundle，Playground 显式注入其资源 bundle。
struct ActionGroupExample: View {
    private let bundle: Bundle
    private let isBusy: Bool
    @State private var count = 0

    init(bundle: Bundle = .main, isBusy: Bool = false) {
        self.bundle = bundle
        self.isBusy = isBusy
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            EActionGroup {
                EButton(resource("Cancel")) { count += 1 }
                EButton(resource("Save"), emphasis: .primary, isBusy: isBusy) { count += 1 }
            }
            Text("Action count: \(count)", bundle: bundle)
        }
    }

    private func resource(_ value: String.LocalizationValue) -> LocalizedStringResource {
        LocalizedStringResource(value, bundle: .atURL(bundle.bundleURL))
    }
}
#endif
```

## designkit.mac.tab-bar

Source: `foundations/apple/packages/macOS/eplayground/Fixtures/TabsExample.swift`

# ETabs

ID: designkit.mac.tab-bar
Module: EMacKit
Platform: macOS 26.0+
Package: 5.3.0

## Purpose
Add, switch and close workspace pages in a single window.

## Capabilities
- Host ownership — With a value array and nonoptional selection, onAdd and onClose request changes. Update sessions after confirmation. Supply status for accessibility and help.
- Editing — onAdd returns an item or nil to cancel. Existing IDs are selected once.
- Pinning — canClose protects individual tabs and pins a protected first tab.
- Navigation — use arrow keys, Delete or the all-tabs menu. Selection scrolls into view.

## Parameters, state and constraints
Bind an array and an optional selected ID. Use stable unique IDs. Closing the selected page prefers its right neighbor, then its left, then nil. The host manages content and resources.

# ETabs

ID: designkit.mac.tab-bar
Module: EMacKit
Platform: macOS 26.0+
Package: 5.3.0

## 用途
在同一窗口中添加、切换和关闭工作页。

## 能力
- 宿主管理 — 使用数组和非可选选择绑定时，onAdd 和 onClose 只发出请求。宿主确认后更新会话。status 提供读屏和悬停标题。
- 编辑 — 加号调用 onAdd，返回空值取消，已有 ID 只选中。
- 固定 — canClose 返回 false 禁止关闭，首项不可关闭时固定在左侧。
- 导航 — 支持左右键、删除键和全部标签菜单，选中项跟随滚动。

## 参数、状态与约束
绑定数组和可选选中 ID，保持 ID 稳定且唯一。关闭当前页先选右邻，再选左邻，无剩余页时清空选择。页面内容和资源由宿主管理。

```swift
#if os(macOS)
import SwiftUI
import EMacKit

struct TabsExample: View {
    @Environment(\.eControlTheme) private var theme
    private struct Page: Identifiable {
        let id: Int
        let title: String
    }
    var bundle: Bundle = .main
    @State private var pages = [Page(id: 0, title: "Home"), Page(id: 1, title: "MagicBox_M22"),
                                Page(id: 2, title: "Pixel 9")]
    @State private var selected: Int? = 1
    @State private var number = 2

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ETabs(items: $pages, selection: $selected, canClose: { $0.id != 0 }, onAdd: {
                number += 1
                return Page(id: number, title: "Tab \(number)")
            }, title: title) { page in
                if page.id == 0 {
                    Image(lucide: "house")
                } else {
                    Circle().fill(page.id == 2 ? theme.colors.secondaryText : theme.colors.success)
                        .frame(width: 7, height: 7)
                }
            }
            if let page = pages.first(where: { $0.id == selected }) {
                title(page).font(.headline)
            }
        }
    }

    private func title(_ page: Page) -> Text {
        page.id == 0 ? Text("Home", bundle: bundle) : Text(verbatim: page.title)
    }
}
#endif
```

## designkit.mac.picker

Source: `foundations/apple/packages/macOS/eplayground/Fixtures/SegmentedExample.swift`

# ESegmented

ID: designkit.mac.picker
Module: EMacKit
Platform: macOS 26.0+
Package: 5.3.0

## Purpose
Present a small set of mutually exclusive choices directly on screen.

## Capabilities
- Theme — Standard segments are 36 pt tall on macOS and inherit the accent color.
- Selection — Use ESegmented with a selection binding and short labels tagged with stable values.
- Motion — The selection background slides between segments. Let the control manage the animation.

## Parameters, state and constraints
Use .eSegmentDisabled() on a tagged option and .disabled(true) on the entire control. Each tag must be stable and match the binding type. Use EDropdown for every dropdown selection.

## Validation status and known limits
Available: compiled fixtures use public APIs. Requires host capabilities: windows, keyboard and accessibility. Resource/source consistency is checked automatically. macOS 26 foreground interaction, IME, VoiceOver, dynamic materials and cross-window edges require separate acceptance; displayed state is not business success.

# ESegmented

ID: designkit.mac.picker
Module: EMacKit
Platform: macOS 26.0+
Package: 5.3.0

## 用途
在页面中直接展示少量互斥选项。

## 能力
- 主题 — macOS 分段默认高 36 pt，沿用主题强调色。
- 选择 — 使用 ESegmented，传入选择绑定和带稳定 .tag 的简短标签。
- 动画 — 选中背景随选择滑动，由组件处理动画。

## 参数、状态与约束
单项禁用用 .eSegmentDisabled()，整组禁用用 .disabled(true)。tag 必须稳定，类型与绑定值一致。下拉选择统一用 EDropdown。

## 验证状态与已知限制
可用：编译示例直接调用公开 API；需宿主能力：窗口、键盘与辅助功能。资源/源码一致性有自动校验；macOS 26 前台交互、IME、VoiceOver、真实材质和跨窗口边缘仍需单独验收，展示状态不代表业务成功。

```swift
#if os(macOS)
import SwiftUI
import EMacKit

/// 独立可复制示例；默认使用应用 bundle，Playground 显式注入其资源 bundle。
struct SegmentedExample: View {
    private let bundle: Bundle
    @State private var segment = 0

    init(bundle: Bundle = .main) {
        self.bundle = bundle
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ESegmented(resource("Segment"), selection: $segment) {
                Text("First", bundle: bundle).tag(0)
                Text("Second", bundle: bundle).tag(1)
                Text("Disabled", bundle: bundle).tag(2).eSegmentDisabled()
            }.accessibilityIdentifier("playground.designkit.mac.picker.segment")
            Text("Selected segment: \(segment)", bundle: bundle).accessibilityIdentifier("playground.designkit.mac.picker.result")
        }
    }

    private func resource(_ value: String.LocalizationValue) -> LocalizedStringResource {
        LocalizedStringResource(value, bundle: .atURL(bundle.bundleURL))
    }
}
#endif
```

## designkit.mac.underline-tabs

Source: `foundations/apple/packages/macOS/eplayground/Fixtures/UnderlineTabsExample.swift`

# EUnderlineTabs

ID: designkit.mac.underline-tabs
Module: EMacKit
Platform: macOS 26.0+
Package: 5.3.0

## Purpose
Choose a secondary category without adding a second filled control.

## Capabilities
- Width — Use equal widths for a sheet or layout: .content for compact categories.
- Selection — Give each option a unique tag matching the binding. Use .eSegmentDisabled() for unavailable options.
- Motion — The selected underline moves with the binding and respects Reduce Motion.

# EUnderlineTabs

ID: designkit.mac.underline-tabs
Module: EMacKit
Platform: macOS 26.0+
Package: 5.3.0

## 用途
在一级分段选择下方切换二级分类，用下划线标明当前选项。

## 能力
- 宽度 — 弹窗默认等宽，紧凑分类传 layout: .content 按内容排列。
- 选项 — 每个 tag 唯一且与绑定同类型，单项禁用用 .eSegmentDisabled()。
- 动效 — 选中线随绑定移动，开启减少动态效果后立即切换。

```swift
#if os(macOS)
import SwiftUI
import EMacKit

/// 独立可复制示例；默认使用应用 bundle，Playground 显式注入其资源 bundle。
struct UnderlineTabsExample: View {
    private let bundle: Bundle
    @State private var segment = 0

    init(bundle: Bundle = .main) {
        self.bundle = bundle
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            EUnderlineTabs(Text("Segment", bundle: bundle), selection: $segment) {
                Text("First", bundle: bundle).tag(0)
                Text("Second", bundle: bundle).tag(1)
                Text("Disabled", bundle: bundle).tag(2).eSegmentDisabled()
            }.accessibilityIdentifier("playground.designkit.mac.underlineTabs.control")
            Text("Selected segment: \(segment)", bundle: bundle).accessibilityIdentifier("playground.designkit.mac.underlineTabs.result")
        }
    }
}
#endif
```

## designkit.mac.toggle

Source: `foundations/apple/packages/macOS/eplayground/Fixtures/ToggleExample.swift`

# EToggle

ID: designkit.mac.toggle
Module: EMacKit
Platform: macOS 26.0+
Package: 5.3.0

## Purpose
Express an immediate Boolean preference using a native switch.

## Capabilities
- Usage — Use style: .checkbox for a check box.
- Binary setting — binds to a Bool and uses the native switch style.
- Accessible title — the title is the accessibility name; hide the visual label with labelsHidden when needed.
- Rich title — accepts LocalizedStringResource or a Text that keeps bundle and verbatim semantics.

## Parameters, state and constraints
Binding is selection, not proof of remote persistence. Preserve an accessible label even when labelsHidden is used.

The fixture owns only local @State and resets on component changes or reset. Its bundle parameter defaults to .main; the catalog explicitly injects its own resource bundle. Copy into an app or resource-bearing SwiftPM consumer. Preview settings live in one window-level popover and persist while switching components, affecting only the preview subtree. System information and full documentation/code start collapsed.

## Validation status and known limits
Available: compiled fixtures use public APIs. Requires host capabilities: windows, keyboard and accessibility. Resource/source consistency is checked automatically. macOS 26 foreground interaction, IME, VoiceOver, dynamic materials and cross-window edges require separate acceptance; displayed state is not business success.

# EToggle

ID: designkit.mac.toggle
Module: EMacKit
Platform: macOS 26.0+
Package: 5.3.0

## 用途
用原生开关表达即时布尔选择。

## 能力
- 用法 — 勾选框使用 style: .checkbox。
- 二态设置 — 绑定 Bool，采用原生开关样式。
- 可访问标题 — title 即辅助功能名称，需要隐藏视觉标签时用 labelsHidden。
- 标题形式 — 支持 LocalizedStringResource，或保留 bundle 与 verbatim 语义的 Text。

## 参数、状态与约束
Binding 表示选择，不表示远端保存成功。隐藏视觉标签后仍须保留可访问名称。

示例只持局部 @State，切换组件或重置后恢复。bundle 参数默认 .main；目录显式注入所属资源 bundle，可复制到应用或带资源的 SwiftPM 消费方。预览设置集中在 Playground 顶部弹出层，当前窗口切换组件时保留，仅作用预览子树；系统信息与完整说明/代码默认折叠。

## 验证状态与已知限制
可用：编译示例直接调用公开 API；需宿主能力：窗口、键盘与辅助功能。资源/源码一致性有自动校验；macOS 26 前台交互、IME、VoiceOver、真实材质和跨窗口边缘仍需单独验收，展示状态不代表业务成功。

```swift
#if os(macOS)
import SwiftUI
import EMacKit

/// 独立可复制示例；默认使用应用 bundle，Playground 显式注入其资源 bundle。
struct ToggleExample: View {
    private let bundle: Bundle
    @State private var enabled = false

    init(bundle: Bundle = .main) {
        self.bundle = bundle
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            EToggle(resource("Enabled"), isOn: $enabled).accessibilityIdentifier("playground.designkit.mac.toggle.control")
            EToggle(resource("Remember this choice"), isOn: $enabled, style: .checkbox)
            EButton(resource("Change externally")) { enabled.toggle() }
            Text(enabled ? LocalizedStringKey("On") : LocalizedStringKey("Off"), bundle: bundle)
        }
    }

    private func resource(_ value: String.LocalizationValue) -> LocalizedStringResource {
        LocalizedStringResource(value, bundle: .atURL(bundle.bundleURL))
    }
}
#endif
```

## designkit.mac.input-view

Source: `foundations/apple/packages/macOS/eplayground/Fixtures/InputExample.swift`

# EInput

ID: designkit.mac.input-view
Module: EMacKit
Platform: macOS 26.0+
Package: 5.3.0

## Purpose
Edit plain text or a masked password. Clear the value without submitting.

## Capabilities
- Input mode — Plain text by default. Use type: .password for a masked SecureField.
- Clear button — Appears only when the field is focused and contains text. Clearing keeps focus in the field. Set showsClearButton: false to hide it.
- Title as placeholder — the title is both placeholder and accessibility name.
- Rich title — accepts LocalizedStringResource or Text.

## Parameters, state and constraints
No trim, case conversion, history or business validation occurs. The fixture displays the plain text submission count; marked text must remain intact.

The fixture owns only local @State and resets on component changes or reset. Its bundle parameter defaults to .main; the catalog explicitly injects its own resource bundle. Copy into an app or resource-bearing SwiftPM consumer. Preview settings live in one window-level popover and persist while switching components, affecting only the preview subtree. System information and full documentation/code start collapsed.

## Validation status and known limits
Available: compiled fixtures use public APIs. Requires host capabilities: windows, keyboard and accessibility. Resource/source consistency is checked automatically. macOS 26 foreground interaction, IME, VoiceOver, dynamic materials and cross-window edges require separate acceptance; displayed state is not business success.

# EInput

ID: designkit.mac.input-view
Module: EMacKit
Platform: macOS 26.0+
Package: 5.3.0

## 用途
输入明文或密码。清空时保留焦点，不触发提交。

## 能力
- 输入模式 — 默认明文，type: .password 使用原生 SecureField 遮蔽输入。
- 清空按钮 — 仅在输入框聚焦且有内容时显示，清空后保留焦点。传 showsClearButton: false 隐藏。
- 标题即占位 — title 同时是占位文字和辅助功能名称。
- 标题形式 — 支持 LocalizedStringResource 或 Text。

## 参数、状态与约束
不裁剪空白、不改大小写、不保存历史、不执行业务校验。示例显示 明文输入的提交次数；输入法组合文本必须保留。

示例只持局部 @State，切换组件或重置后恢复。bundle 参数默认 .main；目录显式注入所属资源 bundle，可复制到应用或带资源的 SwiftPM 消费方。预览设置集中在 Playground 顶部弹出层，当前窗口切换组件时保留，仅作用预览子树；系统信息与完整说明/代码默认折叠。

## 验证状态与已知限制
可用：编译示例直接调用公开 API；需宿主能力：窗口、键盘与辅助功能。资源/源码一致性有自动校验；macOS 26 前台交互、IME、VoiceOver、真实材质和跨窗口边缘仍需单独验收，展示状态不代表业务成功。

```swift
#if os(macOS)
import SwiftUI
import EMacKit

/// 独立可复制示例；默认使用应用 bundle，Playground 显式注入其资源 bundle。
struct InputExample: View {
    private let bundle: Bundle
    @State private var value = "Studio Mac"
    @State private var password = "example"
    @State private var note = "MacBook Air"
    @State private var submits = 0

    init(bundle: Bundle = .main) {
        self.bundle = bundle
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            EField(resource("Plain text")) {
                EInput(resource("Name"), text: $value)
                    .onSubmit { submits += 1 }
                    .accessibilityIdentifier("playground.designkit.mac.input-view.input")
            }
            EField(resource("Password")) {
                EInput(resource("Password"), text: $password, type: .password)
                    .textContentType(.newPassword)
            }
            EField(resource("Without clear button")) {
                EInput(resource("Name"), text: $note, showsClearButton: false)
            }
            Text("Submit count: \(submits)", bundle: bundle)
        }
    }

    private func resource(_ value: String.LocalizationValue) -> LocalizedStringResource {
        LocalizedStringResource(value, bundle: .atURL(bundle.bundleURL))
    }
}
#endif
```

## designkit.mac.search-field

Source: `foundations/apple/packages/macOS/eplayground/Fixtures/SearchFieldExample.swift`

# ESearchField

ID: designkit.mac.search-field
Module: EMacKit
Platform: macOS 26.0+
Package: 5.3.0

## Purpose
Filter devices or files inside a view. Type Mac, then clear the search.

## Capabilities
- Native search — NSSearchField owns the search icon, clear button, focus and keyboard behavior.
- Theme — The field inherits the host font size, control size and minimum search area height.
- Binding — The field updates the query. The host handles filtering and requests.

## Parameters, state and constraints
Prefer searchable for toolbars and sidebars. Use EInput for plain or secure entry. The field does not save search history.

# ESearchField

ID: designkit.mac.search-field
Module: EMacKit
Platform: macOS 26.0+
Package: 5.3.0

## 用途
在内容区按关键词筛选设备或文件。试试输入 Mac，再点右侧清空按钮。

## 能力
- 原生搜索 — NSSearchField 管理放大镜、清空按钮、焦点和键盘操作。
- 全局主题 — 跟随宿主字号、尺寸档和搜索区最小高度。
- 绑定 — 组件更新查询词，筛选和异步请求由宿主负责。

## 参数、状态与约束
工具栏和侧边栏优先使用系统 searchable。明文和密码使用 EInput。组件不保存搜索历史。

```swift
#if os(macOS)
import SwiftUI
import EMacKit

/// 宿主维护查询词并决定如何筛选，清空查询时恢复全部内容。
struct SearchFieldExample: View {
    var bundle: Bundle = .main
    @Environment(\.eControlTheme) private var theme
    @State private var query = ""
    private let names = ["Studio Mac", "MacBook Air", "iPhone"]

    var body: some View {
        VStack(alignment: .leading, spacing: theme.spacing.group) {
            ESearchField(LocalizedStringResource("Search devices", bundle: .atURL(bundle.bundleURL)), text: $query)
            let matches = names.filter { query.isEmpty || $0.localizedStandardContains(query) }
            if matches.isEmpty {
                Text("No matching devices", bundle: bundle).foregroundStyle(theme.colors.secondaryText)
            }
            ForEach(matches, id: \.self) { name in Text(verbatim: name) }
        }
        .frame(maxWidth: 360, alignment: .leading)
    }
}
#endif
```

## designkit.mac.combo-box

Source: `foundations/apple/packages/macOS/eplayground/Fixtures/ComboBoxExample.swift`

# EComboBox

ID: designkit.mac.combo-box
Module: EMacKit
Platform: macOS 26.0+
Package: 5.3.0

## Purpose
Edit raw text with native NSComboBox suggestions and explicit submission.

## Capabilities
- Editable suggestions — native combo box with free text and a suggestion list.
- Commit semantics — onCommit runs only on commit; cancel, close and focus loss never call it.
- Optional focus binding — isFocused exposes focus to the caller.
- Verbatim title — init(verbatim:) for runtime strings that must not be localization keys.

## Parameters, state and constraints
Suggestions are raw strings, deduplicated by text. Use a typed Picker for distinct objects with equal names. Editing-ended differs from commit; IME, keyboard and pop-up edges need foreground acceptance.

The fixture owns only local @State and resets on component changes or reset. Its bundle parameter defaults to .main; the catalog explicitly injects its own resource bundle. Copy into an app or resource-bearing SwiftPM consumer. Preview settings live in one window-level popover and persist while switching components, affecting only the preview subtree. System information and full documentation/code start collapsed.

## Validation status and known limits
Available: compiled fixtures use public APIs. Requires host capabilities: windows, keyboard and accessibility. Resource/source consistency is checked automatically. macOS 26 foreground interaction, IME, VoiceOver, dynamic materials and cross-window edges require separate acceptance; displayed state is not business success.

The native ComboBox uses EControlTheme.typography.nativeBodySize. The local larger-text preview updates both this native size and SwiftUI body typography. Actual glyph metrics, IME composition and focus still require foreground verification.

# EComboBox

ID: designkit.mac.combo-box
Module: EMacKit
Platform: macOS 26.0+
Package: 5.3.0

## 用途
用原生 NSComboBox 建议编辑原文并明确提交。

## 能力
- 可编辑候选 — 原生组合框，支持自由输入和候选列表。
- 提交语义 — 只有提交才调用 onCommit，取消、关闭和失焦都不调用。
- 可选焦点绑定 — isFocused 向调用方暴露焦点。
- 原文标题 — init(verbatim:) 用于不能当作本地化 key 的运行时字符串。

## 参数、状态与约束
候选为按文本去重的原文。同名不同对象用强类型 Picker。编辑结束不等于提交；输入法、键盘和弹出边缘需要前台验收。

示例只持局部 @State，切换组件或重置后恢复。bundle 参数默认 .main；目录显式注入所属资源 bundle，可复制到应用或带资源的 SwiftPM 消费方。预览设置集中在 Playground 顶部弹出层，当前窗口切换组件时保留，仅作用预览子树；系统信息与完整说明/代码默认折叠。

## 验证状态与已知限制
可用：编译示例直接调用公开 API；需宿主能力：窗口、键盘与辅助功能。资源/源码一致性有自动校验；macOS 26 前台交互、IME、VoiceOver、真实材质和跨窗口边缘仍需单独验收，展示状态不代表业务成功。

原生 ComboBox 使用 EControlTheme.typography.nativeBodySize。本页放大预览同时更新该原生字号与 SwiftUI 正文排版。实际字形度量、输入法组合与焦点仍须前台验证。

```swift
#if os(macOS)
import SwiftUI
import EMacKit

/// 独立可复制示例；默认使用应用 bundle，Playground 显式注入其资源 bundle。
struct ComboBoxExample: View {
    private let bundle: Bundle
    private let isEmpty: Bool
    @State private var value = ""
    @State private var suggestions = ["Alpha", "Bravo", "中文输入", "Alpha"]
    @State private var submits = 0
    @State private var editingEnds = 0

    init(bundle: Bundle = .main, isEmpty: Bool = false) {
        self.bundle = bundle
        self.isEmpty = isEmpty
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            EComboBox(resource("Suggestions"), text: $value, suggestions: isEmpty ? [] : suggestions,
                      onEditingEnded: { _ in editingEnds += 1 }) { _ in submits += 1 }
                .accessibilityIdentifier("playground.designkit.mac.combo-box.input")
            EActionGroup {
                EButton(resource("Reverse options")) { suggestions.reverse() }
                EButton(resource("Remove options")) { suggestions = [] }
                EButton(resource("Restore options")) { suggestions = ["Alpha", "Bravo", "中文输入", "Alpha"] }
            }
            Text(verbatim: value).accessibilityIdentifier("playground.designkit.mac.combo-box.result")
            Text("Submit count: \(submits)", bundle: bundle)
            Text("Editing ended: \(editingEnds)", bundle: bundle)
        }
    }

    private func resource(_ value: String.LocalizationValue) -> LocalizedStringResource {
        LocalizedStringResource(value, bundle: .atURL(bundle.bundleURL))
    }
}
#endif
```

## designkit.mac.field

Source: `foundations/apple/packages/macOS/eplayground/Fixtures/FieldExample.swift`

# EField

ID: designkit.mac.field
Module: EMacKit
Platform: macOS 26.0+
Package: 5.3.0

## Purpose
Combine a label, editor, hint and validation error.

## Capabilities
- Label and hint — wraps any input with a title and optional hint text.
- Error state — an error message replaces the hint and is shown in the danger color.
- Any content — works with EInput inputs and native controls.

## Parameters, state and constraints
Error replaces hint without changing input or focus. The caller owns validation and provides an editor with the correct accessible title.

The fixture owns only local @State and resets on component changes or reset. Its bundle parameter defaults to .main; the catalog explicitly injects its own resource bundle. Copy into an app or resource-bearing SwiftPM consumer. Preview settings live in one window-level popover and persist while switching components, affecting only the preview subtree. System information and full documentation/code start collapsed.

## Validation status and known limits
Available: compiled fixtures use public APIs. Requires host capabilities: windows, keyboard and accessibility. Resource/source consistency is checked automatically. macOS 26 foreground interaction, IME, VoiceOver, dynamic materials and cross-window edges require separate acceptance; displayed state is not business success.

# EField

ID: designkit.mac.field
Module: EMacKit
Platform: macOS 26.0+
Package: 5.3.0

## 用途
组合标签、编辑器、说明与校验错误。

## 能力
- 标签与提示 — 给任意输入加标题和可选提示文字。
- 错误状态 — error 文案取代提示，并以危险色显示。
- 任意内容 — 可包裹 EInput 输入或原生控件。

## 参数、状态与约束
错误优先显示，但不改输入或焦点。校验由宿主负责，编辑器必须有正确的可访问标题。

示例只持局部 @State，切换组件或重置后恢复。bundle 参数默认 .main；目录显式注入所属资源 bundle，可复制到应用或带资源的 SwiftPM 消费方。预览设置集中在 Playground 顶部弹出层，当前窗口切换组件时保留，仅作用预览子树；系统信息与完整说明/代码默认折叠。

## 验证状态与已知限制
可用：编译示例直接调用公开 API；需宿主能力：窗口、键盘与辅助功能。资源/源码一致性有自动校验；macOS 26 前台交互、IME、VoiceOver、真实材质和跨窗口边缘仍需单独验收，展示状态不代表业务成功。

```swift
#if os(macOS)
import SwiftUI
import EMacKit

/// 独立可复制示例；默认使用应用 bundle，Playground 显式注入其资源 bundle。
struct FieldExample: View {
    private let bundle: Bundle
    private let isInvalid: Bool
    @State private var value = ""

    init(bundle: Bundle = .main, isInvalid: Bool = false) {
        self.bundle = bundle
        self.isInvalid = isInvalid
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            EField(resource("Name"), hint: resource("Whitespace and marked text are preserved"),
                   error: isInvalid ? resource("Review this long validation message and correct the value without losing your input") : nil) {
                EInput(resource("Name"), text: $value).accessibilityIdentifier("playground.designkit.mac.field.input")
            }
            Text(verbatim: value)
        }
    }

    private func resource(_ value: String.LocalizationValue) -> LocalizedStringResource {
        LocalizedStringResource(value, bundle: .atURL(bundle.bundleURL))
    }
}
#endif
```

## designkit.mac.card

Source: `foundations/apple/packages/macOS/eplayground/Fixtures/CardExample.swift`

# ECard

ID: designkit.mac.card
Module: EMacKit
Platform: macOS 26.0+
Package: 5.3.0

## Purpose
Group content on a semantic opaque surface.

## Capabilities
- Surface container — theme surface fill with the card radius and card inset.
- Full width — stretches to the available width, content aligned leading.
- No navigation or glass — the card does not own navigation or glass effects.

## Parameters, state and constraints
Use `ECard(action:)` for one action across the entire card. The system provides button feedback. Use `.disabled(true)` to disable interaction. If the content has its own controls, omit the action.

The fixture owns only local @State and resets on component changes or reset. Its bundle parameter defaults to .main; the catalog explicitly injects its own resource bundle. Copy into an app or resource-bearing SwiftPM consumer. Preview settings live in one window-level popover and persist while switching components, affecting only the preview subtree. System information and full documentation/code start collapsed.

## Validation status and known limits
Available: compiled fixtures use public APIs. Requires host capabilities: windows, keyboard and accessibility. Resource/source consistency is checked automatically. macOS 26 foreground interaction, IME, VoiceOver, dynamic materials and cross-window edges require separate acceptance; displayed state is not business success.

# ECard

ID: designkit.mac.card
Module: EMacKit
Platform: macOS 26.0+
Package: 5.3.0

## 用途
在语义实色背景上组织内容。

## 能力
- 表面容器 — 主题表面色、卡片圆角和卡片内边距。
- 撑满宽度 — 填满可用宽度，内容靠前对齐。
- 不含导航和玻璃 — 卡片不拥有导航或玻璃效果。

## 参数、状态与约束
整张卡片执行同一操作时用 `ECard(action:)`。整卡可点击，交互反馈由系统提供，用 `.disabled(true)` 禁用。内容含独立控件时省略 action。

示例只持局部 @State，切换组件或重置后恢复。bundle 参数默认 .main；目录显式注入所属资源 bundle，可复制到应用或带资源的 SwiftPM 消费方。预览设置集中在 Playground 顶部弹出层，当前窗口切换组件时保留，仅作用预览子树；系统信息与完整说明/代码默认折叠。

## 验证状态与已知限制
可用：编译示例直接调用公开 API；需宿主能力：窗口、键盘与辅助功能。资源/源码一致性有自动校验；macOS 26 前台交互、IME、VoiceOver、真实材质和跨窗口边缘仍需单独验收，展示状态不代表业务成功。

```swift
#if os(macOS)
import SwiftUI
import EMacKit

/// 独立可复制示例；默认使用应用 bundle，Playground 显式注入其资源 bundle。
struct CardExample: View {
    private let bundle: Bundle
    @State private var count = 0

    init(bundle: Bundle = .main) {
        self.bundle = bundle
    }

    var body: some View {
        VStack(spacing: 12) {
            ECard {
                Text("Cards do not own navigation or glass effects", bundle: bundle)
            }
            ECard(action: { count += 1 }) {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Run action", bundle: bundle).font(.headline)
                    Text("Action count: \(count)", bundle: bundle)
                }
            }
        }
    }
}
#endif
```

## designkit.mac.card-grid

Source: `foundations/apple/packages/macOS/eplayground/Fixtures/CardGridExample.swift`

# ECardGrid

ID: designkit.mac.card-grid
Module: EMacKit
Platform: macOS 26.0+
Package: 5.3.0

## Purpose
Arrange device summaries or app icons in columns that adapt to the available width.

## Capabilities
- Summary grid — `ECardGrid(.summary)` places the icon beside the title and detail for devices or projects.
- Tile grid — `ECardGrid(.tile)` places the title below the icon for apps or assets.
- Adaptive layout — The theme supplies spacing and insets. Narrow panels use one column.

## Parameters, state and constraints
`ECardGridLayout` controls the arrangement of each `ECardItem`. Use a static `ECard` for controls that must remain visible. The host provides scrolling and stable item IDs. The example marks the selection with `.eActionSelected` and displays its name below the grids.

## Validation status and known limits
Resize the window to check the column count in both grids. Selecting an item should clear the previous selection. The example only updates local state. It never connects to a device or launches an app.

# ECardGrid

ID: designkit.mac.card-grid
Module: EMacKit
Platform: macOS 26.0+
Package: 5.3.0

## 用途
在可用宽度内排列设备摘要或应用图标，随窗口宽度调整列数。

## 能力
- 摘要网格 — `ECardGrid(.summary)` 将图标放在标题和补充信息左侧，适合设备和项目。
- 图标网格 — `ECardGrid(.tile)` 将标题放在图标下方，适合应用和素材。
- 自适应布局 — 主题提供卡片间距和内边距，窄面板回到单列。

## 参数、状态与约束
`ECardGridLayout` 决定网格内 `ECardItem` 的排布。需要常驻独立控件时，可放入不带整卡操作的 `ECard`。宿主负责滚动和稳定的项目 ID。示例通过 `.eActionSelected` 标记选中项，并在下方显示名称。

## 验证状态与已知限制
改变窗口宽度，检查两种网格的列数。切换选中项时，原选择应取消。示例只修改本地状态，不连接设备或启动应用。

```swift
#if os(macOS)
import SwiftUI
import EMacKit

/// 示例只记录选择，不连接设备或启动应用。
struct CardGridExample: View {
    private let bundle: Bundle
    @State private var selection: String?

    init(bundle: Bundle = .main) {
        self.bundle = bundle
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Devices", bundle: bundle).font(.headline)
            ECardGrid(.summary, minimumColumnWidth: 280) {
                ForEach(["Mi TV", "Pixel 9"], id: \.self) { name in
                    ECardItem(title: Text(verbatim: name), detail: Text("Online", bundle: bundle),
                              action: { selection = name }) {
                        EIcon(name == "Mi TV" ? "tv" : "smartphone")
                    }
                    .eActionSelected(selection == name)
                }
            }

            Text("Applications", bundle: bundle).font(.headline)
            ECardGrid(.tile) {
                app("Camera", icon: "camera")
                app("Calendar", icon: "calendar")
                app("Settings", icon: "settings")
            }
            ELabelValue(Text("Selection", bundle: bundle),
                        value: selection.map { Text(verbatim: $0) } ?? Text("No selection", bundle: bundle))
        }
    }

    private func app(_ name: String.LocalizationValue, icon: String) -> some View {
        let title = String(localized: name, bundle: bundle)
        return ECardItem(title: Text(verbatim: title), action: { selection = title }) {
            EIcon(icon)
        }
        .eActionSelected(selection == title)
    }
}
#endif
```

## designkit.mac.card-item

Source: `foundations/apple/packages/macOS/eplayground/Fixtures/CardItemExample.swift`

# ECardItem

ID: designkit.mac.card-item
Module: EMacKit
Platform: macOS 26.0+
Package: 5.3.0

## Purpose
Give a device or project card a primary action and independent secondary controls.

## Capabilities
- Content — Provide a title and an `EIcon` or image, with an optional line of detail.
- Independent actions — Buttons in `actions` appear on hover, on keyboard focus or when VoiceOver is enabled.
- Layout — Standalone items use the summary layout. Inside `ECardGrid(.tile)`, they use the tile layout.

## Parameters, state and constraints
`action` handles clicks on the card body. Both `detail` and `actions` are optional. Secondary buttons are siblings of the primary button. The host handles confirmation, navigation and data updates.

## Validation status and known limits
Clicking the card body should increment the action count. The side button should toggle the online state without changing the count. The example uses local state. Verify keyboard and VoiceOver interactions in a foreground window.

# ECardItem

ID: designkit.mac.card-item
Module: EMacKit
Platform: macOS 26.0+
Package: 5.3.0

## 用途
让卡片主体执行主操作，同时为设备或项目提供独立的辅助操作。

## 能力
- 内容 — 传入标题和 `EIcon` 或图片，按需添加一行补充信息。
- 独立操作 — 在 `actions` 闭包中放入按钮。指针悬停、键盘聚焦或启用 VoiceOver 时可用。
- 布局 — 单独使用时默认显示摘要，放进 `ECardGrid(.tile)` 后切换为图标卡。

## 参数、状态与约束
`action` 只处理卡片主体点击。`detail` 和 `actions` 均可省略。独立按钮与主体按钮同级。宿主负责确认、导航和数据更新。

## 验证状态与已知限制
点击卡片主体应增加动作次数。使用侧边按钮应切换在线状态，次数保持不变。示例仅模拟本地状态，键盘和 VoiceOver 交互需在前台窗口验证。

```swift
#if os(macOS)
import SwiftUI
import EMacKit

/// 主操作累加次数，独立按钮仅修改本地示例状态。
struct CardItemExample: View {
    private let bundle: Bundle
    @State private var online = true
    @State private var count = 0

    init(bundle: Bundle = .main) {
        self.bundle = bundle
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ECardItem(
                title: Text(verbatim: "Mi TV"),
                detail: online ? Text("Online", bundle: bundle) : Text("Offline", bundle: bundle),
                action: { count += 1 }
            ) {
                EIcon("tv")
            } actions: {
                EButton(online ? resource("Mark offline") : resource("Mark online"),
                        systemImage: online ? "wifi-off" : "wifi", iconOnly: true) {
                    online.toggle()
                }
            }
            ECardItem(action: { count += 1 }, iconStyle: .original) {
                EIcon("smartphone").frame(width: 42, height: 42)
            } label: {
                Text(verbatim: "Pixel 9").font(.headline)
                Text(verbatim: "192.168.1.12").font(.body.monospaced())
            }
            Text("Action count: \(count)", bundle: bundle)
        }
    }

    private func resource(_ value: String.LocalizationValue) -> LocalizedStringResource {
        LocalizedStringResource(value, bundle: .atURL(bundle.bundleURL))
    }
}
#endif
```

## designkit.mac.settings-row

Source: `foundations/apple/packages/macOS/eplayground/Fixtures/SettingsGroupExample.swift`

# ESettingsGroup

ID: designkit.mac.settings-row
Module: EMacKit
Platform: macOS 26.0+
Package: 5.3.0

## Purpose
Group standard and custom ESettingsRow items with automatic dividers, insets and corners.

## Capabilities
- Standard rows — Use picker, toggle, input, slider or value. The picker uses EDropdown and accepts one value or a Set.
- Commands — Use navigation, action or destructive when the entire row should respond.
- Custom content — Use custom with a title for a trailing control or supply a complete row with custom { … }.

## Parameters, state and constraints
Supply each title once. The group draws separators. Bind values to the host settings for persistence.

## Validation status and known limits
Available: compiled fixtures use public APIs. Requires host capabilities: windows, keyboard and accessibility. Resource/source consistency is checked automatically. macOS 26 foreground interaction, IME, VoiceOver, dynamic materials and cross-window edges require separate acceptance; displayed state is not business success.

# ESettingsGroup

ID: designkit.mac.settings-row
Module: EMacKit
Platform: macOS 26.0+
Package: 5.3.0

## 用途
将标准和自定义 ESettingsRow 放入同一分组，统一分隔线、内边距和圆角。

## 能力
- 标准行 — 使用 picker、toggle、input、slider 或 value。picker 内置 EDropdown，支持单值或 Set。
- 整行操作 — 按用途使用 navigation、action 或 destructive。
- 自定义 — custom 传标题可替换尾部控件，custom { … } 可替换整行。

## 参数、状态与约束
每行只传一次标题。行间分隔线由分组绘制。需要记忆时将选项绑定到宿主偏好设置。

## 验证状态与已知限制
可用：编译示例直接调用公开 API；需宿主能力：窗口、键盘与辅助功能。资源/源码一致性有自动校验；macOS 26 前台交互、IME、VoiceOver、真实材质和跨窗口边缘仍需单独验收，展示状态不代表业务成功。

```swift
#if os(macOS)
import SwiftUI
import EMacKit

/// 独立可复制示例；默认使用应用 bundle，Playground 显式注入其资源 bundle。
struct SettingsGroupExample: View {
    private let bundle: Bundle
    @State private var appearance = 0
    @State private var segment = 0
    @State private var enabled = false

    init(bundle: Bundle = .main) {
        self.bundle = bundle
    }

    var body: some View {
        ESettingsGroup {
            ESettingsRow.picker(Text("Appearance", bundle: bundle), systemImage: "sun", selection: $appearance, options: [
                EDropdownOption(0, Text("Light", bundle: bundle), systemImage: "sun"),
                EDropdownOption(1, Text("Dark", bundle: bundle), systemImage: "moon"),
            ])
            ESettingsRow.toggle(Text("Background work", bundle: bundle), systemImage: "bell",
                                detail: Text("This long explanation wraps and the control moves below the title when space is limited", bundle: bundle), isOn: $enabled)
                .accessibilityIdentifier("playground.designkit.mac.settings-row.control")
            ESettingsRow.custom(Text("Segment", bundle: bundle), systemImage: "sliders-horizontal") {
                ESegmented(Text("Segment", bundle: bundle), selection: $segment) {
                    Text("First", bundle: bundle).tag(0)
                    Text("Second", bundle: bundle).tag(1)
                }
                .labelsHidden()
            }
        }
    }
}
#endif
```

## designkit.mac.label-value

Source: `foundations/apple/packages/macOS/eplayground/Fixtures/LabelValueExample.swift`

# ELabelValue

ID: designkit.mac.label-value
Module: EMacKit
Platform: macOS 26.0+
Package: 5.3.0

## Purpose
Display a readable, selectable static value next to its meaning.

## Capabilities
- Read-only pair — a title and a value laid out like a settings row.
- Selectable value — the value text can be selected and copied.
- Text values — the value is a Text so it keeps localization or verbatim semantics.

## Parameters, state and constraints
Use Text(verbatim:) for user or protocol content. Formatting and confidentiality belong to the caller.

The fixture owns only local @State and resets on component changes or reset. Its bundle parameter defaults to .main; the catalog explicitly injects its own resource bundle. Copy into an app or resource-bearing SwiftPM consumer. Preview settings live in one window-level popover and persist while switching components, affecting only the preview subtree. System information and full documentation/code start collapsed.

## Validation status and known limits
Available: compiled fixtures use public APIs. Requires host capabilities: windows, keyboard and accessibility. Resource/source consistency is checked automatically. macOS 26 foreground interaction, IME, VoiceOver, dynamic materials and cross-window edges require separate acceptance; displayed state is not business success.

# ELabelValue

ID: designkit.mac.label-value
Module: EMacKit
Platform: macOS 26.0+
Package: 5.3.0

## 用途
展示可读可选择的标签值。

## 能力
- 只读键值 — 标题与值按设置行样式排列。
- 值可选中 — 值文字可选中复制。
- Text 值 — 值为 Text，保留本地化或 verbatim 语义。

## 参数、状态与约束
用户或协议原文使用 Text(verbatim:)。格式化与保密由宿主负责。

示例只持局部 @State，切换组件或重置后恢复。bundle 参数默认 .main；目录显式注入所属资源 bundle，可复制到应用或带资源的 SwiftPM 消费方。预览设置集中在 Playground 顶部弹出层，当前窗口切换组件时保留，仅作用预览子树；系统信息与完整说明/代码默认折叠。

## 验证状态与已知限制
可用：编译示例直接调用公开 API；需宿主能力：窗口、键盘与辅助功能。资源/源码一致性有自动校验；macOS 26 前台交互、IME、VoiceOver、真实材质和跨窗口边缘仍需单独验收，展示状态不代表业务成功。

```swift
#if os(macOS)
import SwiftUI
import EMacKit

/// 独立可复制示例；默认使用应用 bundle，Playground 显式注入其资源 bundle。
struct LabelValueExample: View {
    private let bundle: Bundle
    @State private var value = "  example.original  "

    init(bundle: Bundle = .main) {
        self.bundle = bundle
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            EInput(resource("Original text"), text: $value)
            ELabelValue(resource("Value"), value: Text(verbatim: value))
                .accessibilityIdentifier("playground.designkit.mac.label-value.result")
        }
    }

    private func resource(_ value: String.LocalizationValue) -> LocalizedStringResource {
        LocalizedStringResource(value, bundle: .atURL(bundle.bundleURL))
    }
}
#endif
```

## designkit.mac.text

Source: `foundations/apple/packages/macOS/eplayground/Fixtures/TextExample.swift`

# EText

ID: designkit.mac.text
Module: EMacKit
Platform: macOS 26.0+
Package: 5.3.0

## Purpose
Show text with a semantic role (body, secondary, caption, title, section title, page title, monospaced) instead of raw system fonts and .secondary colors.

## Capabilities
- Seven roles — body, secondary, caption, title, sectionTitle, pageTitle and monospaced.
- Tone override — tone (EStatusTone) replaces the role color for status text.
- Modifier form — .eText(_:tone:) applies a role to Label or any view.
- Three initializers — Text, LocalizedStringResource and verbatim.

## Parameters, state and constraints
Fonts come from ETypography and colors from ESemanticColors through the injected eControlTheme. tone reuses EStatusTone and overrides the role color; status must still carry readable text. .eText(_:tone:) applies the same role to Label or any other view.

The fixture owns only local @State and resets on component changes or reset. Its bundle parameter defaults to .main; the catalog explicitly injects its own resource bundle. Copy into an app or resource-bearing SwiftPM consumer. Preview settings live in one window-level popover and persist while switching components, affecting only the preview subtree. System information and full documentation/code start collapsed.

## Validation status and known limits
Available: compiled fixtures use public APIs. Requires host capabilities: windows, keyboard and accessibility. Resource/source consistency is checked automatically. macOS 26 foreground interaction, IME, VoiceOver, dynamic materials and cross-window edges require separate acceptance; displayed state is not business success.

# EText

ID: designkit.mac.text
Module: EMacKit
Platform: macOS 26.0+
Package: 5.3.0

## 用途
按语义角色（正文、次要、脚注、标题、分组标题、页面标题、等宽）展示文本，取代裸写系统字体与 .secondary。

## 能力
- 七种角色 — body、secondary、caption、title、sectionTitle、pageTitle、monospaced。
- 语义色覆盖 — tone（EStatusTone）覆盖角色颜色，用于状态文字。
- 修饰符形式 — .eText(_:tone:) 可套在 Label 或任意视图上。
- 三种初始化 — Text、LocalizedStringResource 和 verbatim。

## 参数、状态与约束
字体读 ETypography，颜色读 ESemanticColors，均来自注入的 eControlTheme。tone 复用 EStatusTone 并覆盖角色颜色，状态仍须配有可读文字。.eText(_:tone:) 可用于 Label 等任意视图。

示例只持局部 @State，切换组件或重置后恢复。bundle 参数默认 .main；目录显式注入所属资源 bundle，可复制到应用或带资源的 SwiftPM 消费方。预览设置集中在 Playground 顶部弹出层，当前窗口切换组件时保留，仅作用预览子树；系统信息与完整说明/代码默认折叠。

## 验证状态与已知限制
可用：编译示例直接调用公开 API；需宿主能力：窗口、键盘与辅助功能。资源/源码一致性有自动校验；macOS 26 前台交互、IME、VoiceOver、真实材质和跨窗口边缘仍需单独验收，展示状态不代表业务成功。

```swift
#if os(macOS)
import SwiftUI
import EMacKit

/// 独立可复制示例；默认使用应用 bundle，Playground 显式注入其资源 bundle。
struct TextExample: View {
    private let bundle: Bundle

    init(bundle: Bundle = .main) {
        self.bundle = bundle
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            EText(resource("Page title"), role: .pageTitle)
            EText(resource("Section title"), role: .sectionTitle)
            EText(resource("Body text"), role: .body)
            EText(resource("Secondary text"), role: .secondary)
            EText(resource("Caption text"), role: .caption)
            EText(verbatim: "/Users/example/file.txt", role: .monospaced)
            EText(resource("Failed"), role: .caption, tone: .error)
            Label("Label with role", lucide: "tag").eText(.secondary)
        }
    }

    private func resource(_ value: String.LocalizationValue) -> LocalizedStringResource {
        LocalizedStringResource(value, bundle: .atURL(bundle.bundleURL))
    }
}
#endif
```

## designkit.mac.badge

Source: `foundations/apple/packages/macOS/eplayground/Fixtures/BadgeExample.swift`

# EBadge

ID: designkit.mac.badge
Module: EMacKit
Platform: macOS 26.0+
Package: 5.3.0

## Purpose
Add an unread count or a dot to a host view.

## Capabilities
- Warning — warningFill provides an orange background. Digits use black or white based on contrast.
- Count — non-positive counts hide the badge. The default cap is 99+ and max can lower it to 9+.
- Layout — counts float at the top trailing corner in both window toolbars and content views.
- Accessibility — VoiceOver receives the full count. Describe the meaning of a dot on the host.

## Parameters, state and constraints
Wrap the custom button label in EBadge outside the fixed-size iconOnly slot. Leave room between adjacent icons for the widest count.

## Validation status and known limits
The catalog checks the example source against the fixture. Verify layout and VoiceOver in a running macOS app.

# EBadge

ID: designkit.mac.badge
Module: EMacKit
Platform: macOS 26.0+
Package: 5.3.0

## 用途
在宿主视图上展示未读数或圆点。

## 能力
- 警告角标 — warningFill 提供鲜橙底色，数字按对比度选择黑色或白色。
- 数量 — 非正数自动隐藏，默认超过 99 显示 99+，可用 max 改为 9+。
- 布局 — 窗口工具栏和内容区的数字都悬浮在右上角。
- 辅助功能 — 保留完整数量。显示圆点时应在宿主上补充含义。

## 参数、状态与约束
用 EBadge 包裹单个按钮的自定义标签，避免放进 iconOnly 的固定尺寸图标槽。相邻图标之间应为最宽的计数留出空间。

## 验证状态与已知限制
目录测试校验示例源码一致性。实际布局和 VoiceOver 朗读需在运行中的 macOS 应用核对。

```swift
#if os(macOS)
import SwiftUI
import EMacKit

/// 内容区和窗口工具栏都将角标悬浮在图标右上角，为 99+ 留出间距。
struct BadgeExample: View {
    var bundle: Bundle = .main

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            HStack(spacing: 32) {
                ForEach([0, 1, 12, 108], id: \.self) { count in
                    EBadge(count: count) { favorite }
                }
            }
            HStack(spacing: 32) {
                EBadge(dot: true) { favorite }
                    .accessibilityValue(Text("Added to favorites", bundle: bundle))
                EBadge(count: 108) { favorite }.eControlPlacement(.toolbar)
            }
            // 角标与标签沿用各自的警告背景和前景色。
            HStack(spacing: 24) {
                EBadge(count: 12, max: 9, tone: .warning) { favorite }
                ETag(Text("Warning", bundle: bundle), tone: .warning, icon: "triangle-alert")
            }
        }
        .padding()
    }

    private var favorite: some View {
        EIcon("star")
            .frame(width: 18, height: 18)
            .accessibilityLabel(Text("Favorite", bundle: bundle))
    }
}
#endif
```

## designkit.mac.tag

Source: `foundations/apple/packages/macOS/eplayground/Fixtures/TagExample.swift`

# ETag

ID: designkit.mac.tag
Module: EMacKit
Platform: macOS 26.0+
Package: 5.3.0

## Purpose
Label categories and statuses with a non-interactive tag.

## Capabilities
- Warning — warning text and icons appear on warningSurface.
- Categories — omit the icon for plain labels such as Pro.
- Status — pass a Lucide icon to accompany a descriptive title.
- Theme — use neutral, primary, success, warning or error in light and dark mode.

## Parameters, state and constraints
Describe the state in the title. Use a button for actions and EBadge for unread counts.

## Validation status and known limits
The catalog checks the example source against the fixture. Verify layout and VoiceOver in a running macOS app.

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

```swift
#if os(macOS)
import SwiftUI
import EMacKit

/// 分类使用纯文字，状态额外提供可选的 Lucide 图标。
struct TagExample: View {
    var bundle: Bundle = .main

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                ETag(Text("Information", bundle: bundle))
                ETag(Text(verbatim: "Pro"), tone: .primary)
            }
            ETag(Text("Succeeded", bundle: bundle), tone: .success, icon: "circle-check")
            ETag(Text("Warning", bundle: bundle), tone: .warning, icon: "triangle-alert")
            ETag(Text("Failed", bundle: bundle), tone: .error, icon: "circle-alert")
        }
    }
}
#endif
```

## designkit.mac.state-view

Source: `foundations/apple/packages/macOS/eplayground/Fixtures/StateViewExample.swift`

# EStateView

ID: designkit.mac.state-view
Module: EMacKit
Platform: macOS 26.0+
Package: 5.3.0

## Purpose
Present an explicit idle, loading, empty, failure or success result.

## Capabilities
- Five phases — idle, loading, empty, failure and success.
- Title, detail and symbol — optional detail text and Lucide SVG.
- Actions slot — a ViewBuilder for retry or follow-up actions.
- Page layout — use .page() when the state replaces the whole page. Keep search results inline. The retry button only counts attempts in this sample.

## Parameters, state and constraints
The caller supplies phase and retry actions. Empty data is not proof of success or loading; no automatic retry occurs.

The fixture owns only local @State and resets on component changes or reset. Its bundle parameter defaults to .main; the catalog explicitly injects its own resource bundle. Copy into an app or resource-bearing SwiftPM consumer. Preview settings live in one window-level popover and persist while switching components, affecting only the preview subtree. System information and full documentation/code start collapsed.

## Validation status and known limits
Available: compiled fixtures use public APIs. Requires host capabilities: windows, keyboard and accessibility. Resource/source consistency is checked automatically. macOS 26 foreground interaction, IME, VoiceOver, dynamic materials and cross-window edges require separate acceptance; displayed state is not business success.

# EStateView

ID: designkit.mac.state-view
Module: EMacKit
Platform: macOS 26.0+
Package: 5.3.0

## 用途
展示明确的空闲、加载、空内容、失败或成功结果。

## 能力
- 五种阶段 — idle、loading、empty、failure、success。
- 标题、说明与符号 — 可选说明文字和 Lucide SVG。
- 操作插槽 — ViewBuilder 可放重试等后续操作。
- 整页状态 — 状态占满整页时调用 .page()，搜索无结果时保留行内样式。示例重试按钮只统计点击次数。

## 参数、状态与约束
阶段和重试动作由宿主提供。空数据不能推断成功或加载；不自动重试。

示例只持局部 @State，切换组件或重置后恢复。bundle 参数默认 .main；目录显式注入所属资源 bundle，可复制到应用或带资源的 SwiftPM 消费方。预览设置集中在 Playground 顶部弹出层，当前窗口切换组件时保留，仅作用预览子树；系统信息与完整说明/代码默认折叠。

## 验证状态与已知限制
可用：编译示例直接调用公开 API；需宿主能力：窗口、键盘与辅助功能。资源/源码一致性有自动校验；macOS 26 前台交互、IME、VoiceOver、真实材质和跨窗口边缘仍需单独验收，展示状态不代表业务成功。

```swift
#if os(macOS)
import SwiftUI
import EMacKit

/// 独立可复制示例；默认使用应用 bundle，Playground 显式注入其资源 bundle。
struct StateViewExample: View {
    private let bundle: Bundle
    /// StateViewExample(scene: .empty) 与 .failure 分别显示全页引导与恢复操作。
    enum Scene { case controls, empty, failure }
    private let scene: Scene
    @State private var recovered = false
    @State private var phase = 3
    @State private var count = 0

    init(bundle: Bundle = .main, scene: Scene = .controls) {
        self.bundle = bundle
        self.scene = scene
    }

    var body: some View {
        if scene == .controls {
            controls
        } else if recovered {
            EStateView(.success, title: resource("Example ready")) {
                EButton(resource("Reset example")) { recovered = false }
            }.page()
        } else if scene == .empty {
            EStateView(.empty, title: resource("No devices yet"), detail: resource("Add a device to see it here"), systemImage: "monitor") {
                EButton(resource("Add example device"), emphasis: .primary) { recovered = true }
            }.page()
        } else {
            EStateView(.failure, title: resource("Cannot load materials"), detail: resource("Choose the folder again to continue")) {
                EButton(resource("Choose example folder"), emphasis: .primary) { recovered = true }
            }.page()
        }
    }

    private var controls: some View {
        VStack(alignment: .leading, spacing: 12) {
            EDropdown(resource("Content state"), selection: $phase, options: [
                EDropdownOption(0, Text("Idle", bundle: bundle)),
                EDropdownOption(1, Text("Loading", bundle: bundle)),
                EDropdownOption(2, Text("Empty", bundle: bundle)),
                EDropdownOption(3, Text("Failed", bundle: bundle)),
                EDropdownOption(4, Text("Succeeded", bundle: bundle)),
            ])
            EStateView(currentPhase, title: resource("Explicit content state"), detail: resource("The caller owns the result and retry decision")) {
                if phase == 3 {
                    EButton(resource("Retry"), emphasis: .primary) { count += 1 }
                }
            }
            .page()
            Text("Action count: \(count)", bundle: bundle)
        }
    }

    private var currentPhase: EContentState {
        switch phase {
        case 0: .idle
        case 1: .loading
        case 2: .empty
        case 3: .failure
        default: .success
        }
    }

    private func resource(_ value: String.LocalizationValue) -> LocalizedStringResource {
        LocalizedStringResource(value, bundle: .atURL(bundle.bundleURL))
    }
}
#endif
```

## designkit.mac.toast

Source: `foundations/apple/packages/macOS/eplayground/Fixtures/ToastExample.swift`

# EToast

ID: designkit.mac.toast
Module: EMacKit
Platform: macOS 26.0+
Package: 5.3.0

## Purpose
Display a single nonblocking message without buttons.

## Capabilities
- Status — icons and labels share neutral gray, success green, warning amber and danger red. The deletion example uses the trash symbol with the danger color.
- Icon — systemImage overrides the Lucide SVG without changing the tone.
- Replacement — each call replaces the previous message and restarts the two-second timer.

## Parameters, state and constraints
Attach .eToast(toast) once to the root and call toast.show or toast.show(verbatim:) for runtime text. Hover, focus and VoiceOver pause expiry. The page owns persistent content and actions.

The fixture owns only local @State and resets on component changes or reset. Its bundle parameter defaults to .main; the catalog explicitly injects its own resource bundle. Copy into an app or resource-bearing SwiftPM consumer. Preview settings live in one window-level popover and persist while switching components, affecting only the preview subtree. System information and full documentation/code start collapsed.

## Validation status and known limits
Available: compiled fixtures use public APIs. Requires host capabilities: windows, keyboard and accessibility. Resource/source consistency is checked automatically. macOS 26 foreground interaction, IME, VoiceOver, dynamic materials and cross-window edges require separate acceptance; displayed state is not business success.

# EToast

ID: designkit.mac.toast
Module: EMacKit
Platform: macOS 26.0+
Package: 5.3.0

## 用途
展示一条无按钮、不阻塞操作的短提示。

## 能力
- 状态 — 图标和文字共用普通灰、成功绿、警告琥珀色和危险红。删除示例使用危险色和垃圾桶图标。
- 自定义图标 — systemImage 替换 Lucide SVG，保留状态颜色。
- 连续触发 — 新消息替换上一条，重新计时两秒。

## 参数、状态与约束
在根视图挂载一次 .eToast(toast)，调用 toast.show，动态原文用 toast.show(verbatim:)。悬停、聚焦或使用 VoiceOver 时暂停计时。持续信息和操作由页面提供。

示例只持局部 @State，切换组件或重置后恢复。bundle 参数默认 .main；目录显式注入所属资源 bundle，可复制到应用或带资源的 SwiftPM 消费方。预览设置集中在 Playground 顶部弹出层，当前窗口切换组件时保留，仅作用预览子树；系统信息与完整说明/代码默认折叠。

## 验证状态与已知限制
可用：编译示例直接调用公开 API；需宿主能力：窗口、键盘与辅助功能。资源/源码一致性有自动校验；macOS 26 前台交互、IME、VoiceOver、真实材质和跨窗口边缘仍需单独验收，展示状态不代表业务成功。

```swift
#if os(macOS)
import SwiftUI
import EMacKit

/// 独立可复制示例；默认使用应用 bundle，Playground 显式注入其资源 bundle。
struct ToastExample: View {
    private let bundle: Bundle
    @State private var toast = EToastCenter()

    init(bundle: Bundle = .main) { self.bundle = bundle }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            EActionGroup {
                EButton(resource("Copied")) { toast.show(resource("Copied")) }
                EButton(resource("Saved")) { toast.show(resource("Saved"), tone: .success) }
            }
            EActionGroup {
                EButton(resource("Low disk space")) { toast.show(resource("Low disk space"), tone: .warning) }
                EButton(resource("Operation failed")) { toast.show(resource("Operation failed"), tone: .error) }
            }
            EActionGroup {
                EButton(resource("Deleted")) { toast.show(resource("Deleted"), tone: .error, systemImage: "trash") }
                EButton(resource("Added to favorites")) { toast.show(resource("Added to favorites"), tone: .success, systemImage: "star") }
            }
        }
        .frame(maxWidth: .infinity, minHeight: 230, alignment: .topLeading)
        .eToast(toast)
    }

    private func resource(_ value: String.LocalizationValue) -> LocalizedStringResource {
        LocalizedStringResource(value, bundle: .atURL(bundle.bundleURL))
    }
}
#endif
```

## designkit.mac.progress-view

Source: `foundations/apple/packages/macOS/eplayground/Fixtures/ProgressExample.swift`

# EProgress

ID: designkit.mac.progress-view
Module: EMacKit
Platform: macOS 26.0+
Package: 5.3.0

## Purpose
Display determinate or indeterminate external task progress and explicit actions.

## Capabilities
- Inline waiting — EProgress() shows a spinner. Add a title for context.
- Task progress — Pass a fraction in 0...1 for a progress bar. Use hint for details and actions for additional controls.
- Local loading — .eProgressView blocks only its host. Use it on a section that cannot be edited while updating. The local card shows an accent ring and adds a percentage for known progress.
- Window loading — Add scope: .window on the window root only when the whole window must wait.
- Cancellation — onCancel requests cancellation once. Keep the task visible until cleanup finishes.

## Parameters, state and constraints
Validate finite fractions in 0...1 with EProgressValue. Requesting cancellation is not completion; the fixture waits for a separate confirmation and starts no real task.

The fixture owns only local @State and resets on component changes or reset. Its bundle parameter defaults to .main; the catalog explicitly injects its own resource bundle. Copy into an app or resource-bearing SwiftPM consumer. Preview settings live in one window-level popover and persist while switching components, affecting only the preview subtree. System information and full documentation/code start collapsed.

## Validation status and known limits
Available: compiled fixtures use public APIs. Requires host capabilities: windows, keyboard and accessibility. Resource/source consistency is checked automatically. macOS 26 foreground interaction, IME, VoiceOver, dynamic materials and cross-window edges require separate acceptance; displayed state is not business success.

# EProgress

ID: designkit.mac.progress-view
Module: EMacKit
Platform: macOS 26.0+
Package: 5.3.0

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

```swift
#if os(macOS)
import SwiftUI
import EMacKit

/// 独立可复制示例；默认使用应用 bundle，Playground 显式注入其资源 bundle。
struct ProgressExample: View {
    private let bundle: Bundle
    @State private var window = false
    @State private var playing = false
    @State private var blocking = false
    @State private var fraction = 0.4
    @State private var cancelRequested = false
    @State private var cancelled = false

    init(bundle: Bundle = .main) {
        self.bundle = bundle
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Inline waiting", bundle: bundle).font(.headline)
            EProgress(resource("Reading files"))
            Divider()
            Text("Task progress", bundle: bundle).font(.headline)
            if cancelled {
                ETag(resource("Cancelled"))
            } else {
                EProgress(resource("Transferring"), progress: fraction,
                          phase: cancelRequested ? .cancelling : .running,
                          onCancel: {
                              playing = false
                              cancelRequested = true
                          })
            }
            Slider(value: $fraction, in: 0...1)
                .disabled(cancelRequested || cancelled)
            EButton(action: {
                if fraction == 1 { fraction = 0 }
                playing.toggle()
            }) {
                Text(playing ? "Pause demo" : "Play demo", bundle: bundle)
            }
            .disabled(cancelRequested || cancelled)
            .task(id: playing) {
                guard playing else { return }
                while fraction < 1 {
                    do { try await Task.sleep(for: .milliseconds(100)) } catch { return }
                    fraction = min(1, fraction + 0.02)
                }
                playing = false
            }
            if cancelRequested && !cancelled {
                Text("Cancellation requested; waiting for confirmation", bundle: bundle)
                EButton(resource("Confirm cancellation")) { cancelled = true }
            }
            Divider()
            Text("Local loading", bundle: bundle).font(.headline)
            HStack {
                Label("Notes.md", lucide: "file-text")
                Spacer()
                EButton(resource("Load section")) { blocking = true }
            }
            .padding()
            .eProgressView(blocking, title: Text("Preparing", bundle: bundle)) { blocking = false }
            .task(id: blocking) {
                guard blocking else { return }
                do { try await Task.sleep(for: .seconds(5)) } catch { return }
                blocking = false
            }
            Divider()
            Text("Window loading", bundle: bundle).font(.headline)
            EButton(resource("Run 5-second task")) { window = true }
        }
        .eProgressView(window, title: Text("Reading files", bundle: bundle), scope: .window) { window = false }
        .task(id: window) {
            guard window else { return }
            do { try await Task.sleep(for: .seconds(5)) } catch { return }
            window = false
        }
    }

    private func resource(_ value: String.LocalizationValue) -> LocalizedStringResource {
        LocalizedStringResource(value, bundle: .atURL(bundle.bundleURL))
    }
}
#endif
```

## designkit.mac.form

Source: `foundations/apple/packages/macOS/eplayground/Fixtures/FormExample.swift`

# EForm

ID: designkit.mac.form
Module: EMacKit
Platform: macOS 26.0+
Package: 5.3.0

## Purpose
Keep form content scrollable while its action area remains reachable.

## Capabilities
- Usage — Use style: .grouped for system groups. Actions are optional.
- Content plus actions — two slots: fields on top, action buttons below.
- Group spacing — spacing comes from the theme group role.
- State owned by caller — validation and submit state are passed in by the host.

## Parameters, state and constraints
The host owns validation, Enter/Escape behavior, save and cancel. Avoid nesting an unbounded full-page form in another fixed-height form.

The fixture owns only local @State and resets on component changes or reset. Its bundle parameter defaults to .main; the catalog explicitly injects its own resource bundle. Copy into an app or resource-bearing SwiftPM consumer. Preview settings live in one window-level popover and persist while switching components, affecting only the preview subtree. System information and full documentation/code start collapsed.

## Validation status and known limits
Available: compiled fixtures use public APIs. Requires host capabilities: windows, keyboard and accessibility. Resource/source consistency is checked automatically. macOS 26 foreground interaction, IME, VoiceOver, dynamic materials and cross-window edges require separate acceptance; displayed state is not business success.

# EForm

ID: designkit.mac.form
Module: EMacKit
Platform: macOS 26.0+
Package: 5.3.0

## 用途
表单正文可滚动，动作区始终可达。

## 能力
- 用法 — 原生分组传 style: .grouped，底部操作可省略。
- 内容与操作 — 两个插槽：上方字段，下方操作按钮。
- 分组间距 — 间距来自主题 group 角色。
- 状态由调用方持有 — 校验和提交状态由宿主传入。

## 参数、状态与约束
宿主拥有校验、Enter/Escape、保存和取消。避免在固定高度表单中再嵌无界整页表单。

示例只持局部 @State，切换组件或重置后恢复。bundle 参数默认 .main；目录显式注入所属资源 bundle，可复制到应用或带资源的 SwiftPM 消费方。预览设置集中在 Playground 顶部弹出层，当前窗口切换组件时保留，仅作用预览子树；系统信息与完整说明/代码默认折叠。

## 验证状态与已知限制
可用：编译示例直接调用公开 API；需宿主能力：窗口、键盘与辅助功能。资源/源码一致性有自动校验；macOS 26 前台交互、IME、VoiceOver、真实材质和跨窗口边缘仍需单独验收，展示状态不代表业务成功。

```swift
#if os(macOS)
import SwiftUI
import EMacKit

/// 独立可复制示例；默认使用应用 bundle，Playground 显式注入其资源 bundle。
struct FormExample: View {
    private let bundle: Bundle
    private let isBusy: Bool
    private let isInvalid: Bool
    @State private var value = ""
    @State private var count = 0

    init(bundle: Bundle = .main, isBusy: Bool = false, isInvalid: Bool = false) {
        self.bundle = bundle
        self.isBusy = isBusy
        self.isInvalid = isInvalid
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            EForm {
                EField(resource("Name"), error: isInvalid ? resource("Name is required") : nil) {
                    EInput(resource("Name"), text: $value)
                }
                Text("Long form content remains scrollable while actions stay reachable", bundle: bundle)
                EInput(resource("Read only"), text: .constant("Original value")).disabled(true)
            } actions: {
                EActionGroup {
                    EButton(resource("Cancel")) { count += 1 }
                    EButton(resource("Save"), emphasis: .primary, isBusy: isBusy) { count += 1 }
                }
            }.frame(height: 240)
            Text("Action count: \(count)", bundle: bundle)
        }
    }

    private func resource(_ value: String.LocalizationValue) -> LocalizedStringResource {
        LocalizedStringResource(value, bundle: .atURL(bundle.bundleURL))
    }
}
#endif
```

## designkit.mac.page-header

Source: `foundations/apple/packages/macOS/eplayground/Fixtures/PageHeaderExample.swift`

# PageHeaderExample

ID: designkit.mac.page-header
Module: EMacKit
Platform: macOS 26.0+
Package: 5.3.0

## Purpose

Shared page heading and supporting text.

## Capabilities
- Title and subtitle — page title font with an optional secondary subtitle.
- Text inputs — title and subtitle are Text, keeping localization semantics.

# PageHeaderExample

ID: designkit.mac.page-header
Module: EMacKit
Platform: macOS 26.0+
Package: 5.3.0

## 用途

共享页头与说明。

## 能力
- 标题与副标题 — 页面标题字体加可选次要副标题。
- Text 输入 — 标题和副标题是 Text，保留本地化语义。

```swift
#if os(macOS)
import SwiftUI
import EMacKit

struct PageHeaderExample: View {
    var body: some View {
        EPageHeader(title: Text("Settings"), subtitle: Text("Shared page heading"))
    }
}
#endif
```

## designkit.mac.management-page

Source: `foundations/apple/packages/macOS/eplayground/Fixtures/ManagementPageExample.swift`

# EManagementPage

ID: designkit.mac.management-page
Module: EMacKit
Platform: macOS 26.0+
Package: 5.3.0

## Purpose
Browse devices, applications or templates with a shared header and search controls.

## Capabilities
- Tools — the optional tools slot accepts an ESearchField first, then filters, menus and buttons. Search takes the remaining width. Other controls use their ideal sizes and wrap as needed. Omit search for an actions-only row.
- Content — use ECardGrid(.summary) for devices, ECardGrid(.tile) for apps or ESettingsGroup for always-visible switches.
- Actions — supply creation actions in the page header and secondary actions on each ECardItem.

## Parameters, state and constraints
Use ManagementPageExample(scene: .apps) for apps, .devices for devices, .materials for assets or .templates for file templates. The host owns search, selection and item IDs. Do not add an outer scroll view. Empty results use inline EStateView so filters stay available. Actions only affect the example.

# EManagementPage

ID: designkit.mac.management-page
Module: EMacKit
Platform: macOS 26.0+
Package: 5.3.0

## 用途
浏览设备、应用或模板，统一标题、搜索和筛选布局。

## 能力
- 工具区 — tools 是可选插槽。ESearchField 放首位吸收余宽，后面可平铺分段筛选、菜单和多个按钮。筛选按标签等宽，空间不足时工具自动换行。只需操作时可省略搜索，控件按内容宽度排列。
- 内容区 — 设备用 ECardGrid(.summary)，应用用 ECardGrid(.tile)，常驻开关用 ESettingsGroup。
- 操作区 — 新增入口放页头，单项次操作放在 ECardItem 的 actions 内。

## 参数、状态与约束
复制示例后，用 ManagementPageExample(scene: .apps) 查看应用管理，.devices、.materials、.templates 分别展示设备、素材和文件模板。宿主管理查询、选中项和稳定 ID。不要再套滚动容器。无匹配项时用行内 EStateView，保留筛选入口。操作仅修改示例状态。

```swift
#if os(macOS)
import SwiftUI
import EMacKit

/// 设备连接、素材筛选和模板开关仅修改本地示例状态，不访问文件或真实设备。
struct ManagementPageExample: View {
    enum Scene { case devices, apps, materials, templates }

    var bundle: Bundle = .main
    var scene: Scene = .devices

    var body: some View {
        switch scene {
        case .devices: devices
        case .apps: apps
        case .materials: materials
        case .templates: templates
        }
    }

    @State private var query = ""
    @State private var onlineOnly = false
    @State private var online: Set<String> = ["Studio Mac", "Pixel 9"]
    @State private var selection: String?
    private let names = ["Studio Mac", "Pixel 9", "Mi TV", "MacBook Air"]

    private var devices: some View {
        EManagementPage(title: Text("Devices", bundle: bundle)) {
            let matches = names.filter {
                (!onlineOnly || online.contains($0)) && (query.isEmpty || $0.localizedStandardContains(query))
            }
            if matches.isEmpty {
                EStateView(.empty, title: resource("No matching devices")) {
                    EButton(resource("Clear search")) {
                        query = ""
                        onlineOnly = false
                    }
                }
            } else {
                ECardGrid(.summary) {
                    ForEach(matches, id: \.self) { name in
                        let connected = online.contains(name)
                        ECardItem(title: Text(verbatim: name),
                                  detail: connected ? Text("Online", bundle: bundle) : Text("Offline", bundle: bundle),
                                  action: { selection = name }) {
                            EIcon(name == "Mi TV" ? "tv" : name == "Pixel 9" ? "smartphone" : "monitor")
                        } actions: {
                            EButton(connected ? resource("Mark offline") : resource("Mark online"),
                                    systemImage: connected ? "wifi-off" : "wifi", iconOnly: true) {
                                if connected { online.remove(name) } else { online.insert(name) }
                            }
                        }
                        .eActionSelected(selection == name)
                    }
                }
            }
        } tools: {
            ESearchField(resource("Search devices"), text: $query)
            ESegmented(resource("Devices"), selection: $onlineOnly) {
                Text("All devices", bundle: bundle).tag(false)
                Text("Online devices", bundle: bundle).tag(true)
            }
        }
    }

    @Environment(\.locale) private var locale
    @State private var appQuery = ""
    @State private var selectedPackage: String?
    @State private var appType = AppType.thirdParty
    @State private var reversed = false
    private enum AppType { case thirdParty, system, all }

    private var apps: some View {
        let applications: [(name: String, package: String, icon: String, type: AppType)] = [
            (appName("Orbit Video"), "com.orbit.tv", "tv", .thirdParty),
            (appName("Photos"), "com.orbit.gallery", "image", .thirdParty),
            (appName("Files"), "com.orbit.files", "folder", .thirdParty),
            (appName("Terminal"), "com.orbit.shell", "terminal", .thirdParty),
            (appName("Browser"), "com.orbit.browser", "globe", .thirdParty),
            (appName("Music"), "com.orbit.music", "music", .thirdParty),
            (appName("Notes"), "com.orbit.notes", "notebook", .thirdParty),
            (appName("Maps"), "com.orbit.maps", "map", .thirdParty),
            (appName("Camera"), "com.android.camera", "camera", .system),
            (appName("Calendar"), "com.android.calendar", "calendar", .system)
        ]
        return EManagementPage(title: Text("Applications", bundle: bundle),
                               subtitle: selectedPackage.map { Text(verbatim: $0) }) {
            let matches = applications.filter {
                (appType == .all || $0.type == appType) &&
                    (appQuery.isEmpty || $0.name.localizedStandardContains(appQuery) ||
                        $0.package.localizedStandardContains(appQuery))
            }
            if matches.isEmpty {
                EStateView(.empty, title: resource("No matching apps")) {
                    EButton(resource("Clear filters")) {
                        appQuery = ""
                        appType = .all
                    }
                }
            } else {
                ECardGrid(.tile) {
                    ForEach(reversed ? Array(matches.reversed()) : matches, id: \.package) { app in
                        ECardItem(title: Text(verbatim: app.name), action: { selectedPackage = app.package }) {
                            EIcon(app.icon)
                        } actions: {
                            EDropdown(resource("More actions"), systemImage: "ellipsis") {
                                EAction(resource("Show package name"), systemImage: "info") {
                                    selectedPackage = app.package
                                }
                                EAction(resource("Search by package"), systemImage: "search") {
                                    appQuery = app.package
                                }
                            }
                        }
                        .eActionSelected(selectedPackage == app.package)
                    }
                }
            }
        } tools: {
            ESearchField(resource("Search apps or packages"), text: $appQuery)
            ESegmented(resource("App type"), selection: $appType) {
                Text("Third-party", bundle: bundle).tag(AppType.thirdParty)
                Text("System", bundle: bundle).tag(AppType.system)
                Text("All", bundle: bundle).tag(AppType.all)
            }
            EButton(resource("Reverse order"), systemImage: "arrow-up-down", iconOnly: true) {
                reversed.toggle()
            }
            .eActionSelected(reversed)
            .help(Text("Reverse order", bundle: bundle))
        }
    }

    private func appName(_ key: String) -> String {
        bundle.localizedString(forKey: key, value: nil, table: nil, localizations: [locale.language])
    }

    private enum Kind { case all, image, audio, video }
    @State private var kind = Kind.all
    @State private var assetQuery = ""
    @State private var selectedAsset: String?
    private let assets: [(name: String, kind: Kind, icon: String)] = [
        ("Sunrise.jpg", .image, "sun"), ("Cabin.jpg", .image, "house"),
        ("Forest.png", .image, "map"), ("Night.jpg", .image, "moon"),
        ("Coast.png", .image, "camera"), ("Alps.jpg", .image, "image"),
        ("Waves.wav", .audio, "volume-2"), ("Birds.wav", .audio, "radio"),
        ("Rain.wav", .audio, "volume-1"), ("Piano.mp3", .audio, "music"),
        ("Intro.mov", .video, "circle-play"), ("City.mp4", .video, "film")
    ]

    private var materials: some View {
        EManagementPage(title: Text("Asset library", bundle: bundle)) {
            let matches = assets.filter {
                (kind == .all || $0.kind == kind) &&
                    (assetQuery.isEmpty || $0.name.localizedStandardContains(assetQuery))
            }
            if matches.isEmpty {
                EStateView(.empty, title: resource("No matching assets")) {
                    EButton(resource("Clear filters")) {
                        assetQuery = ""
                        kind = .all
                    }
                }
            } else {
                ECardGrid(.tile) {
                    ForEach(matches, id: \.name) { item in
                        ECardItem(title: Text(verbatim: item.name), action: { selectedAsset = item.name }) {
                            EIcon(item.icon)
                        } actions: {
                            EDropdown(resource("More actions"), systemImage: "ellipsis") {
                                EAction(resource("Filter by type")) {
                                    kind = item.kind
                                    assetQuery = ""
                                }
                                EAction(resource("Show only this asset")) {
                                    assetQuery = item.name
                                }
                            }
                        }
                        .eActionSelected(selectedAsset == item.name)
                    }
                }
            }
        } tools: {
            ESearchField(resource("Search assets"), text: $assetQuery)
            ESegmented(resource("Asset type"), selection: $kind) {
                Text("All", bundle: bundle).tag(Kind.all)
                Text("Images", bundle: bundle).tag(Kind.image)
                Text("Audio", bundle: bundle).tag(Kind.audio)
                Text("Video", bundle: bundle).tag(Kind.video)
            }
        }
    }

    @State private var markdown = true
    @State private var plainText = true
    @State private var html = false
    @State private var json = true

    private var templates: some View {
        EManagementPage(title: Text("New file templates", bundle: bundle), layout: .fill) {
            List {
                ESettingsRow.toggle(Text(verbatim: "Markdown"), systemImage: "file-text",
                                    detail: Text(verbatim: ".md"), isOn: $markdown)
                ESettingsRow.toggle(Text("Text document", bundle: bundle), systemImage: "file",
                                    detail: Text(verbatim: ".txt"), isOn: $plainText)
                ESettingsRow.toggle(Text(verbatim: "HTML"), systemImage: "code",
                                    detail: Text(verbatim: ".html"), isOn: $html)
                ESettingsRow.toggle(Text(verbatim: "JSON"), systemImage: "file-type",
                                    detail: Text(verbatim: ".json"), isOn: $json)
            }
            .modifier(EManagementListStyle())
            .frame(maxWidth: 640)
        } footer: {
            Text(verbatim: [markdown, plainText, html, json].filter { $0 }.count.formatted() + " / 4")
                .font(.caption).monospacedDigit()
        }
    }

    private func resource(_ value: String.LocalizationValue) -> LocalizedStringResource {
        LocalizedStringResource(value, bundle: .atURL(bundle.bundleURL))
    }
}
#endif
```

## designkit.mac.editor-page

Source: `foundations/apple/packages/macOS/eplayground/Fixtures/EditorPageExample.swift`

# EEditorPage

ID: designkit.mac.editor-page
Module: EMacKit
Platform: macOS 26.0+
Package: 5.3.0

## Purpose
Edit a draft with a page title, scrollable fields and persistent actions.

## Capabilities
- Fields — pass EField and EInput directly. EEditorPage provides EForm.
- Footer — place Cancel before the primary Save button. The page supplies EActionGroup.

## Parameters, state and constraints
Keep the draft separate from saved data. The example restores the last saved value on Cancel and disables Save for blank or unchanged names. Replace local assignment with the host's actual save operation.

# EEditorPage

ID: designkit.mac.editor-page
Module: EMacKit
Platform: macOS 26.0+
Package: 5.3.0

## 用途
编辑草稿时统一标题、可滚动字段和固定底部操作区。

## 能力
- 字段 — 直接放入 EField 和 EInput，页面已提供 EForm。
- 底部操作 — 先放取消，再放主按钮保存，页面已提供 EActionGroup。

## 参数、状态与约束
草稿与已保存数据分开维护。示例取消时恢复上次保存值，名称为空或未变化时禁用保存。接入业务时由宿主执行实际保存。

```swift
#if os(macOS)
import SwiftUI
import EMacKit

/// 草稿与已保存值分离，取消只撤销当前编辑。
struct EditorPageExample: View {
    var bundle: Bundle = .main
    @State private var saved = "Studio Mac"
    @State private var draft = "Studio Mac"

    var body: some View {
        let name = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        EEditorPage(title: Text("Edit name", bundle: bundle), subtitle: Text(verbatim: saved)) {
            EField(resource("Device name"), error: name.isEmpty ? resource("Name is required") : nil) {
                EInput(resource("Device name"), text: $draft)
            }
        } actions: {
            EButton(resource("Cancel")) { draft = saved }
            EButton(resource("Save"), emphasis: .primary) {
                saved = name
                draft = name
            }
            .disabled(name.isEmpty || name == saved)
        }
    }

    private func resource(_ value: String.LocalizationValue) -> LocalizedStringResource {
        LocalizedStringResource(value, bundle: .atURL(bundle.bundleURL))
    }
}
#endif
```

## designkit.mac.settings-page

Source: `foundations/apple/packages/macOS/eplayground/Fixtures/SettingsPageExample.swift`

# ESettingsPage

ID: designkit.mac.settings-page
Module: EMacKit
Platform: macOS 26.0+
Package: 5.3.0

## Purpose

Shared page insets and scrolling.

## Capabilities
- Page scaffold — scrollable page with the standard inset and section spacing.
- Max content width — maxContentWidth limits line length on wide windows.
- Settings — choose Open settings to present a modal sheet using eBusinessSettingsSheet. EBusinessSettingsPanel switches between General, File transfer and Notifications in the sidebar. Edit ESettingsRow controls inside ESettingsGroup on the right. Changes stay local to the preview.
- Properties — use properties: true to preview a read-only ESettingsPage with a 640 pt reading width.

# ESettingsPage

ID: designkit.mac.settings-page
Module: EMacKit
Platform: macOS 26.0+
Package: 5.3.0

## 用途

统一页内留白与滚动。

## 能力
- 页面骨架 — 带标准边距和分区间距的可滚动页面。
- 最大内容宽度 — maxContentWidth 限制宽窗口下的行长。
- 设置 — 点击「打开设置」，由 eBusinessSettingsSheet 在当前窗口呈现独立模态框。EBusinessSettingsPanel 左侧切换通用、文件传输和通知，右侧用 ESettingsGroup 与 ESettingsRow 编辑。示例值仅在本页保留。
- 属性 — 用 properties: true 预览只读 ESettingsPage，阅读宽度上限 640 pt。

```swift
#if os(macOS)
import SwiftUI
import EMacKit

struct SettingsPageExample: View {
    var bundle: Bundle = .main
    /// SettingsPageExample(properties: true) 展示只读属性。
    var properties = false
    @State private var showingSettings = false
    @State private var appearance = 0
    @State private var language = 0
    @State private var showName = true
    @State private var destination = 0
    @State private var confirm = true
    @State private var retention = 30
    @State private var notify = true
    @State private var sound = false

    var body: some View {
        if properties {
            ESettingsPage(maxContentWidth: 640) {
                EPageHeader(title: Text("Device details", bundle: bundle))
                ESettingsGroup {
                    ESettingsRow.custom { ELabelValue(Text("Device name", bundle: bundle), value: Text(verbatim: "Studio Mac")) }
                    ESettingsRow.custom { ELabelValue(Text("IP address", bundle: bundle), value: Text(verbatim: "192.168.1.12")) }
                    ESettingsRow.custom { ELabelValue(Text("System", bundle: bundle), value: Text(verbatim: "macOS 26")) }
                }
            }
        } else {
            EButton(LocalizedStringResource("Open settings", bundle: .atURL(bundle.bundleURL))) { showingSettings = true }
                .accessibilityIdentifier("playground.settings-page.open")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .eBusinessSettingsSheet(isPresented: $showingSettings) {
                    EBusinessSettingsPanel(sections: sections, onClose: { showingSettings = false })
                }
        }
    }

    // 状态由呈现设置的页面持有，切换分类和重新打开面板时保留用户选择。
    var sections: [EBusinessSettingsSection] {
        [
            EBusinessSettingsSection(id: "general", title: Text("General", bundle: bundle), systemImage: "sliders-horizontal") {
                ESettingsGroup {
                    ESettingsRow.picker(Text("Appearance", bundle: bundle), systemImage: "sun", selection: $appearance, options: [
                        EDropdownOption(0, Text("Follow system", bundle: bundle)),
                        EDropdownOption(1, Text("Light", bundle: bundle)),
                        EDropdownOption(2, Text("Dark", bundle: bundle)),
                    ])
                    ESettingsRow.picker(Text("Language", bundle: bundle), systemImage: "globe", selection: $language, options: [
                        EDropdownOption(0, Text("简体中文", bundle: bundle)),
                        EDropdownOption(1, Text("English", bundle: bundle)),
                        EDropdownOption(2, Text("Follow system", bundle: bundle)),
                    ])
                    ESettingsRow.toggle(Text("Show device name", bundle: bundle), systemImage: "monitor", isOn: $showName)
                }
            },
            EBusinessSettingsSection(id: "transfer", title: Text("File transfer", bundle: bundle), systemImage: "download") {
                ESettingsGroup {
                    ESettingsRow.picker(Text("Save to", bundle: bundle), systemImage: "folder", selection: $destination, options: [
                        EDropdownOption(0, Text("Downloads", bundle: bundle)),
                        EDropdownOption(1, Text("Documents", bundle: bundle)),
                        EDropdownOption(2, Text("Always ask", bundle: bundle)),
                    ])
                    ESettingsRow.toggle(Text("Confirm before receiving", bundle: bundle), systemImage: "shield", isOn: $confirm)
                    ESettingsRow.picker(Text("Keep history", bundle: bundle), systemImage: "history", selection: $retention, options: [
                        EDropdownOption(30, Text("30 days", bundle: bundle)),
                        EDropdownOption(7, Text("7 days", bundle: bundle)),
                        EDropdownOption(0, Text("Never", bundle: bundle)),
                    ])
                }
            },
            EBusinessSettingsSection(id: "notifications", title: Text("Notifications", bundle: bundle), systemImage: "bell") {
                ESettingsGroup {
                    ESettingsRow.toggle(Text("Notify on completion", bundle: bundle), systemImage: "bell", isOn: $notify)
                    ESettingsRow.toggle(Text("Play sound", bundle: bundle), systemImage: "volume-2", isOn: $sound)
                }
            }
        ]
    }
}
#endif
```

## designkit.mac.settings-panel

Source: `foundations/apple/packages/macOS/eplayground/Fixtures/BusinessSettingsPanelExample.swift`

# EBusinessSettingsPanel

ID: designkit.mac.settings-panel
Module: EMacKit
Platform: macOS 26.0+
Package: 5.3.0

## Purpose
Show the standard settings window: a left sidebar and one scrolling page.

## Capabilities
- Sidebar — system sidebar list, one section visible at a time.
- Pages — General, Shortcuts, Unlock, Help and Feedback, and About. Debug builds also include Developer Options.
- Help and Feedback — share the current app’s logs and system information or use sample contacts to draft an email, open a link or copy contact details.
- Close — a sheet supplies one close action for the button and Escape.

## Parameters, state and constraints
The preview keeps language, appearance and text size in memory. The main window saves app preferences. Shortcuts share storage with the shortcut demo. Restore, help, privacy and rating actions only show a preview.

# EBusinessSettingsPanel

ID: designkit.mac.settings-panel
Module: EMacKit
Platform: macOS 26.0+
Package: 5.3.0

## 用途
展示标准设置窗口：左侧栏和一页可滚动内容。

## 能力
- 侧栏 — 系统侧栏列表，一次只显示一个分类。
- 页面 — 通用、快捷键、解锁、帮助与反馈、关于。Debug 版还显示开发者选项。
- 帮助与反馈 — 分享当前应用的日志和系统信息，通过示例渠道打开邮件草稿、跳转链接或复制联系方式。
- 关闭 — sheet 里的关闭按钮和 Esc 共用一个动作。

## 参数、状态与约束
预览里的语言、外观和字号只留在内存。主窗口设置会保存应用偏好。快捷键与快捷键示例共用存储。恢复购买、帮助、隐私和评分只演示点击结果。

```swift
#if os(macOS)
import SwiftUI
import EMacKit

/// 目录预览只修改本地显示状态。主窗口传入应用偏好，关闭由弹窗宿主负责。
package struct BusinessSettingsPanelExample: View {
    private let preferences: EBusinessPreferences?
    private let onClose: (() -> Void)?
    private let bundle = Bundle.module
    static var exampleContacts: [EFeedbackContact] {
        [
            .email("help@example.com"), .discord(URL(string: "https://discord.com")!),
            .qqGroup("123456789"), .wechat("AppSupport")
        ]
    }

    @State private var language = AppLanguage.system
    @State private var appearance = ThemeMode.system
    @State private var textSize = EBusinessTextSize.standard

    @State private var lastSettingsAction: (section: EBusinessSettingsCategory, title: Text)?
    #if DEBUG
    @State private var unlocksForPreview = false
    #endif

    package init(preferences: EBusinessPreferences? = nil, onClose: (() -> Void)? = nil) {
        self.preferences = preferences
        self.onClose = onClose
    }

    package var body: some View {
        #if DEBUG
        let developer = EBusinessDeveloperSettings(unlockAll: $unlocksForPreview)
        #else
        let developer = EBusinessDeveloperSettings()
        #endif
        EBusinessSettingsPanel(standard: standardSettings(developer: developer), onClose: onClose)
    }

    func standardSettings(developer: EBusinessDeveloperSettings) -> EBusinessStandardSettings {
        EBusinessStandardSettings(
            general: {
                if let preferences {
                    EBusinessGeneralSettings(preferences: preferences)
                } else {
                    EBusinessGeneralSettings(
                        languages: Array(AppLanguage.allCases),
                        language: $language,
                        appearance: $appearance,
                        textSize: $textSize
                    )
                }
            },
            shortcuts: { EShortcutCapability() },
            unlock: {
                EBusinessUnlockSettings(status: Text("Preview only", bundle: bundle), openUpgrade: nil,
                                       restore: previewAction("Restore Purchases", in: .unlock))
                actionResult(in: .unlock)
            },
            developer: developer,
            help: {
                EBusinessHelpSettings(
                    help: previewAction("Help", in: .helpFeedback),
                    contacts: Self.exampleContacts,
                    privacy: previewAction("Privacy Policy", in: .helpFeedback)
                ) {
                    if EAppLog.currentConfig != nil {
                        ESettingsRow.custom(Text("Logs", bundle: bundle), systemImage: "share") {
                            EFileActions.logs(appName: ProcessInfo.processInfo.processName)
                        }
                    } else {
                        capText("Initialize the app logger at startup to enable diagnostic logs.")
                    }
                }
                actionResult(in: .helpFeedback)
            },
            about: {
                EBusinessAboutSettings(rating: previewAction("Rate this app", in: .about))
                actionResult(in: .about)
            }
        )
    }

    private func previewAction(_ title: String.LocalizationValue, in section: EBusinessSettingsCategory) -> EBusinessSettingsAction {
        let label = Text(resource(title))
        return EBusinessSettingsAction(label) { lastSettingsAction = (section, label) }
    }

    @ViewBuilder private func actionResult(in section: EBusinessSettingsCategory) -> some View {
        if let lastSettingsAction, lastSettingsAction.section == section {
            ELabelValue(lastSettingsAction.title, value: Text("Preview only", bundle: bundle))
        }
    }

    private func resource(_ value: String.LocalizationValue) -> LocalizedStringResource {
        LocalizedStringResource(value, bundle: .atURL(bundle.bundleURL))
    }
}

#endif
```

## designkit.mac.item-group

Source: `foundations/apple/packages/macOS/eplayground/Fixtures/ItemGroupExample.swift`

# EItemGroup

ID: designkit.mac.item-group
Module: EMacKit
Platform: macOS 26.0+
Package: 5.3.0

## Purpose
Choose items in a group with automatic separators.

## Capabilities
- Layout — Use summary for details with an icon tile or compact for single-line actions.
- Scrolling — maxVisibleRows limits visible rows and enables scrolling on overflow.

# EItemGroup

ID: designkit.mac.item-group
Module: EMacKit
Platform: macOS 26.0+
Package: 5.3.0

## 用途
选择列表按可见行自动绘制分隔线。

## 能力
- 布局 — summary 用于摘要和图标底板，compact 用于单行操作。
- 滚动 — maxVisibleRows 限制可见行数，超出时组内滚动。

```swift
#if os(macOS)
import SwiftUI
import EMacKit

struct ItemGroupExample: View {
    @State private var selected = "Studio"

    var body: some View {
        EItemGroup(.summary, maxVisibleRows: 3) {
            ForEach(["Studio", "Office", "Home", "Lab"], id: \.self) { name in
                EItemRow(systemImage: "monitor", action: { selected = name }) {
                    Text(verbatim: name)
                    Spacer()
                    if selected == name { EIcon("check") }
                }
            }
        }
        EItemGroup(.compact) {
            EItemRow(systemImage: "wifi", action: { selected = "Home" }) {
                Text(verbatim: "Home")
                Spacer()
                EIcon("chevron-right")
            }
        }
    }
}
#endif
```

## designkit.mac.item-row

Source: `foundations/apple/packages/macOS/eplayground/Fixtures/ItemRowExample.swift`

# ItemRowExample

ID: designkit.mac.item-row
Module: EMacKit
Platform: macOS 26.0+
Package: 5.3.0

## Purpose

Shared row hover, selection and action layout.

## Capabilities
- Device lists — EItemGroup uses .summary for details or .compact for one line. Supply EItemRow with systemImage, action and a noninteractive label. Set maxVisibleRows to cap scrolling height.
- Selected state — isSelected uses the theme selection color while pointer hover uses the neutral hover color.
- Free content — any horizontal content with standard row padding.

# ItemRowExample

ID: designkit.mac.item-row
Module: EMacKit
Platform: macOS 26.0+
Package: 5.3.0

## 用途

共享行的悬停、选中与操作布局。

## 能力
- 设备列表 — EItemGroup(.summary) 展示摘要，.compact 展示单行。使用 EItemRow 的 systemImage、action 和非交互内容，maxVisibleRows 限制可见行数。
- 选中状态 — 选中行使用主题选中色，未选中行的悬停使用中性反馈色。
- 自由内容 — 任意横向内容，带标准行边距。

```swift
#if os(macOS)
import SwiftUI
import EMacKit

struct ItemRowExample: View {
    var body: some View {
        EItemRow { Label("Action", lucide: "file"); Spacer(); EToggle("Enabled", isOn: .constant(true)) }
    }
}
#endif
```

## designkit.mac.sidebar-item

Source: `foundations/apple/packages/macOS/eplayground/Fixtures/SidebarItemExample.swift`

# SidebarItemExample

ID: designkit.mac.sidebar-item
Module: EMacKit
Platform: macOS 26.0+
Package: 5.3.0

## Purpose

Shared sidebar item layout.

## Capabilities
- Sidebar row — body font, minimum field height and standard vertical padding.
- Free content — label, icon and trailing accessories are supplied by the caller.

# SidebarItemExample

ID: designkit.mac.sidebar-item
Module: EMacKit
Platform: macOS 26.0+
Package: 5.3.0

## 用途

共享侧栏项目布局。

## 能力
- 侧栏行 — 正文字体、最小字段高度和标准纵向内边距。
- 自由内容 — 标签、图标和尾部附件由调用方提供。

```swift
#if os(macOS)
import SwiftUI
import EMacKit

struct SidebarItemExample: View {
    var body: some View {
        ESidebarItem { Label("Files", lucide: "folder") }
    }
}
#endif
```

## designkit.mac.application-icon

Source: `foundations/apple/packages/macOS/eplayground/Fixtures/ApplicationIconExample.swift`

# ApplicationIconExample

ID: designkit.mac.application-icon
Module: EMacKit
Platform: macOS 26.0+
Package: 5.3.0

## Purpose

Local application icons with an explicit missing-app symbol.

## Capabilities
- Installed app icon — resolved from a bundle identifier through Launch Services.
- Custom path — appPath covers apps not yet registered.
- Fallback symbol — a required Lucide SVG is shown when the app cannot be found.

# ApplicationIconExample

ID: designkit.mac.application-icon
Module: EMacKit
Platform: macOS 26.0+
Package: 5.3.0

## 用途

读取本机应用图标，缺失时显示指定符号。

## 能力
- 已安装应用图标 — 按 Bundle ID 通过 Launch Services 解析。
- 自定义路径 — appPath 覆盖尚未注册的应用。
- 回退符号 — 找不到应用时显示必填的 Lucide SVG。

```swift
#if os(macOS)
import SwiftUI
import EMacKit

struct ApplicationIconExample: View {
    var body: some View {
        EApplicationIcon(bundleIdentifier: "com.apple.Terminal", fallbackSymbol: "terminal")
    }
}
#endif
```

## designkit.mac.reorderable-list

Source: `foundations/apple/packages/macOS/eplayground/Fixtures/ReorderableListExample.swift`

# ReorderableListExample

ID: designkit.mac.reorderable-list
Module: EMacKit
Platform: macOS 26.0+
Package: 5.3.0

## Purpose

Shared reorder interactions with host-owned persistence.

## Capabilities
- Native drag reorder — rows move through the system reorder gesture.
- Keyboard-accessible moves — moveUpLabel and moveDownLabel name the accessibility actions.
- Caller persistence — onMove decides whether a move is accepted; saving is the caller's job.

# ReorderableListExample

ID: designkit.mac.reorderable-list
Module: EMacKit
Platform: macOS 26.0+
Package: 5.3.0

## 用途

排序交互由组件管理，顺序保存由宿主负责。

## 能力
- 原生拖拽排序 — 行通过系统排序手势移动。
- 可访问的移动 — moveUpLabel 和 moveDownLabel 为辅助功能操作命名。
- 调用方持久化 — onMove 决定是否接受移动，保存由调用方负责。

```swift
#if os(macOS)
import SwiftUI
import EMacKit

struct ReorderableListExample: View {
    private struct Entry: Identifiable { let id: String }
    var body: some View {
        EReorderableList(items: [Entry(id: "one"), Entry(id: "two")], reorderLabel: "Reorder", moveUpLabel: "Move up", moveDownLabel: "Move down", onMove: { _, _ in false }) { Text($0.id) }.frame(height: 160)
    }
}
#endif
```

## designkit.mac.management-list-style

Source: `foundations/apple/packages/macOS/eplayground/Fixtures/ManagementListStyleExample.swift`

# EManagementListStyle

ID: designkit.mac.management-list-style
Module: EMacKit
Platform: macOS 26.0+
Package: 5.3.0

## Purpose

Shared density and control styles for management lists.

## Capabilities
- Plain list — plain list style with the scroll background hidden.
- Compact controls — small switches and borderless buttons inside rows.
- Modifier — applied with .modifier(EManagementListStyle()) on a List.

# EManagementListStyle

ID: designkit.mac.management-list-style
Module: EMacKit
Platform: macOS 26.0+
Package: 5.3.0

## 用途

管理列表统一使用相同密度与控件样式。

## 能力
- 简洁列表 — plain 列表样式并隐藏滚动背景。
- 紧凑控件 — 行内使用小尺寸开关和无边框按钮。
- 修饰符 — 在 List 上用 .modifier(EManagementListStyle()) 应用。

```swift
#if os(macOS)
import SwiftUI
import EMacKit

struct ManagementListStyleExample: View {
    var body: some View {
        List { ESettingsRow.toggle("Application", isOn: .constant(true)) }
            .modifier(EManagementListStyle()).frame(height: 140)
    }
}
#endif
```
