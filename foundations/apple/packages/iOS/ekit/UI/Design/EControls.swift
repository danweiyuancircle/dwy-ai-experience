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
public struct EAction: View {
    @Environment(\.eControlTheme) private var theme
    private let title: Text
    private let systemImage: String?
    private let role: ButtonRole?
    private let tone: EStatusTone?
    private let action: () -> Void

    /// tone 用于额外的状态提示，省略时沿用菜单样式。危险角色优先于状态色。
    public init(_ title: Text, systemImage: String? = nil, role: ButtonRole? = nil,
                tone: EStatusTone? = nil, action: @escaping () -> Void) {
        self.title = title
        self.systemImage = systemImage
        self.role = role
        self.tone = tone
        self.action = action
    }

    /// 使用资源标题。systemImage 为 Lucide 图标名，省略时只显示文字。
    public init(_ title: LocalizedStringResource, systemImage: String? = nil, role: ButtonRole? = nil,
                tone: EStatusTone? = nil, action: @escaping () -> Void) {
        self.init(Text(title), systemImage: systemImage, role: role, tone: tone, action: action)
    }

    public var body: some View {
        let item = Button(role: role, action: action) {
            if let systemImage {
                Label { title } icon: { Image(lucide: systemImage) }
            } else {
                title
            }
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

/// 下拉候选项。value 在同一列表中必须唯一且稳定；systemImage 使用 Lucide 名称。
public struct EDropdownOption<Value: Hashable> {
    public let value: Value
    public let title: Text
    public let systemImage: String?
    public let disabled: Bool

    /// 选项标题由宿主提供，禁用选项仍显示已有的选中状态。
    public init(_ value: Value, _ title: Text, systemImage: String? = nil, disabled: Bool = false) {
        self.value = value
        self.title = title
        self.systemImage = systemImage
        self.disabled = disabled
    }

    /// 使用资源标题，缺省不显示图标。
    public init(_ value: Value, _ title: LocalizedStringResource, systemImage: String? = nil, disabled: Bool = false) {
        self.init(value, Text(title), systemImage: systemImage, disabled: disabled)
    }
}

/// 统一下拉入口。操作使用菜单内容，单选和多选使用绑定。持久化由宿主绑定负责。
public struct EDropdown<Value: Hashable, Label: View, Content: View>: View {
    private enum Source {
        case actions(EDropdownActions<Label, Content>)
        case selection(EDropdownSelection<Value>)
    }
    private let source: Source

    public var body: some View {
        switch source {
        case .actions(let actions): actions
        case .selection(let selection): selection
        }
    }
}

public extension EDropdown where Value == Never {
    /// 自定义触发器内不要嵌入按钮；仅图标时需提供可访问名称。
    init(@ViewBuilder content: () -> Content, @ViewBuilder label: () -> Label,
         primaryAction: (() -> Void)? = nil) {
        source = .actions(EDropdownActions(content: content, label: label, primaryAction: primaryAction))
    }

    /// 文本触发器，菜单内容支持 EAction、分组和子菜单。
    init(_ title: Text, @ViewBuilder content: () -> Content) where Label == Text {
        self.init(content: content, label: { title })
    }

    /// 本地化文本触发器。
    init(_ title: LocalizedStringResource, @ViewBuilder content: () -> Content) where Label == Text {
        self.init(Text(title), content: content)
    }

    /// 纯图标触发器保留标题作为辅助功能名称；提供主动作时使用原生拆分菜单。
    init(_ title: Text, systemImage: String, primaryAction: (() -> Void)? = nil,
         @ViewBuilder content: () -> Content) where Label == EIcon {
        source = .actions(EDropdownActions(title, systemImage: systemImage, primaryAction: primaryAction, content: content))
    }

    /// 使用资源标题和 Lucide 图标。
    init(_ title: LocalizedStringResource, systemImage: String, primaryAction: (() -> Void)? = nil,
         @ViewBuilder content: () -> Content) where Label == EIcon {
        self.init(Text(title), systemImage: systemImage, primaryAction: primaryAction, content: content)
    }
}

public extension EDropdown where Label == Text, Content == EmptyView {
    /// 单选。无匹配时显示占位，不自动写入首项；可用 Optional 值表示“无”选项。
    init(_ title: Text, selection: Binding<Value>, options: [EDropdownOption<Value>]) {
        source = .selection(EDropdownSelection(title: title, selection: selection, options: options))
    }

    /// 使用资源标题的单选下拉。
    init(_ title: LocalizedStringResource, selection: Binding<Value>, options: [EDropdownOption<Value>]) {
        self.init(Text(title), selection: selection, options: options)
    }

    /// 多选。只增删用户操作的值，暂时缺失的候选值不会被清空。
    init(_ title: Text, selection: Binding<Set<Value>>, options: [EDropdownOption<Value>]) {
        source = .selection(EDropdownSelection(title: title, selection: selection, options: options))
    }

    /// 使用资源标题的多选下拉。
    init(_ title: LocalizedStringResource, selection: Binding<Set<Value>>, options: [EDropdownOption<Value>]) {
        self.init(Text(title), selection: selection, options: options)
    }
}

struct EDropdownSelection<Value: Hashable>: View {
    private let title: Text
    @Binding private var selected: Set<Value>
    private let multiple: Bool
    private let options: [EDropdownOption<Value>]

    init(title: Text, selection: Binding<Value>, options: [EDropdownOption<Value>]) {
        self.title = title
        _selected = Binding(get: { [selection.wrappedValue] }, set: { values in
            if let newValue = values.first { selection.wrappedValue = newValue }
        })
        multiple = false
        self.options = options
    }

    init(title: Text, selection: Binding<Set<Value>>, options: [EDropdownOption<Value>]) {
        self.title = title
        _selected = selection
        multiple = true
        self.options = options
    }

    func isOn(_ option: EDropdownOption<Value>) -> Binding<Bool> {
        Binding {
            selected.contains(option.value)
        } set: { on in
            guard options.contains(where: { $0.value == option.value && !$0.disabled }),
                  on != selected.contains(option.value) else { return }
            if multiple {
                if on { selected.insert(option.value) } else { selected.remove(option.value) }
            } else if on {
                selected = [option.value]
            }
        }
    }

    private var summary: Text {
        let matches = options.filter { selected.contains($0.value) }
        guard let first = matches.first else { return Text(verbatim: "—") }
        return matches.count == 1 ? first.title : Text("\(first.title) +\(matches.count - 1)")
    }

    var body: some View {
        let current = summary
        EDropdownActions {
            ForEach(options, id: \.value) { option in
                Toggle(isOn: isOn(option)) {
                    if let name = option.systemImage {
                        Label { option.title } icon: { Image(lucide: name) }
                    } else {
                        option.title
                    }
                }
                .disabled(option.disabled)
            }
        } label: {
            current
        }
        .disabled(options.isEmpty)
        .accessibilityLabel(title)
        .accessibilityValue(current)
    }
}

private struct EDropdownActions<Label: View, Content: View>: View {
    @Environment(\.eControlTheme) private var theme
    @Environment(\.eSettingsPickerWidth) private var settingsPickerWidth
    private let label: Label
    private let content: Content
    private let primaryAction: (() -> Void)?
    private var iconTitle: Text?

    init(@ViewBuilder content: () -> Content, @ViewBuilder label: () -> Label, primaryAction: (() -> Void)? = nil) {
        self.content = content()
        self.label = label()
        self.primaryAction = primaryAction
    }

    init(_ title: Text, systemImage: String, primaryAction: (() -> Void)?,
         @ViewBuilder content: () -> Content) where Label == EIcon {
        self.init(content: content, label: { EIcon(systemName: systemImage) }, primaryAction: primaryAction)
        iconTitle = title
    }

    var body: some View {
        if let iconTitle {
            EIconSlotLayout {
                menu {
                    SwiftUI.Label { iconTitle } icon: { label }
                        .labelStyle(.iconOnly)
                        .frame(minWidth: theme.size.iconHit, minHeight: theme.size.actionHeight)
                }
                .modifier(EActionStyle(emphasis: .plain, role: nil))
            }
        } else {
            menu {
                Group {
                    if Label.self == Text.self {
                        HStack(spacing: theme.spacing.fieldLabel) {
                            label.lineLimit(1)
                            Image(lucide: "chevron-down").imageScale(.small).accessibilityHidden(true)
                        }
                        .frame(width: settingsPickerWidth, alignment: .trailing)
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

    @ViewBuilder private func menu<Trigger: View>(@ViewBuilder label: () -> Trigger) -> some View {
        if let primaryAction {
            Menu(content: { content }, label: label, primaryAction: primaryAction)
        } else {
            Menu(content: { content }, label: label)
        }
    }
}

/// 非下拉式单选。下拉选择统一使用 EDropdown。
public enum EChoicePresentation: Sendable {
    case segmented
}

/// 分段等常显选择器。每个候选的 tag 须与绑定类型一致。
public struct EChoicePicker<Selection: Hashable, Content: View>: View {
    @Environment(\.eControlTheme) private var theme
    private let title: Text
    @Binding private var selection: Selection
    private let presentation: EChoicePresentation
    private let content: Content

    /// 传入稳定的候选与选择绑定，宿主负责持久化。
    public init(_ title: Text, selection: Binding<Selection>, presentation: EChoicePresentation,
                @ViewBuilder content: () -> Content) {
        self.title = title
        _selection = selection
        self.presentation = presentation
        self.content = content()
    }

    /// 使用本地化资源标题。
    public init(_ title: LocalizedStringResource, selection: Binding<Selection>, presentation: EChoicePresentation,
                @ViewBuilder content: () -> Content) {
        self.init(Text(title), selection: selection, presentation: presentation, content: content)
    }

    public var body: some View {
        let picker = Picker(selection: $selection) { content } label: { title.foregroundStyle(theme.colors.primary) }
        switch presentation {
        case .segmented: picker.pickerStyle(.segmented).frame(minHeight: theme.size.action)
        }
    }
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
