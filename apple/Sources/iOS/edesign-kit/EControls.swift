#if os(iOS)
import SwiftUI

/// 操作的重要性与危险角色分开，危险操作仍传原生 ButtonRole。
public enum EButtonEmphasis: Sendable {
    case primary
    case secondary
    case tertiary
}

/// 原生按钮；busy 仅显示外部状态、禁止重复触发，不执行或吞掉业务任务。
public struct EButton<Label: View>: View {
    @Environment(\.eActionGroupExpandsButtons) private var expands
    @Environment(\.eControlTheme) private var theme
    private let emphasis: EButtonEmphasis
    private let role: ButtonRole?
    private let isBusy: Bool
    private let action: () -> Void
    private let label: Label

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

    public var body: some View {
        Button(role: role, action: action) {
            HStack(spacing: theme.spacing.controlGroup) {
                if isBusy { ProgressView().accessibilityHidden(true) }
                label
            }
            .frame(maxWidth: expands ? .infinity : nil)
            .frame(minHeight: theme.size.actionHeight)
            .font(theme.typography.body)
        }
        .modifier(EActionStyle(emphasis: emphasis, role: role))
        .disabled(isBusy)
    }
}

private struct EActionStyle: ViewModifier {
    @Environment(\.eControlTheme) private var theme
    @Environment(\.eControlPlacement) private var placement
    @Environment(\.colorScheme) private var scheme
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    let emphasis: EButtonEmphasis
    let role: ButtonRole?

    @ViewBuilder func body(content button: Content) -> some View {
        if #available(iOS 26, *), placement == .floating, !reduceTransparency {
            if emphasis == .primary {
                button.buttonStyle(.glassProminent).tint(tint)
            } else {
                button.buttonStyle(.glass).tint(tint)
            }
        } else {
            switch emphasis {
            case .primary:
                if role == .destructive {
                    button.buttonStyle(.borderedProminent).tint(theme.colors.danger)
                } else {
                    button.buttonStyle(.borderedProminent)
                        .tint(tint)
                        .foregroundStyle(theme.accentPair(scheme: scheme, contrast: contrast).foreground)
                }
            case .secondary:
                button.buttonStyle(.bordered).tint(tint)
            case .tertiary:
                button.buttonStyle(.borderless).tint(tint)
            }
        }
    }

    private var tint: Color {
        role == .destructive ? theme.colors.danger : theme.accentPair(scheme: scheme, contrast: contrast).accent
    }
}

public extension EButton where Label == Text {
    /// 资源由调用方创建，可显式携带其应用/模块 bundle。
    init(
        _ title: LocalizedStringResource,
        emphasis: EButtonEmphasis = .secondary,
        role: ButtonRole? = nil,
        isBusy: Bool = false,
        action: @escaping () -> Void
    ) {
        self.init(emphasis: emphasis, role: role, isBusy: isBusy, action: action) { Text(title) }
    }
}

/// 纯图标操作必须提供可访问名称；图片槽支持 SF Symbol 或调用方资源。
public struct EIconAction<Icon: View>: View {
    @Environment(\.eControlTheme) private var theme
    private let title: Text
    private let emphasis: EButtonEmphasis
    private let role: ButtonRole?
    private let isBusy: Bool
    private let action: () -> Void
    private let icon: Icon

    public init(
        accessibilityLabel: Text,
        emphasis: EButtonEmphasis = .tertiary,
        role: ButtonRole? = nil,
        isBusy: Bool = false,
        action: @escaping () -> Void,
        @ViewBuilder icon: () -> Icon
    ) {
        title = accessibilityLabel
        self.emphasis = emphasis
        self.role = role
        self.isBusy = isBusy
        self.action = action
        self.icon = icon()
    }

    public var body: some View {
        EButton(emphasis: emphasis, role: role, action: action) {
            icon.modifier(ESymbolTypography())
                .opacity(isBusy ? 0 : 1)
                .frame(minWidth: theme.size.iconHit)
                .overlay {
                    if isBusy { ProgressView().accessibilityHidden(true) }
                }
        }
        .disabled(isBusy)
        .accessibilityLabel(title)
    }
}

/// SF Symbol 的尺寸和字重来自当前主题，前景色继承所在控件的语义。
public struct EIcon: View {
    private let systemName: String

    /// 单独传达信息的图标应由调用方提供本地化的辅助功能名称。
    public init(systemName: String) { self.systemName = systemName }

    public var body: some View {
        Image(systemName: systemName)
            .modifier(ESymbolTypography())
    }
}

private struct ESymbolTypography: ViewModifier {
    @Environment(\.eControlTheme) private var theme
    @ScaledMetric(relativeTo: .body) private var scale: CGFloat = 1

    func body(content: Content) -> some View {
        content
            .font(.system(size: theme.size.iconGlyph * scale, weight: theme.typography.iconWeight))
    }
}

public extension EIconAction where Icon == Image {
    /// 系统图标操作；title 是 VoiceOver 名称，默认与同行的普通按钮同级。
    init(_ title: LocalizedStringResource, systemImage: String, emphasis: EButtonEmphasis = .secondary,
         role: ButtonRole? = nil, isBusy: Bool = false, action: @escaping () -> Void) {
        self.init(accessibilityLabel: Text(title), emphasis: emphasis, role: role, isBusy: isBusy, action: action) {
            Image(systemName: systemImage)
        }
    }
}

public extension EButton where Label == SwiftUI.Label<Text, EIcon> {
    /// 图文按钮保留系统 Label 语义，图标与独立图标使用同一主题。
    init(_ title: LocalizedStringResource, systemImage: String, emphasis: EButtonEmphasis = .secondary,
         role: ButtonRole? = nil, isBusy: Bool = false, action: @escaping () -> Void) {
        self.init(emphasis: emphasis, role: role, isBusy: isBusy, action: action) {
            SwiftUI.Label { Text(title) } icon: { EIcon(systemName: systemImage) }
        }
    }
}

/// 动作菜单保留原生菜单项角色、分组和禁用语义；label 内不要嵌套 Button。
public struct EMenu<Label: View, Content: View>: View {
    @Environment(\.eControlTheme) private var theme
    private let label: Label
    private let content: Content
    private var iconTitle: Text?

    public init(@ViewBuilder content: () -> Content, @ViewBuilder label: () -> Label) {
        self.content = content()
        self.label = label()
    }

    public var body: some View {
        Menu { content } label: {
            Group {
                if let iconTitle {
                    SwiftUI.Label { iconTitle } icon: { label }
                        .labelStyle(.iconOnly)
                        .frame(minWidth: theme.size.iconHit)
                } else {
                    label
                }
            }
            .font(theme.typography.body)
            .frame(minHeight: theme.size.actionHeight)
        }
        .modifier(EActionStyle(emphasis: .secondary, role: nil))
    }
}

public extension EMenu where Label == Text {
    /// 文本触发器，菜单项和选择行为由原生 Menu 提供。
    init(_ title: LocalizedStringResource, @ViewBuilder content: () -> Content) {
        self.init(content: content) { Text(title) }
    }
}

public extension EMenu where Label == EIcon {
    /// 纯图标触发器保留本地化菜单名称，并与同行操作共用触控规格。
    init(_ title: LocalizedStringResource, systemImage: String, @ViewBuilder content: () -> Content) {
        self.init(content: content) { EIcon(systemName: systemImage) }
        iconTitle = Text(title)
    }
}

/// 单选呈现独立于动作菜单。调用方为每个选项提供稳定且类型匹配的 tag。
public enum EPickerPresentation: Sendable {
    case menu
    case segmented
}

/// 不因候选增删替调用方改选值；Optional 选择须提供 nil tag 或明确未匹配说明。
public struct EPicker<Selection: Hashable, Label: View, Content: View>: View {
    @Environment(\.eControlTheme) private var theme
    @Binding private var selection: Selection
    private let presentation: EPickerPresentation
    private let label: Label
    private let content: Content

    public init(
        selection: Binding<Selection>,
        presentation: EPickerPresentation = .menu,
        @ViewBuilder content: () -> Content,
        @ViewBuilder label: () -> Label
    ) {
        _selection = selection
        self.presentation = presentation
        self.content = content()
        self.label = label()
    }

    public var body: some View {
        Group {
            switch presentation {
            case .menu: picker.pickerStyle(.menu)
            case .segmented: picker.pickerStyle(.segmented)
            }
        }
        .frame(minHeight: theme.size.action)
    }

    private var picker: some View { Picker(selection: $selection) { content } label: { label } }
}

/// iOS 原生 switch；状态回写只表达用户选择，后台提交由调用方管理。
public struct ESwitch<Label: View>: View {
    @Environment(\.eControlTheme) private var theme
    @Environment(\.colorScheme) private var scheme
    @Environment(\.colorSchemeContrast) private var contrast
    @Binding private var isOn: Bool
    private let label: Label

    public init(isOn: Binding<Bool>, @ViewBuilder label: () -> Label) {
        _isOn = isOn
        self.label = label()
    }

    public var body: some View {
        Toggle(isOn: $isOn) { label }
            .toggleStyle(.switch)
            .tint(theme.accentPair(scheme: scheme, contrast: contrast).accent)
            .frame(minHeight: theme.size.row)
    }
}

#endif
