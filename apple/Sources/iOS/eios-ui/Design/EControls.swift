#if os(iOS)
import ESharedCore
import EDesignCore
import SwiftUI

/// 操作的重要性与危险角色分开，危险操作仍传原生 ButtonRole。
public enum EButtonEmphasis: Sendable {
    case primary
    case secondary
    case tertiary
}

/// 原生按钮。两种忙碌来源：传 `async` 动作时由按钮代管执行状态，执行中忽略重复点击、
/// 离开界面时发出取消；多个入口共享同一状态时传 `isBusy`。任一为真都会转圈并禁用。
/// 失败反馈由动作自己处理，组件不吞错、不重试。
public struct EButton<Label: View>: View {
    private enum ButtonLabel {
        case custom(Label)
        case systemImage(title: Text, name: String)
    }

    @Environment(\.eActionGroupExpandsButtons) private var expands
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

    public var body: some View {
        let busy = isBusy || task.isRunning
        Button(role: role) { action.perform(with: task) } label: {
            buttonLabel(busy: busy)
                .frame(maxWidth: expands ? .infinity : nil)
                .frame(minHeight: theme.size.actionHeight)
                .font(theme.typography.body)
        }
        .modifier(EActionStyle(emphasis: emphasis, role: role))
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

struct EActionStyle: ViewModifier {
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
        } else if #available(iOS 26, *), placement.usesGlass(for: emphasis), !reduceTransparency {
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
        emphasis: EButtonEmphasis = .secondary,
        role: ButtonRole? = nil,
        isBusy: Bool = false,
        action: @escaping () -> Void
    ) {
        self.init(emphasis: emphasis, role: role, isBusy: isBusy, action: .sync(action), label: .custom(Text(title)))
    }

    /// 异步文字按钮。
    init(
        _ title: LocalizedStringResource,
        emphasis: EButtonEmphasis = .secondary,
        role: ButtonRole? = nil,
        isBusy: Bool = false,
        action: @escaping @MainActor () async -> Void
    ) {
        self.init(emphasis: emphasis, role: role, isBusy: isBusy, action: .async(action), label: .custom(Text(title)))
    }
}

// 原生圆形玻璃仍会为文字按钮预留水平边距，用同行操作的实际高度作为直径。
private struct EIconButtonLayout: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let side = subviews[0].sizeThatFits(.unspecified).height
        return CGSize(width: side, height: side)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews[0].place(at: CGPoint(x: bounds.midX, y: bounds.midY), anchor: .center,
                          proposal: ProposedViewSize(bounds.size))
    }
}

/// 纯图标操作必须提供可访问名称；图片槽支持 SF Symbol 或调用方资源。
/// 忙碌规则与 EButton 相同：异步动作由组件代管，共享状态用 isBusy。
public struct EIconAction<Icon: View>: View {
    @Environment(\.eControlTheme) private var theme
    @State private var task = EActionTask()
    private let title: Text
    private let emphasis: EButtonEmphasis
    private let role: ButtonRole?
    private let isBusy: Bool
    private let action: EControlAction
    private let icon: Icon

    init(title: Text, emphasis: EButtonEmphasis, role: ButtonRole?, isBusy: Bool, action: EControlAction, icon: Icon) {
        self.title = title
        self.emphasis = emphasis
        self.role = role
        self.isBusy = isBusy
        self.action = action
        self.icon = icon
    }

    public init(
        accessibilityLabel: Text,
        emphasis: EButtonEmphasis = .tertiary,
        role: ButtonRole? = nil,
        isBusy: Bool = false,
        action: @escaping () -> Void,
        @ViewBuilder icon: () -> Icon
    ) {
        self.init(title: accessibilityLabel, emphasis: emphasis, role: role, isBusy: isBusy, action: .sync(action), icon: icon())
    }

    /// 异步图标操作，例如导航栏刷新。
    public init(
        accessibilityLabel: Text,
        emphasis: EButtonEmphasis = .tertiary,
        role: ButtonRole? = nil,
        isBusy: Bool = false,
        action: @escaping @MainActor () async -> Void,
        @ViewBuilder icon: () -> Icon
    ) {
        self.init(title: accessibilityLabel, emphasis: emphasis, role: role, isBusy: isBusy, action: .async(action), icon: icon())
    }

    public var body: some View {
        let busy = isBusy || task.isRunning
        EIconButtonLayout {
            EButton(emphasis: emphasis, role: role, action: { action.perform(with: task) }) {
                icon.modifier(ESymbolSlot())
                    .opacity(busy ? 0 : 1)
                    .frame(minWidth: theme.size.actionHeight)
                    .overlay {
                        if busy { ProgressView().accessibilityHidden(true) }
                    }
            }
            .buttonBorderShape(.circle)
        }
        .disabled(busy)
        .accessibilityLabel(title)
        .onDisappear { task.cancel() }
    }
}

/// SF Symbol 的尺寸和字重来自当前主题，前景色继承所在控件的语义。
public struct EIcon: View {
    private let systemName: String

    /// 单独传达信息的图标应由调用方提供本地化的辅助功能名称。
    public init(systemName: String) { self.systemName = systemName }

    public var body: some View {
        Image(systemName: systemName)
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

public extension EIconAction where Icon == Image {
    /// 系统图标操作；title 是 VoiceOver 名称，默认与同行的普通按钮同级。
    init(_ title: LocalizedStringResource, systemImage: String, emphasis: EButtonEmphasis = .secondary,
         role: ButtonRole? = nil, isBusy: Bool = false, action: @escaping () -> Void) {
        self.init(title: Text(title), emphasis: emphasis, role: role, isBusy: isBusy, action: .sync(action),
                  icon: Image(systemName: systemImage).resizable())
    }

    /// 异步系统图标操作。
    init(_ title: LocalizedStringResource, systemImage: String, emphasis: EButtonEmphasis = .secondary,
         role: ButtonRole? = nil, isBusy: Bool = false, action: @escaping @MainActor () async -> Void) {
        self.init(title: Text(title), emphasis: emphasis, role: role, isBusy: isBusy, action: .async(action),
                  icon: Image(systemName: systemImage).resizable())
    }
}

public extension EButton where Label == SwiftUI.Label<Text, EIcon> {
    /// 保留系统 Label 语义，忙碌时进度指示占用原图标位置。
    init(_ title: LocalizedStringResource, systemImage: String, emphasis: EButtonEmphasis = .secondary,
         role: ButtonRole? = nil, isBusy: Bool = false, action: @escaping () -> Void) {
        self.init(emphasis: emphasis, role: role, isBusy: isBusy, action: .sync(action),
                  label: .systemImage(title: Text(title), name: systemImage))
    }

    /// 异步图文按钮。
    init(_ title: LocalizedStringResource, systemImage: String, emphasis: EButtonEmphasis = .secondary,
         role: ButtonRole? = nil, isBusy: Bool = false, action: @escaping @MainActor () async -> Void) {
        self.init(emphasis: emphasis, role: role, isBusy: isBusy, action: .async(action),
                  label: .systemImage(title: Text(title), name: systemImage))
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
            Label { title } icon: { Image(systemName: systemImage) }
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
    private var usesStandardTrigger = false

    public init(@ViewBuilder content: () -> Content, @ViewBuilder label: () -> Label) {
        self.content = content()
        self.label = label()
    }

    @ViewBuilder public var body: some View {
        if let iconTitle {
            EIconButtonLayout {
                Menu { content } label: {
                    SwiftUI.Label { iconTitle } icon: { label }
                        .labelStyle(.iconOnly)
                        .frame(minWidth: theme.size.iconHit, minHeight: theme.size.actionHeight)
                }
                .modifier(EActionStyle(emphasis: .secondary, role: nil))
                .buttonBorderShape(.circle)
            }
        } else if usesStandardTrigger {
            Menu { content } label: {
                label.font(theme.typography.body).frame(minHeight: theme.size.actionHeight)
            }
            .modifier(EActionStyle(emphasis: .secondary, role: nil))
        } else {
            Menu { content } label: { label }
        }
    }
}

public extension EMenu where Label == Text {
    /// 文本触发器，菜单项和选择行为由原生 Menu 提供。
    init(_ title: LocalizedStringResource, @ViewBuilder content: () -> Content) {
        self.init(content: content) { Text(title) }
        usesStandardTrigger = true
    }
}

public extension EMenu where Label == EIcon {
    /// 纯图标触发器保留本地化菜单名称，并与同行操作共用触控规格。
    init(_ title: LocalizedStringResource, systemImage: String, @ViewBuilder content: () -> Content) {
        self.init(content: content) { EIcon(systemName: systemImage) }
        iconTitle = Text(title)
        usesStandardTrigger = true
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
