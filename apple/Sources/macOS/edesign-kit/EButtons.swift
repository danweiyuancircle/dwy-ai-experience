#if os(macOS)
import SwiftUI

/// 操作层级；危险语义单独通过原生 ButtonRole 提供。
public enum EButtonEmphasis: Sendable {
    case primary
    case secondary
    case plain
}

/// 系统符号沿用当前场景的主题字体；独立传达含义时由调用方提供本地化辅助功能名称。
public struct EIcon: View {
    @Environment(\.eControlTheme) private var theme
    @Environment(\.eControlPlacement) private var placement
    private let systemName: String

    public init(systemName: String) { self.systemName = systemName }

    public var body: some View {
        Image(systemName: systemName)
            .font(theme.symbolFont(for: placement))
    }
}

/// 通用 Mac 操作按钮。业务方负责动作和状态；原生 Button 保留键盘、角色及辅助功能行为。
public struct EButton<Label: View>: View {
    @Environment(\.eControlTheme) private var theme
    @Environment(\.eControlPlacement) private var placement
    private let emphasis: EButtonEmphasis
    private let role: ButtonRole?
    private let isBusy: Bool
    private let action: () -> Void
    private let label: Label

    /// 自定义标签可放 SF Symbol、资源图片或进度文案；图标独占时须提供可访问名称。
    public init(
        emphasis: EButtonEmphasis = .secondary,
        role: ButtonRole? = nil,
        isBusy: Bool = false,
        action: @escaping () -> Void,
        @ViewBuilder label: () -> Label
    ) {
        self.emphasis = emphasis
        self.role = role
        self.isBusy = isBusy
        self.action = action
        self.label = label()
    }

    /// 文字按钮；title 由调用方本地化，组件不绑定应用的本地化单例。
    public init(
        _ title: LocalizedStringResource,
        emphasis: EButtonEmphasis = .secondary,
        role: ButtonRole? = nil,
        isBusy: Bool = false,
        action: @escaping () -> Void
    ) where Label == Text {
        self.init(emphasis: emphasis, role: role, isBusy: isBusy, action: action) { Text(title) }
    }

    public var body: some View {
        Button(role: role, action: action) {
            HStack(spacing: theme.spacing.fieldLabel) {
                if isBusy { ProgressView().controlSize(.small).accessibilityHidden(true) }
                label
            }
            .font(theme.typography.body)
        }
        .modifier(EButtonChrome(emphasis: emphasis))
        .tint(tint)
        .disabled(isBusy)
    }

    private var tint: Color? {
        if role == .destructive { return theme.colors.danger }
        // 次要玻璃不染品牌色，避免调用方语义图标色落在饱和底色上。
        return placement == .floating && emphasis == .secondary ? nil : theme.accent
    }
}

public extension EButton where Label == SwiftUI.Label<Text, EIcon> {
    /// 图文操作使用系统 Label 保留图标与标题的关系。
    init(_ title: LocalizedStringResource, systemImage: String, emphasis: EButtonEmphasis = .secondary,
         role: ButtonRole? = nil, isBusy: Bool = false, action: @escaping () -> Void) {
        self.init(emphasis: emphasis, role: role, isBusy: isBusy, action: action) {
            SwiftUI.Label { Text(title) } icon: { EIcon(systemName: systemImage) }
        }
    }
}

/// 图标操作按钮。title 同时用于 VoiceOver 与 help，图片内容通过 label 提供。
public struct EIconAction<Icon: View>: View {
    @Environment(\.eControlTheme) private var theme
    @Environment(\.eControlPlacement) private var placement
    private let title: Text
    private let role: ButtonRole?
    private let isBusy: Bool
    private let action: () -> Void
    private let icon: Icon

    /// 用自定义图片作为按钮内容；资源加载由应用负责，不把应用资源名写入公共库。
    public init(
        _ title: LocalizedStringResource,
        role: ButtonRole? = nil,
        isBusy: Bool = false,
        action: @escaping () -> Void,
        @ViewBuilder icon: () -> Icon
    ) {
        self.init(Text(title), role: role, isBusy: isBusy, action: action, icon: icon)
    }

    /// 已本地化或原文名称用 Text 显式传入，不丢失 bundle 与 verbatim 语义。
    public init(
        _ title: Text,
        role: ButtonRole? = nil,
        isBusy: Bool = false,
        action: @escaping () -> Void,
        @ViewBuilder icon: () -> Icon
    ) {
        self.title = title
        self.role = role
        self.isBusy = isBusy
        self.action = action
        self.icon = icon()
    }

    /// 使用系统 SF Symbol；title 必须是有意义的本地化操作名称。
    public init(
        _ title: LocalizedStringResource,
        systemImage: String,
        role: ButtonRole? = nil,
        isBusy: Bool = false,
        action: @escaping () -> Void
    ) where Icon == Image {
        self.init(title, role: role, isBusy: isBusy, action: action) { Image(systemName: systemImage) }
    }

    public var body: some View {
        let chromeSide = placement == .content ? nil : theme.chromeIconSide
        EButton(role: role, action: action) {
            icon.font(theme.symbolFont(for: placement))
                .frame(minWidth: chromeSide, minHeight: chromeSide)
                .contentShape(Circle())
                .opacity(isBusy ? 0 : 1)
                .overlay {
                    if isBusy { ProgressView().controlSize(.small).accessibilityHidden(true) }
                }
        }
        .buttonBorderShape(.circle)
        .disabled(isBusy)
        .frame(minWidth: placement == .content ? theme.iconSide : nil,
               minHeight: placement == .content ? theme.iconSide : nil)
        .accessibilityLabel(title)
        .help(title)
    }
}

/// macOS 弹窗关闭入口。标题由宿主本地化，Esc 与点击执行同一关闭动作。
public struct ESheetCloseButton: View {
    @Environment(\.eControlTheme) private var theme
    private let title: Text
    private let action: () -> Void

    public init(_ title: Text, action: @escaping () -> Void) {
        self.title = title
        self.action = action
    }

    public var body: some View {
        Button(role: .cancel, action: action) {
            EIcon(systemName: "xmark")
                .frame(minWidth: theme.toolbarGlyph, minHeight: theme.toolbarGlyph)
        }
        .buttonStyle(.bordered)
        .buttonBorderShape(.circle)
        .controlSize(theme.sheetCloseControlSize)
        .accessibilityLabel(title)
        .help(title)
        .keyboardShortcut(.cancelAction)
    }
}

struct EButtonChrome: ViewModifier {
    @Environment(\.eControlPlacement) private var placement
    @Environment(\.eControlTheme) private var theme
    let emphasis: EButtonEmphasis

    @ViewBuilder
    func body(content: Content) -> some View {
        if placement == .content, let size = theme.actionControlSize {
            styled(content).controlSize(size)
        } else {
            styled(content)
        }
    }

    @ViewBuilder private func styled(_ content: Content) -> some View {
        switch (placement, emphasis) {
        case (_, .plain): content.buttonStyle(.borderless)
        case (.floating, .primary): content.buttonStyle(.glassProminent)
        case (.floating, .secondary): content.buttonStyle(.glass)
        case (_, .primary): content.buttonStyle(.borderedProminent)
        case (.toolbar, .secondary): content.buttonStyle(.borderless)
        case (.content, .secondary): content.buttonStyle(.bordered)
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
