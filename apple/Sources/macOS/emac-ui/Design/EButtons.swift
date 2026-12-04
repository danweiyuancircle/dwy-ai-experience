#if os(macOS)
import ESharedCore
import EDesignCore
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
        let side = placement == .toolbar ? theme.toolbarGlyph : theme.iconGlyph
        Image(systemName: systemName)
            .resizable()
            .scaledToFit()
            .fontWeight(theme.iconWeight)
            .frame(width: side, height: side)
    }
}

/// 通用 Mac 操作按钮。原生 Button 保留键盘、角色及辅助功能行为。
///
/// 两种忙碌来源：传 `async` 动作时由按钮代管执行状态，执行中忽略重复点击、离开界面时发出取消；
/// 多个入口共享同一状态时传 `isBusy`。两者任一为真都会转圈并禁用。失败反馈由动作自己处理。
public struct EButton<Label: View>: View {
    private enum ButtonLabel {
        case custom(Label)
        case systemImage(title: Text, name: String)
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

    /// 自定义标签可放 SF Symbol、资源图片或进度文案；图标独占时须提供可访问名称。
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

    public var body: some View {
        let busy = isBusy || task.isRunning
        Button(role: role) { action.perform(with: task) } label: {
            buttonLabel(busy: busy).font(theme.typography.body)
        }
        .modifier(EButtonChrome(emphasis: emphasis))
        .tint(tint)
        .disabled(busy)
        .onDisappear { task.cancel() }
    }

    @ViewBuilder private func buttonLabel(busy: Bool) -> some View {
        switch label {
        case let .systemImage(title, name):
            SwiftUI.Label {
                title
            } icon: {
                EIcon(systemName: name)
                    .opacity(busy ? 0 : 1)
                    .overlay {
                        if busy { busyIndicator }
                    }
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
        // 次要玻璃不染品牌色，避免调用方语义图标色落在饱和底色上。
        return placement == .floating && emphasis == .secondary ? nil : theme.accent
    }
}

public extension EButton where Label == SwiftUI.Label<Text, EIcon> {
    /// 图文操作使用系统 Label，忙碌时进度指示占用原图标位置。
    init(_ title: LocalizedStringResource, systemImage: String, emphasis: EButtonEmphasis = .secondary,
         role: ButtonRole? = nil, isBusy: Bool = false, action: @escaping () -> Void) {
        self.init(emphasis: emphasis, role: role, isBusy: isBusy, action: .sync(action),
                  label: .systemImage(title: Text(title), name: systemImage))
    }

    /// 异步图文操作。
    init(_ title: LocalizedStringResource, systemImage: String, emphasis: EButtonEmphasis = .secondary,
         role: ButtonRole? = nil, isBusy: Bool = false, action: @escaping @MainActor () async -> Void) {
        self.init(emphasis: emphasis, role: role, isBusy: isBusy, action: .async(action),
                  label: .systemImage(title: Text(title), name: systemImage))
    }
}

/// 图标操作按钮。title 同时用于 VoiceOver 与 help，图片内容通过 icon 提供。
/// 忙碌规则与 EButton 相同：异步动作由组件代管，共享状态用 isBusy。
public struct EIconAction<Icon: View>: View {
    @Environment(\.eControlTheme) private var theme
    @Environment(\.eControlPlacement) private var placement
    @State private var task = EActionTask()
    private let title: Text
    private let role: ButtonRole?
    private let isBusy: Bool
    private let action: EControlAction
    private let icon: Icon

    init(title: Text, role: ButtonRole?, isBusy: Bool, action: EControlAction, icon: Icon) {
        self.title = title
        self.role = role
        self.isBusy = isBusy
        self.action = action
        self.icon = icon
    }

    /// 用自定义图片作为按钮内容；资源加载由应用负责，不把应用资源名写入公共库。
    public init(
        _ title: LocalizedStringResource,
        role: ButtonRole? = nil,
        isBusy: Bool = false,
        action: @escaping () -> Void,
        @ViewBuilder icon: () -> Icon
    ) {
        self.init(title: Text(title), role: role, isBusy: isBusy, action: .sync(action), icon: icon())
    }

    /// 已本地化或原文名称用 Text 显式传入，不丢失 bundle 与 verbatim 语义。
    public init(
        _ title: Text,
        role: ButtonRole? = nil,
        isBusy: Bool = false,
        action: @escaping () -> Void,
        @ViewBuilder icon: () -> Icon
    ) {
        self.init(title: title, role: role, isBusy: isBusy, action: .sync(action), icon: icon())
    }

    /// 异步自定义图标操作，例如工具栏刷新。
    public init(
        _ title: Text,
        role: ButtonRole? = nil,
        isBusy: Bool = false,
        action: @escaping @MainActor () async -> Void,
        @ViewBuilder icon: () -> Icon
    ) {
        self.init(title: title, role: role, isBusy: isBusy, action: .async(action), icon: icon())
    }

    /// 使用系统 SF Symbol；title 必须是有意义的本地化操作名称。
    public init(
        _ title: LocalizedStringResource,
        systemImage: String,
        role: ButtonRole? = nil,
        isBusy: Bool = false,
        action: @escaping () -> Void
    ) where Icon == Image {
        self.init(title: Text(title), role: role, isBusy: isBusy, action: .sync(action), icon: Image(systemName: systemImage).resizable())
    }

    /// 异步 SF Symbol 操作。
    public init(
        _ title: LocalizedStringResource,
        systemImage: String,
        role: ButtonRole? = nil,
        isBusy: Bool = false,
        action: @escaping @MainActor () async -> Void
    ) where Icon == Image {
        self.init(title: Text(title), role: role, isBusy: isBusy, action: .async(action), icon: Image(systemName: systemImage).resizable())
    }

    public var body: some View {
        let busy = isBusy || task.isRunning
        let side = placement == .content ? theme.iconSide : theme.chromeIconSide
        let glyph = placement == .toolbar ? theme.toolbarGlyph : theme.iconGlyph
        EButton(role: role, action: { action.perform(with: task) }) {
            icon.font(theme.symbolFont(for: placement))
                .scaledToFit()
                .frame(width: glyph, height: glyph)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(Circle())
                .opacity(busy ? 0 : 1)
                .overlay {
                    if busy { ProgressView().controlSize(.small).accessibilityHidden(true) }
                }
        }
        .buttonBorderShape(.circle)
        .disabled(busy)
        .buttonSizing(.flexible)
        .frame(width: side, height: side)
        .background {
            if placement == .toolbar { Circle().fill(.quaternary) }
        }
        .accessibilityLabel(title)
        .help(title)
        .onDisappear { task.cancel() }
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
        EIconAction(title, role: .cancel, action: action) {
            EIcon(systemName: "xmark")
        }
        .eControlPlacement(.toolbar)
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
