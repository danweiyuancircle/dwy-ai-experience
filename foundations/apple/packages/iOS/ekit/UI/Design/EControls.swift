#if os(iOS)
import ESharedKit
import SwiftUI

/// 原生按钮。两种忙碌来源：传 `async` 动作时由按钮代管执行状态，执行中忽略重复点击、
/// 离开界面时发出取消；多个入口共享同一状态时传 `isBusy`。任一为真都会转圈并禁用。
/// 失败反馈由动作自己处理，组件不吞错、不重试。
public struct EButton<Label: View>: View {
    private enum ButtonLabel {
        case custom(Label)
        case image(title: Text, icon: Label, iconOnly: Bool)
    }

    @Environment(\.eControlTheme) private var theme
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

    public init(
        emphasis: EButtonEmphasis = .plain,
        role: ButtonRole? = nil,
        isBusy: Bool = false,
        action: @escaping () -> Void,
        @ViewBuilder label: () -> Label
    ) {
        self.init(emphasis: emphasis, role: role, isBusy: isBusy, action: .sync(action), label: .custom(label()))
    }

    /// 异步动作由按钮代管忙碌态；动作应在内部处理失败并响应取消。
    public init(
        emphasis: EButtonEmphasis = .plain,
        role: ButtonRole? = nil,
        isBusy: Bool = false,
        action: @escaping @MainActor () async -> Void,
        @ViewBuilder label: () -> Label
    ) {
        self.init(emphasis: emphasis, role: role, isBusy: isBusy, action: .async(action), label: .custom(label()))
    }

    /// 自定义图片与标题共用同一个按钮。iconOnly 隐藏标题时仍保留辅助功能名称。
    public init(_ title: Text, iconOnly: Bool, emphasis: EButtonEmphasis = .plain,
                role: ButtonRole? = nil, isBusy: Bool = false, action: @escaping () -> Void,
                @ViewBuilder icon: () -> Label) {
        self.init(emphasis: emphasis, role: role, isBusy: isBusy, action: .sync(action),
                  label: .image(title: title, icon: icon(), iconOnly: iconOnly))
    }

    /// 自定义图片与标题共用同一个按钮。iconOnly 隐藏标题时仍保留辅助功能名称。
    public init(_ title: Text, iconOnly: Bool, emphasis: EButtonEmphasis = .plain,
                role: ButtonRole? = nil, isBusy: Bool = false, action: @escaping @MainActor () async -> Void,
                @ViewBuilder icon: () -> Label) {
        self.init(emphasis: emphasis, role: role, isBusy: isBusy, action: .async(action),
                  label: .image(title: title, icon: icon(), iconOnly: iconOnly))
    }

    public var body: some View {
        let busy = isBusy || task.isRunning
        control(busy: busy)
            .disabled(busy)
            .onDisappear { task.cancel() }
    }

    @ViewBuilder private func control(busy: Bool) -> some View {
        if case let .image(title, icon, true) = label {
            EIconSlotLayout {
                Button(role: role) { action.perform(with: task) } label: {
                    icon.modifier(ESymbolSlot())
                        .opacity(busy ? 0 : 1)
                        .frame(minWidth: theme.size.actionHeight, minHeight: theme.size.actionHeight)
                        .contentShape(Rectangle())
                        .overlay { if busy { ProgressView().accessibilityHidden(true) } }
                }
                .modifier(EActionStyle(emphasis: emphasis, role: role))
            }
            .accessibilityLabel(title)
        } else {
            Button(role: role) { action.perform(with: task) } label: {
                buttonLabel(busy: busy)
                    .modifier(EActionLabelLayout())
            }
            .modifier(EActionStyle(emphasis: emphasis, role: role))
        }
    }

    @ViewBuilder private func buttonLabel(busy: Bool) -> some View {
        switch label {
        case let .image(title, icon, _):
            SwiftUI.Label {
                title
            } icon: {
                icon
                    .opacity(busy ? 0 : 1)
                    .overlay {
                        if busy { ProgressView().controlSize(.small).accessibilityHidden(true) }
                    }
            }
        case let .custom(label):
            HStack(spacing: theme.spacing.controlGroup) {
                if busy { ProgressView().accessibilityHidden(true) }
                label
            }
        }
    }
}

/// 在系统材质计算尺寸前给文字留出横向空间，避免双字按钮变圆。纯图标走 EIconSlotLayout。
struct EActionLabelLayout: ViewModifier {
    @Environment(\.eControlTheme) private var theme
    @Environment(\.eControlPlacement) private var placement
    @Environment(\.eActionGroupExpandsButtons) private var expands

    func body(content: Content) -> some View {
        content
            .frame(minWidth: placement == .navigation ? nil : 80,
                   maxWidth: expands ? .infinity : nil, minHeight: theme.size.actionHeight)
            .font(theme.typography.body)
    }
}

struct EActionButtonStyle: ButtonStyle {
    @Environment(\.eControlTheme) private var theme
    @Environment(\.isEnabled) private var enabled
    @Environment(\.eActionIsSelected) private var selected
    let tint: Color
    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: theme.radius.card)
        configuration.label
            .contentShape(shape)
            .background(tint.opacity(enabled && configuration.isPressed ? 0.20 : (selected ? 0.12 : 0)), in: shape)
            .opacity(enabled ? 1 : 0.45)
    }
}

struct EActionStyle: ViewModifier {
    @Environment(\.eActionIsSelected) private var selected
    @Environment(\.eControlTheme) private var theme
    @Environment(\.eControlPlacement) private var placement
    @Environment(\.colorScheme) private var scheme
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    let emphasis: EButtonEmphasis
    let role: ButtonRole?

    /// 系统栏自行提供材质，低优先级文字操作在自动模式下保持轻量。
    @ViewBuilder func body(content button: Content) -> some View {
        if placement == .navigation {
            button
        } else if emphasis == .plain {
            button.buttonStyle(.borderless).tint(tint)
                .background(selected ? tint.opacity(0.12) : .clear, in: .rect(cornerRadius: theme.radius.field))
        } else if placement.usesGlass(for: emphasis), !reduceTransparency {
            if emphasis == .primary {
                button.buttonStyle(.glassProminent).tint(tint)
            } else {
                button.buttonStyle(.glass).tint(role == .destructive ? theme.colors.danger : nil)
            }
        } else if emphasis == .primary {
            if role == .destructive {
                button.buttonStyle(.borderedProminent).tint(theme.colors.danger)
            } else {
                button.buttonStyle(.borderedProminent)
                    .tint(tint)
                    .foregroundStyle(theme.accentPair(scheme: scheme, contrast: contrast).foreground)
            }
        } else {
            button.tint(role == .destructive ? theme.colors.danger : tint)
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
        emphasis: EButtonEmphasis = .plain,
        role: ButtonRole? = nil,
        isBusy: Bool = false,
        action: @escaping () -> Void
    ) {
        self.init(emphasis: emphasis, role: role, isBusy: isBusy, action: .sync(action), label: .custom(Text(title)))
    }

    /// 异步文字按钮。
    init(
        _ title: LocalizedStringResource,
        emphasis: EButtonEmphasis = .plain,
        role: ButtonRole? = nil,
        isBusy: Bool = false,
        action: @escaping @MainActor () async -> Void
    ) {
        self.init(emphasis: emphasis, role: role, isBusy: isBusy, action: .async(action), label: .custom(Text(title)))
    }
}

// 以实际高度确定正方形命中范围，跟随动态字号和主题。
private struct EIconSlotLayout: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let side = subviews[0].sizeThatFits(.unspecified).height
        return CGSize(width: side, height: side)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews[0].place(at: CGPoint(x: bounds.midX, y: bounds.midY), anchor: .center,
                          proposal: ProposedViewSize(bounds.size))
    }
}

/// Lucide SVG 的尺寸来自当前主题，前景色继承所在控件的语义。
public struct EIcon: View {
    private let systemName: String

    /// systemName 传 Lucide 的短横线名称。单独传达信息的图标应由调用方提供本地化的辅助功能名称。
    public init(systemName: String) { self.systemName = systemName }

    public var body: some View {
        Image(lucide: systemName)
            .resizable()
            .modifier(ESymbolSlot())
    }
}

private struct ESymbolSlot: ViewModifier {
    @Environment(\.eControlTheme) private var theme
    @ScaledMetric(relativeTo: .body) private var scale: CGFloat = 1

    func body(content: Content) -> some View {
        let side = theme.size.iconGlyph * scale
        content
            .font(.system(size: side, weight: theme.typography.iconWeight))
            .scaledToFit()
            .frame(width: side, height: side)
    }
}

public extension EButton where Label == EIcon {
    /// 默认显示图标和文字。iconOnly 保留本地化名称，忙碌时进度占用原图标位置。
    init(_ title: LocalizedStringResource, systemImage: String, iconOnly: Bool = false, emphasis: EButtonEmphasis = .plain,
         role: ButtonRole? = nil, isBusy: Bool = false, action: @escaping () -> Void) {
        self.init(emphasis: emphasis, role: role, isBusy: isBusy, action: .sync(action),
                  label: .image(title: Text(title), icon: EIcon(systemName: systemImage), iconOnly: iconOnly))
    }

    /// 异步按钮与同步按钮共用图标布局，执行期间禁止重复点击。
    init(_ title: LocalizedStringResource, systemImage: String, iconOnly: Bool = false, emphasis: EButtonEmphasis = .plain,
         role: ButtonRole? = nil, isBusy: Bool = false, action: @escaping @MainActor () async -> Void) {
        self.init(emphasis: emphasis, role: role, isBusy: isBusy, action: .async(action),
                  label: .image(title: Text(title), icon: EIcon(systemName: systemImage), iconOnly: iconOnly))
    }
}

/// 原生图文菜单项。默认继承宿主强调色，危险操作使用主题危险色。
public struct EMenuItem: View {
    @Environment(\.eControlTheme) private var theme
    private let title: Text
    private let systemImage: String
    private let role: ButtonRole?
    private let tone: EStatusTone?
    private let action: () -> Void

    /// tone 用于额外的状态提示，省略时沿用菜单样式。危险角色优先于状态色。
    public init(_ title: Text, systemImage: String, role: ButtonRole? = nil,
                tone: EStatusTone? = nil, action: @escaping () -> Void) {
        self.title = title
        self.systemImage = systemImage
        self.role = role
        self.tone = tone
        self.action = action
    }

    public var body: some View {
        let item = Button(role: role, action: action) {
            Label { title } icon: { Image(lucide: systemImage) }
        }
        if let color = tint(in: theme) {
            item.foregroundStyle(color).tint(color)
        } else {
            item
        }
    }

    func tint(in theme: EControlTheme) -> Color? {
        if role == .destructive { return theme.colors.danger }
        guard let tone, tone != .neutral else { return nil }
        return tone.color(in: theme)
    }
}

/// 动作菜单保留原生菜单项角色、分组和禁用语义。自定义触发器沿用宿主样式，label 内不要嵌套 Button。
public struct EMenu<Label: View, Content: View>: View {
    @Environment(\.eControlTheme) private var theme
    private let label: Label
    private let content: Content
    private var iconTitle: Text?

    public init(@ViewBuilder content: () -> Content, @ViewBuilder label: () -> Label) {
        self.content = content()
        self.label = label()
    }

    @ViewBuilder public var body: some View {
        if let iconTitle {
            EIconSlotLayout {
                Menu { content } label: {
                    SwiftUI.Label { iconTitle } icon: { label }
                        .labelStyle(.iconOnly)
                        .frame(minWidth: theme.size.iconHit, minHeight: theme.size.actionHeight)
                }
                .modifier(EActionStyle(emphasis: .plain, role: nil))
            }
        } else {
            Menu { content } label: {
                Group {
                    // 自定义布局（包括透明点击层）自行决定指示器的位置。
                    if Label.self == Text.self {
                        menuValueLabel(label, spacing: theme.spacing.fieldLabel)
                    } else {
                        label
                    }
                }
                .font(theme.typography.body).frame(minHeight: theme.size.actionHeight)
            }
            .menuIndicator(.hidden)
            .modifier(EActionStyle(emphasis: .plain, role: nil))
        }
    }
}

private func menuValueLabel(_ value: some View, spacing: CGFloat) -> some View {
    HStack(spacing: spacing) {
        value
        Image(lucide: "chevron-down").imageScale(.small).accessibilityHidden(true)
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
            case .menu:
                LabeledContent {
                    Group(subviews: content) { options in
                        EMenu {
                            picker.pickerStyle(.inline).labelsHidden()
                        } label: {
                            menuValueLabel(options.first { $0.containerValues.hasTag(selection) }, spacing: theme.spacing.fieldLabel)
                        }
                    }
                } label: { label.foregroundStyle(theme.colors.primary) }
            case .segmented: picker.pickerStyle(.segmented)
            }
        }
        .frame(minHeight: theme.size.action)
    }

    private var picker: some View { Picker(selection: $selection) { content } label: { label.foregroundStyle(theme.colors.primary) } }
}

/// 布尔选择使用原生 Toggle，绑定只负责传递状态，提交由宿主管理。
public struct EToggle<Label: View>: View {
    @Binding private var isOn: Bool
    private let label: Label
    @Environment(\.eControlTheme) private var theme
    @Environment(\.colorScheme) private var scheme
    @Environment(\.colorSchemeContrast) private var contrast

    /// 自定义标签仍需有可访问名称。
    public init(isOn: Binding<Bool>, @ViewBuilder label: () -> Label) {
        _isOn = isOn
        self.label = label()
    }

    /// 本地化标题直接用作辅助功能名称。
    public init(_ title: LocalizedStringResource, isOn: Binding<Bool>) where Label == Text {
        self.init(Text(title), isOn: isOn)
    }

    /// 使用已经解析的标题。
    public init(_ title: Text, isOn: Binding<Bool>) where Label == Text {
        self.init(isOn: isOn) { title }
    }

    public var body: some View {
        Toggle(isOn: $isOn) { label.foregroundStyle(theme.colors.primary) }
            .toggleStyle(.switch)
            .tint(theme.accentPair(scheme: scheme, contrast: contrast).accent)
            .frame(minHeight: theme.size.row)
    }
}
#endif
