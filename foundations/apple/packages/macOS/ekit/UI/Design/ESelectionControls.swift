#if os(macOS)
import SwiftUI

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
         @ViewBuilder content: () -> Content) where Label == SwiftUI.Label<Text, EImage> {
        source = .actions(EDropdownActions(title, systemImage: systemImage, primaryAction: primaryAction, content: content))
    }

    /// 使用资源标题和 Lucide 图标。
    init(_ title: LocalizedStringResource, systemImage: String, primaryAction: (() -> Void)? = nil,
         @ViewBuilder content: () -> Content) where Label == SwiftUI.Label<Text, EImage> {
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
         @ViewBuilder content: () -> Content) where Label == SwiftUI.Label<Text, EImage> {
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
                    EImage(systemName: "chevron-down").accessibilityHidden(true)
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
                    EImage(systemName: name).frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    SwiftUI.Label { title } icon: { EImage(systemName: name) }.labelStyle(.iconOnly)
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

/// 非下拉式单选。下拉选择统一使用 EDropdown。
public enum EChoicePresentation: Sendable {
    case segmented
    case inline
    case radioGroup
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
        let picker = Picker(selection: $selection) { content } label: { title.foregroundStyle(theme.colors.text) }
        switch presentation {
        case .segmented:
            picker.pickerStyle(.segmented)
                .controlSize(theme.actionControlSize ?? segmentedSize)
                .tint(theme.accent)
        case .inline: picker.pickerStyle(.inline)
        case .radioGroup: picker.pickerStyle(.radioGroup)
        }
    }

    // macOS 按尺寸档绘制分段底板和命中区，单独增加外框高度不会改变控件本身。
    private var segmentedSize: ControlSize {
        let standard = EControlTheme.standard
        if theme.actionHeight <= standard.applyingDensity(.compact).actionHeight { return .regular }
        if theme.actionHeight >= standard.applyingDensity(.comfortable).actionHeight { return .extraLarge }
        return .large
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
