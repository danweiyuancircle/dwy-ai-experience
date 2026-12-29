#if os(macOS)
import ESharedKit
import SwiftUI

/// Lucide 图标沿用当前场景的主题尺寸；独立传达含义时由调用方提供本地化辅助功能名称。
public struct EIcon: View {
    @Environment(\.eControlTheme) private var theme
    @Environment(\.eControlPlacement) private var placement
    /// 原生菜单和第三方参数需要具体 Image 时使用。
    public let native: Image

    /// name 必须是已收录的 Lucide 短横线名称。
    public init(_ name: String) {
        native = Image(lucide: name)
    }

    public var body: some View {
        let side = placement == .toolbar ? theme.toolbarGlyph : theme.iconGlyph
        native.resizable().scaledToFit()
            .fontWeight(theme.iconWeight)
            .frame(width: side, height: side)
    }
}

/// 资源图片与解码后的用户内容保留原生尺寸及渲染模式。
public struct EImage: View {
    /// 供需要 SwiftUI.Image 的原生接口使用。
    public let native: Image

    /// 加载指定资源包中的图片。
    public init(_ name: String, bundle: Bundle? = nil) {
        native = Image(name, bundle: bundle)
    }

    public var body: some View { native }

    /// 解码后的应用图标、二维码和预览图保留原生比例。
    public init(nsImage: NSImage) {
        native = Image(nsImage: nsImage)
    }

    /// 仅用于 Apple 登录品牌标志。普通功能图标必须使用 Lucide。
    public static var appleSignInLogo: Image { Image(systemName: "apple.logo") }

    /// 原生菜单使用图片自身尺寸。未指定颜色或对比度不足时由系统随外观、高亮和禁用状态着色。
    public static func menuIcon(_ name: String, tint: Color?, size: CGFloat) -> Image {
        let image = menuTemplate(name, size: size)
        guard let tint, ESemanticColors.supportsMenuTint(tint) else {
            return Image(nsImage: image).renderingMode(.template)
        }
        let colored = NSImage(size: image.size, flipped: false) { rect in
            image.draw(in: rect)
            NSColor(tint).setFill()
            rect.fill(using: .sourceIn)
            return true
        }
        return Image(nsImage: colored).renderingMode(.original)
    }

    static func menuTemplate(_ name: String, size: CGFloat) -> NSImage {
        // Bundle 按名称共享图片，修改原图会改变其他菜单和工具栏的尺寸。
        let image = NSImage.lucide(name).copy() as! NSImage
        image.size = NSSize(width: size, height: size)
        image.isTemplate = true
        return image
    }
}

/// 内容区文字和图文操作使用统一主题，工具栏沿用原生样式。内容区和弹窗标题栏的普通纯图标按钮使用主题的悬停和按下背景。
///
/// 两种忙碌来源：传 `async` 动作时由按钮代管执行状态，执行中忽略重复点击、离开界面时发出取消；
/// 多个入口共享同一状态时传 `isBusy`。两者任一为真都会转圈并禁用。失败反馈由动作自己处理。
public struct EButton<Label: View>: View {
    private enum ButtonLabel {
        case custom(Label)
        case image(title: Text, icon: Label, iconOnly: Bool)
    }

    @Environment(\.eControlTheme) private var theme
    @Environment(\.eControlPlacement) private var placement
    @State private var task = EActionTask()
    private let emphasis: EButtonEmphasis
    private let role: ButtonRole?
    private let isBusy: Bool
    private let action: EControlAction
    private let label: ButtonLabel

    private init(emphasis: EButtonEmphasis, role: ButtonRole?, isBusy: Bool, action: EControlAction, label: ButtonLabel) {
        self.emphasis = emphasis
        self.role = role
        self.isBusy = isBusy
        self.action = action
        self.label = label
    }

    /// 自定义标签可放 Lucide SVG、资源图片或进度文案；图标独占时须提供可访问名称。
    public init(
        emphasis: EButtonEmphasis = .secondary,
        role: ButtonRole? = nil,
        isBusy: Bool = false,
        action: @escaping () -> Void,
        @ViewBuilder label: () -> Label
    ) {
        self.init(emphasis: emphasis, role: role, isBusy: isBusy, action: .sync(action), label: .custom(label()))
    }

    /// 异步动作由按钮代管忙碌态；动作应在内部处理失败并响应取消。
    public init(
        emphasis: EButtonEmphasis = .secondary,
        role: ButtonRole? = nil,
        isBusy: Bool = false,
        action: @escaping @MainActor () async -> Void,
        @ViewBuilder label: () -> Label
    ) {
        self.init(emphasis: emphasis, role: role, isBusy: isBusy, action: .async(action), label: .custom(label()))
    }

    /// 文字按钮；title 由调用方本地化，组件不绑定应用的本地化单例。
    public init(
        _ title: LocalizedStringResource,
        emphasis: EButtonEmphasis = .secondary,
        role: ButtonRole? = nil,
        isBusy: Bool = false,
        action: @escaping () -> Void
    ) where Label == Text {
        self.init(emphasis: emphasis, role: role, isBusy: isBusy, action: .sync(action), label: .custom(Text(title)))
    }

    /// 异步文字按钮。
    public init(
        _ title: LocalizedStringResource,
        emphasis: EButtonEmphasis = .secondary,
        role: ButtonRole? = nil,
        isBusy: Bool = false,
        action: @escaping @MainActor () async -> Void
    ) where Label == Text {
        self.init(emphasis: emphasis, role: role, isBusy: isBusy, action: .async(action), label: .custom(Text(title)))
    }

    /// 自定义图片与标题共用同一个按钮。iconOnly 隐藏标题时仍保留辅助功能名称。
    public init(_ title: Text, iconOnly: Bool, emphasis: EButtonEmphasis = .secondary,
                role: ButtonRole? = nil, isBusy: Bool = false, action: @escaping () -> Void,
                @ViewBuilder icon: () -> Label) {
        self.init(emphasis: emphasis, role: role, isBusy: isBusy, action: .sync(action),
                  label: .image(title: title, icon: icon(), iconOnly: iconOnly))
    }

    /// 自定义图片与标题共用同一个按钮。iconOnly 隐藏标题时仍保留辅助功能名称。
    public init(_ title: Text, iconOnly: Bool, emphasis: EButtonEmphasis = .secondary,
                role: ButtonRole? = nil, isBusy: Bool = false, action: @escaping @MainActor () async -> Void,
                @ViewBuilder icon: () -> Label) {
        self.init(emphasis: emphasis, role: role, isBusy: isBusy, action: .async(action),
                  label: .image(title: title, icon: icon(), iconOnly: iconOnly))
    }

    public var body: some View {
        let busy = isBusy || task.isRunning
        control(busy: busy)
            .modifier(EActionSelection(radius: theme.fieldRadius))
            .tint(tint)
            .disabled(busy)
            .onDisappear { task.cancel() }
    }

    @ViewBuilder private func control(busy: Bool) -> some View {
        if case let .image(title, icon, true) = label {
            let side = placement == .content ? theme.iconSide : theme.chromeIconSide
            let glyph = placement == .toolbar ? theme.toolbarGlyph : theme.iconGlyph
            Button(role: role) { action.perform(with: task) } label: {
                icon.font(theme.symbolFont(for: placement))
                    .scaledToFit()
                    .frame(width: glyph, height: glyph)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .contentShape(Rectangle())
                    .opacity(busy ? 0 : 1)
                    .overlay { if busy { busyIndicator } }
            }
            .modifier(EButtonChrome(emphasis: emphasis, iconOnly: true))
            .buttonSizing(.flexible)
            .frame(width: side, height: side)
            .accessibilityLabel(title)
            .help(title)
        } else {
            Button(role: role) { action.perform(with: task) } label: {
                if placement == .contentToolbar && emphasis == .secondary {
                    buttonLabel(busy: busy)
                        .padding(.horizontal, theme.spacing.controlGroup)
                        .frame(minHeight: theme.actionHeight)
                        .contentShape(Rectangle())
                } else {
                    buttonLabel(busy: busy)
                }
            }
            .font(theme.typography.body)
            .modifier(EButtonChrome(emphasis: emphasis))
        }
    }

    @ViewBuilder private func buttonLabel(busy: Bool) -> some View {
        switch label {
        case let .image(title, icon, _):
            HStack(spacing: theme.spacing.fieldLabel) {
                icon
                    .opacity(busy ? 0 : 1)
                    .overlay {
                        if busy { busyIndicator }
                    }
                title
            }
        case let .custom(label):
            HStack(spacing: theme.spacing.fieldLabel) {
                if busy { busyIndicator }
                label
            }
        }
    }

    private var busyIndicator: some View {
        ProgressView().controlSize(.small).accessibilityHidden(true)
    }

    private var tint: Color? {
        if role == .destructive { return theme.colors.danger }
        if placement == .contentToolbar && emphasis == .secondary { return theme.colors.text }
        // 只有主操作染品牌色。普通按钮保持系统灰，浮动次要玻璃也不染色。
        return emphasis == .primary && placement != .floating ? theme.accent : nil
    }
}

struct EActionSelection: ViewModifier {
    @Environment(\.eActionIsSelected) private var selected
    @Environment(\.eControlTheme) private var theme
    let radius: CGFloat

    func body(content: Content) -> some View {
        content.background {
            if selected {
                RoundedRectangle(cornerRadius: radius, style: .continuous).fill(theme.accent.opacity(0.14))
            }
        }
    }
}

public extension EButton where Label == EIcon {
    /// 默认显示图标和文字。iconOnly 保留本地化名称，忙碌时进度占用原图标位置。
    init(_ title: LocalizedStringResource, systemImage: String, iconOnly: Bool = false, emphasis: EButtonEmphasis = .secondary,
         role: ButtonRole? = nil, isBusy: Bool = false, action: @escaping () -> Void) {
        self.init(emphasis: emphasis, role: role, isBusy: isBusy, action: .sync(action),
                  label: .image(title: Text(title), icon: EIcon(systemImage), iconOnly: iconOnly))
    }

    /// 异步按钮与同步按钮共用图标布局，执行期间禁止重复点击。
    init(_ title: LocalizedStringResource, systemImage: String, iconOnly: Bool = false, emphasis: EButtonEmphasis = .secondary,
         role: ButtonRole? = nil, isBusy: Bool = false, action: @escaping @MainActor () async -> Void) {
        self.init(emphasis: emphasis, role: role, isBusy: isBusy, action: .async(action),
                  label: .image(title: Text(title), icon: EIcon(systemImage), iconOnly: iconOnly))
    }
}

/// macOS 弹窗关闭入口。标题由宿主本地化，Esc 与点击执行同一关闭动作。
public struct ESheetCloseButton: View {
    private let title: Text
    private let action: () -> Void

    public init(_ title: Text, action: @escaping () -> Void) {
        self.title = title
        self.action = action
    }

    public var body: some View {
        EButton(title, iconOnly: true, role: .cancel, action: action) {
            EIcon("x")
        }
        .keyboardShortcut(.cancelAction)
    }
}

private struct EContentButtonStyle: ButtonStyle {
    @Environment(\.eControlTheme) private var theme
    @Environment(\.isEnabled) private var enabled
    @Environment(\.colorSchemeContrast) private var contrast
    let emphasis: EButtonEmphasis

    func makeBody(configuration: Configuration) -> some View {
        let primary = emphasis == .primary
        let text = configuration.role == .destructive ? theme.colors.danger : theme.colors.text
        let shape = RoundedRectangle(cornerRadius: theme.fieldRadius, style: .continuous)
        return configuration.label
            .fontWeight(.semibold)
            .padding(.horizontal, theme.spacing.group)
            .frame(minHeight: theme.actionHeight)
            .foregroundStyle(primary ? theme.colors.onAccent : text)
            .background(primary ? theme.accent : theme.colors.actionSurface, in: shape)
            .overlay { if contrast == .increased { shape.strokeBorder(theme.colors.border, lineWidth: theme.borderWidth) } }
            .contentShape(Rectangle())
            .opacity(enabled ? (configuration.isPressed ? 0.7 : 1) : 0.45)
    }
}

private struct EContentIconButtonStyle: ButtonStyle {
    @Environment(\.eControlTheme) private var theme
    @Environment(\.isEnabled) private var enabled
    @Environment(\.isFocused) private var focused
    @Environment(\.eActionIsSelected) private var selected
    @State private var hovering = false

    func makeBody(configuration: Configuration) -> some View {
        let feedback = theme.colors.buttonFeedback(hovering: hovering, focused: focused, pressed: configuration.isPressed)
        return configuration.label
            .foregroundColor(configuration.role == .destructive ? theme.colors.danger : nil)
            .background(enabled && !selected ? feedback : .clear, in: RoundedRectangle(cornerRadius: theme.fieldRadius, style: .continuous))
            .onHover { hovering = $0 }
            .opacity(enabled ? 1 : 0.5)
    }
}

struct EButtonChrome: ViewModifier {
    @Environment(\.controlSize) private var controlSize
    @Environment(\.eControlPlacement) private var placement
    @Environment(\.eControlTheme) private var theme
    let emphasis: EButtonEmphasis
    var iconOnly = false

    @ViewBuilder
    func body(content: Content) -> some View {
        if placement == .content {
            styled(content)
                .buttonBorderShape(.roundedRectangle(radius: theme.fieldRadius))
                .controlSize(theme.actionControlSize ?? controlSize)
        } else {
            styled(content)
        }
    }

    @ViewBuilder private func styled(_ content: Content) -> some View {
        switch (placement, emphasis) {
        case (.contentToolbar, .secondary): content.buttonStyle(.borderless)
        case (.content, .secondary) where iconOnly:
            content.buttonStyle(EContentIconButtonStyle())
        case (.toolbar, .secondary) where iconOnly:
            content.buttonStyle(.plain)
        case (.floating, .primary): content.buttonStyle(.glassProminent)
        case (.floating, .secondary): content.buttonStyle(.glass)
        case (.content, .primary) where iconOnly: content.buttonStyle(.borderedProminent)
        case (.content, _): content.buttonStyle(EContentButtonStyle(emphasis: emphasis))
        case (.toolbar, .primary), (.contentToolbar, .primary): content.buttonStyle(.borderedProminent)
        case (.toolbar, .secondary): content
        }
    }
}

/// 同一操作区域；浮动场景共享玻璃采样，内容区和工具栏不额外生成玻璃背景。
public struct EActionGroup<Content: View>: View {
    @Environment(\.eControlPlacement) private var placement
    @Environment(\.eControlTheme) private var theme
    private let spacing: CGFloat?
    private let content: Content

    /// spacing 同时控制布局间距与玻璃容器的邻近阈值；不要用此容器包裹整页内容。
    public init(spacing: CGFloat, @ViewBuilder content: () -> Content) {
        self.spacing = spacing
        self.content = content()
    }

    /// 未指定间距时跟随当前主题的 controlGroup。
    public init(@ViewBuilder content: () -> Content) {
        self.spacing = nil
        self.content = content()
    }

    public var body: some View {
        let spacing = spacing ?? theme.spacing.controlGroup
        if placement == .floating {
            GlassEffectContainer(spacing: spacing) { HStack(spacing: spacing) { content } }
        } else {
            HStack(spacing: spacing) { content }
        }
    }
}
#endif
