#if os(macOS)
import SwiftUI

/// 原生菜单项。标题跟随系统高亮，图标在对比度允许时显示状态色。
public struct EAction: View {
    @Environment(\.eControlTheme) private var theme
    @Environment(\.isEnabled) private var isEnabled
    private let title: Text
    private let systemImage: String?
    private let lockedHint: Text?
    private let role: ButtonRole?
    private let tone: EStatusTone?
    private let action: () -> Void

    /// tone 用于额外的状态提示，省略时沿用菜单样式。危险角色优先于状态色。
    /// lockedHint 非空时用原生菜单唯一的图标位显示锁，保留名称与点击行为。
    public init(_ title: Text, systemImage: String? = nil, role: ButtonRole? = nil,
                tone: EStatusTone? = nil, lockedHint: Text? = nil, action: @escaping () -> Void) {
        self.title = title
        self.lockedHint = lockedHint
        self.systemImage = lockedHint == nil ? systemImage : "lock"
        self.role = role
        self.tone = tone
        self.action = action
    }

    /// 传入 lockedHint 表示受限，使用资源标题。systemImage 为 Lucide 图标名，省略时只显示文字。
    public init(_ title: LocalizedStringResource, systemImage: String? = nil, role: ButtonRole? = nil,
                tone: EStatusTone? = nil, lockedHint: Text? = nil, action: @escaping () -> Void) {
        self.init(Text(title), systemImage: systemImage, role: role, tone: tone, lockedHint: lockedHint, action: action)
    }

    public var body: some View {
        Button(role: role, action: action) {
            if let systemImage {
                Label { title } icon: {
                    EImage.menuIcon(systemImage, tint: isEnabled ? tint(in: theme) : nil, size: theme.iconGlyph)
                }
            } else {
                title
            }
        }
        .accessibilityHint(lockedHint ?? Text(verbatim: ""))
        .tint(systemImage == nil && isEnabled ? tint(in: theme) : nil)
    }

    func tint(in theme: EControlTheme) -> Color? {
        if role == .destructive { return theme.colors.danger }
        guard let tone, tone != .neutral else { return nil }
        return tone.color(theme.colors)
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
         @ViewBuilder content: () -> Content) where Label == SwiftUI.Label<Text, EIcon> {
        source = .actions(EDropdownActions(title, systemImage: systemImage, primaryAction: primaryAction, content: content))
    }

    /// 使用资源标题和 Lucide 图标。
    init(_ title: LocalizedStringResource, systemImage: String, primaryAction: (() -> Void)? = nil,
         @ViewBuilder content: () -> Content) where Label == SwiftUI.Label<Text, EIcon> {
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
    private enum Trigger {
        case custom(Label)
        case systemImage(title: Text, name: String)
    }

    @Environment(\.eControlPlacement) private var placement
    @Environment(\.eControlTheme) private var theme
    private let trigger: Trigger
    private let content: Content
    private let primaryAction: (() -> Void)?

    @Environment(\.eSettingsPickerWidth) private var settingsPickerWidth

    init(@ViewBuilder content: () -> Content, @ViewBuilder label: () -> Label,
         primaryAction: (() -> Void)? = nil) {
        trigger = .custom(label())
        self.content = content()
        self.primaryAction = primaryAction
    }

    init(_ title: Text, systemImage: String, primaryAction: (() -> Void)?,
         @ViewBuilder content: () -> Content) where Label == SwiftUI.Label<Text, EIcon> {
        trigger = .systemImage(title: title, name: systemImage)
        self.content = content()
        self.primaryAction = primaryAction
    }

    var body: some View {
        // 拆分菜单保留原生展开箭头和独立的主操作命中区。
        if primaryAction != nil {
            menu.menuStyle(.button).tint(nil).fixedSize()
        } else if case .systemImage = trigger {
            let side = placement == .content ? theme.iconSide : theme.chromeIconSide
            menu.menuStyle(.button)
                .menuIndicator(.hidden)
                .modifier(EButtonChrome(emphasis: .secondary, iconOnly: true))
                .frame(width: side, height: side)
        } else if placement == .content, case let .custom(label) = trigger {
            // 自定义按钮样式不会绘制系统箭头。把提示和标题放进同一个原生菜单命中区。
            Menu { content } label: {
                HStack(spacing: theme.spacing.controlGroup) {
                    label.lineLimit(1)
                    EIcon("chevron-down").accessibilityHidden(true)
                }
                .frame(width: settingsPickerWidth.map { max(0, $0 - 2 * theme.spacing.group) }, alignment: .trailing)
            }
            .labelStyle(.titleAndIcon)
            .menuStyle(.button)
            .menuIndicator(.hidden)
            .modifier(EButtonChrome(emphasis: .secondary))
        } else {
            menu.menuIndicator(.visible)
        }
    }

    @ViewBuilder private var menu: some View {
        // macOS 27 默认减少符号图标；在原生 Menu 上明确保留调用方提供的图文标签。
        switch trigger {
        case let .systemImage(title, name):
            nativeMenu {
                if primaryAction == nil {
                    EIcon(name).frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    SwiftUI.Label { title } icon: { EIcon(name) }.labelStyle(.iconOnly)
                }
            }
            .labelStyle(.titleAndIcon)
            .accessibilityLabel(title)
            .help(title)
        case let .custom(label):
            nativeMenu { label }
                .labelStyle(.titleAndIcon)
        }
    }

    @ViewBuilder private func nativeMenu<Trigger: View>(@ViewBuilder label: () -> Trigger) -> some View {
        if let primaryAction {
            Menu(content: { content }, label: label, primaryAction: primaryAction)
        } else {
            Menu(content: { content }, label: label)
        }
    }
}

private extension ContainerValues {
    @Entry var eSegmentDisabled = false
}

public extension View {
    /// 禁用 ESegmented 或 EUnderlineTabs 的单个选项，应用在带 tag 的标签上。禁用整个控件使用 disabled。
    func eSegmentDisabled(_ disabled: Bool = true) -> some View {
        containerValue(\.eSegmentDisabled, disabled)
    }
}

/// 二级导航的文字标签。等宽适合弹窗，内容宽度适合页内分类。
public enum EUnderlineTabLayout: Sendable {
    case equal
    case content
}

/// 下划线单选。每个标签必须有与 selection 类型相同且唯一的 tag。
public struct EUnderlineTabs<Selection: Hashable, Content: View>: View {
    @Environment(\.eControlTheme) private var theme
    @Environment(\.layoutDirection) private var direction
    @FocusState private var focused: Selection?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var indicator
    @Binding private var selection: Selection
    private let title: Text
    private let layout: EUnderlineTabLayout
    private let content: Content

    /// 标题用于辅助功能。选择由宿主管理，重复点击不回写。
    public init(_ title: Text, selection: Binding<Selection>, layout: EUnderlineTabLayout = .equal,
                @ViewBuilder content: () -> Content) {
        self.title = title
        _selection = selection
        self.layout = layout
        self.content = content()
    }

    public var body: some View {
        let row = layout == .equal ? AnyLayout(ESegmentLayout()) : AnyLayout(HStackLayout(spacing: 0))
        Group(subviews: content) { choices in
            let available = choices.compactMap { item in
                item.containerValues.eSegmentDisabled ? nil : item.containerValues.tag(for: Selection.self)
            }
            row {
                ForEach(choices) { item in
                    if let value = item.containerValues.tag(for: Selection.self) {
                        let selected = selection == value
                        Button {
                            if !selected { selection = value }
                        } label: {
                            item.font(theme.typography.body.weight(selected ? .semibold : .medium))
                                .foregroundStyle(selected ? theme.colors.accent : theme.colors.secondaryText)
                                .padding(.vertical, theme.spacing.controlGroup)
                                .padding(.horizontal, layout == .content ? theme.spacing.cardInset : 0)
                                // 同行的长标签换行时，短标签仍须共享底线和完整点击高度。
                                .frame(maxWidth: layout == .equal ? .infinity : nil, maxHeight: .infinity)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .focused($focused, equals: value)
                        .onKeyPress(keys: [.leftArrow, .rightArrow]) { key in
                            guard let i = available.firstIndex(of: value) else { return .ignored }
                            let forward = (key.key == .rightArrow) == (direction == .leftToRight)
                            let next = i + (forward ? 1 : -1)
                            guard available.indices.contains(next) else { return .ignored }
                            focused = available[next]
                            if selection != available[next] { selection = available[next] }
                            return .handled
                        }
                        .disabled(item.containerValues.eSegmentDisabled)
                        .accessibilityAddTraits(selected ? .isSelected : [])
                        .overlay(alignment: .bottom) {
                            if selected {
                                Rectangle().fill(theme.colors.accent).frame(height: 2)
                                    .matchedGeometryEffect(id: "selection", in: indicator)
                                    .allowsHitTesting(false)
                            }
                        }
                    }
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .background(alignment: .bottom) {
                Rectangle().fill(theme.colors.separator).frame(height: theme.borderWidth)
            }
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.18), value: selection)
            .geometryGroup()
            .accessibilityElement(children: .contain)
            .accessibilityLabel(title)
        }
    }
}

/// 等宽分段单选。每个选项须提供与绑定同类型的唯一 tag，动态列表保持稳定的 ID。
public struct ESegmented<Selection: Hashable, Content: View>: View {
    @Environment(\.eControlTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.layoutDirection) private var direction
    @Environment(\.isEnabled) private var enabled
    @Environment(\.colorSchemeContrast) private var contrast
    @FocusState private var focused: Selection?
    @Binding private var selection: Selection
    private let title: Text
    private let content: Content

    /// 标题供辅助功能朗读。选择由宿主管理，候选变化不会重置绑定。
    public init(_ title: Text, selection: Binding<Selection>, @ViewBuilder content: () -> Content) {
        self.title = title
        _selection = selection
        self.content = content()
    }

    /// 使用本地化标题，选项支持静态标签和 ForEach。
    public init(_ title: LocalizedStringResource, selection: Binding<Selection>, @ViewBuilder content: () -> Content) {
        self.init(Text(title), selection: selection, content: content)
    }

    public var body: some View {
        Group(subviews: content) { choices in
            let values = choices.compactMap { $0.containerValues.tag(for: Selection.self) }
            let available = choices.compactMap { item in
                item.containerValues.eSegmentDisabled ? nil : item.containerValues.tag(for: Selection.self)
            }
            ESegmentLayout {
                ForEach(choices) { item in
                    if let value = item.containerValues.tag(for: Selection.self) {
                        segment(item, value: value, available: available)
                    }
                }
            }
            // 滑块常驻同一层，避免不同 Button 的标签分别重建背景导致切换跳帧。
            .background {
                if let index = values.firstIndex(of: selection) {
                    GeometryReader { proxy in
                        let width = proxy.size.width / CGFloat(values.count)
                        let inset = theme.spacing.inline / 2
                        RoundedRectangle(cornerRadius: max(0, theme.fieldRadius - inset / 2), style: .continuous)
                            .fill(theme.accent)
                            .padding(inset)
                            .frame(width: width, height: proxy.size.height)
                            .offset(x: CGFloat(index) * width)
                    }
                    .allowsHitTesting(false)
                }
            }
            .background {
                let shape = RoundedRectangle(cornerRadius: theme.fieldRadius, style: .continuous)
                shape.fill(theme.colors.actionSurface)
                if contrast == .increased { shape.strokeBorder(theme.colors.border, lineWidth: theme.borderWidth) }
            }
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.22), value: selection)
            .accessibilityElement(children: .contain)
            .accessibilityLabel(title)
        }
    }

    private func segment(_ item: Subview, value: Selection, available: [Selection]) -> some View {
        let selected = selection == value
        let disabled = item.containerValues.eSegmentDisabled
        return Button {
            if !selected { selection = value }
        } label: {
            item.font(theme.typography.body.weight(.medium))
                .foregroundStyle(selected ? theme.colors.onAccent : theme.colors.text)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.85)
                .padding(.horizontal, theme.spacing.controlGroup)
                .padding(.vertical, theme.spacing.inline)
                .frame(minWidth: 0, maxWidth: .infinity, minHeight: theme.actionHeight, maxHeight: .infinity)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .focused($focused, equals: value)
        .onKeyPress(keys: [.leftArrow, .rightArrow]) { key in
            guard enabled, let index = available.firstIndex(of: value) else { return .ignored }
            let forward = (key.key == .rightArrow) == (direction == .leftToRight)
            let next = index + (forward ? 1 : -1)
            guard available.indices.contains(next) else { return .ignored }
            selection = available[next]
            focused = available[next]
            return .handled
        }
        .disabled(disabled)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

// 按最长选项计算固有宽度。窄窗口下按等分后的实际宽度测量换行高度，保证整段可点击。
private struct ESegmentLayout: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard !subviews.isEmpty else { return .zero }
        let count = CGFloat(subviews.count)
        let width = proposal.width.flatMap { $0.isFinite ? $0 : nil }
            ?? (subviews.map { $0.sizeThatFits(.unspecified).width }.max() ?? 0) * count
        let cell = ProposedViewSize(width: width / count, height: nil)
        let height = subviews.map { $0.sizeThatFits(cell).height }.max() ?? 0
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard !subviews.isEmpty else { return }
        let width = bounds.width / CGFloat(subviews.count)
        let cell = ProposedViewSize(width: width, height: bounds.height)
        for (index, item) in subviews.enumerated() {
            item.place(at: CGPoint(x: bounds.minX + (CGFloat(index) + 0.5) * width, y: bounds.midY),
                       anchor: .center, proposal: cell)
        }
    }
}

/// 布尔选择使用原生 Toggle，绑定只负责传递状态，提交由宿主管理。
public struct EToggle<Label: View>: View {
    @Environment(\.eControlTheme) private var theme
    @Binding private var isOn: Bool
    private let label: Label
    /// 默认开关。桌面勾选项显式选择 checkbox。
    public enum Style { case `switch`, checkbox }
    private let style: Style

    /// 自定义标签仍需有可访问名称。
    public init(isOn: Binding<Bool>, style: Style = .switch, @ViewBuilder label: () -> Label) {
        _isOn = isOn
        self.label = label()
        self.style = style
    }

    /// 本地化标题直接用作辅助功能名称。
    public init(_ title: LocalizedStringResource, isOn: Binding<Bool>, style: Style = .switch) where Label == Text {
        self.init(Text(title), isOn: isOn, style: style)
    }

    /// 使用已经解析的标题。
    public init(_ title: Text, isOn: Binding<Bool>, style: Style = .switch) where Label == Text {
        self.init(isOn: isOn, style: style) { title }
    }

    public var body: some View {
        let toggle = Toggle(isOn: $isOn) { label.foregroundStyle(theme.colors.text) }
        switch style {
        case .switch: toggle.toggleStyle(.switch)
        case .checkbox: toggle.toggleStyle(.checkbox)
        }
    }
}
#endif
