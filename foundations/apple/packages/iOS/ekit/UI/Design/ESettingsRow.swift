#if os(iOS)
import SwiftUI

extension EnvironmentValues {
    @Entry var eSettingsPickerWidth: CGFloat? = nil
}

private extension ContainerValues {
    @Entry var eSettingsHasIcon = false
}

/// 设置卡片。用实际可见子视图构造分隔线，条件行或动态列表不需要自行判断首尾。
public struct ESettingsGroup<Content: View>: View {
    @Environment(\.eControlTheme) private var theme
    private let content: Content

    /// 每个直接子视图代表一行，多个自定义视图请组合在 ESettingsRow.custom 内。
    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    public var body: some View {
        Group(subviews: content) { rows in
            if let first = rows.first {
                VStack(spacing: 0) {
                    ForEach(rows) { row in
                        if row.id != first.id {
                            theme.colors.border
                                .frame(height: theme.borderWidth)
                                .padding(.leading, row.containerValues.eSettingsHasIcon ? theme.size.iconGlyph + theme.spacing.group : 0)
                                .accessibilityHidden(true)
                        }
                        row.frame(maxWidth: .infinity, minHeight: theme.settingsRowHeight, alignment: .leading)
                    }
                }
                .padding(.horizontal, theme.spacing.cardInset)
                .background(theme.colors.surface, in: RoundedRectangle(cornerRadius: theme.radius.group, style: .continuous))
            }
        }
    }
}

/// 设置行只接受语义类型。独立交互控件由控件自己响应，只有操作和导航占满整行。
@MainActor
public enum ESettingsRow {
    /// 选择直接读写宿主绑定，选项消失时不会自动选择其他值。
    public static func picker<Value: Hashable>(_ title: Text, systemImage: String? = nil, detail: Text? = nil,
                                               selection: Binding<Value>, options: [EDropdownOption<Value>]) -> some View {
        item(title, systemImage, detail, bounded: true) { EDropdown(title, selection: selection, options: options) }
    }

    /// 多选只切换所点的选项，不移除当前不在选项列表中的值。
    public static func picker<Value: Hashable>(_ title: Text, systemImage: String? = nil, detail: Text? = nil,
                                               selection: Binding<Set<Value>>, options: [EDropdownOption<Value>]) -> some View {
        item(title, systemImage, detail, bounded: true) { EDropdown(title, selection: selection, options: options) }
    }

    /// 开关保留原生焦点与辅助功能语义。
    public static func toggle(_ title: Text, systemImage: String? = nil, detail: Text? = nil, isOn: Binding<Bool>) -> some View {
        item(title, systemImage, detail) { EToggle(title, isOn: isOn).labelsHidden().fixedSize() }
    }

    /// 只读值允许选择、复制。
    public static func value(_ title: Text, systemImage: String? = nil, detail: Text? = nil, value: Text) -> some View {
        ESettingsItem(label: title, systemImage: systemImage, detail: detail, kind: .value, control: value)
            .containerValue(\.eSettingsHasIcon, systemImage != nil)
    }

    /// 打开下一页或弹层，显示跟随阅读方向的箭头。
    public static func navigation(_ title: Text, systemImage: String? = nil, detail: Text? = nil,
                                  action: @escaping () -> Void) -> some View {
        button(title, systemImage, detail, .navigation, action)
    }

    /// 直接执行一次操作，不显示导航箭头。
    public static func action(_ title: Text, systemImage: String? = nil, detail: Text? = nil,
                              action: @escaping () -> Void) -> some View {
        button(title, systemImage, detail, .action, action)
    }

    /// 危险操作使用系统 destructive 角色，业务负责必要的确认。
    public static func destructive(_ title: Text, systemImage: String? = nil, detail: Text? = nil,
                                   action: @escaping () -> Void) -> some View {
        button(title, systemImage, detail, .destructive, action)
    }

    /// 单行输入。保存与校验由宿主处理。
    public static func input(_ title: Text, systemImage: String? = nil, detail: Text? = nil, text: Binding<String>) -> some View {
        item(title, systemImage, detail, bounded: true) { ETextField(title, text: text) }
    }

    /// 连续滑动，绑定值和范围使用相同单位。
    public static func slider(_ title: Text, systemImage: String? = nil, detail: Text? = nil,
                              value: Binding<Double>, in range: ClosedRange<Double>) -> some View {
        item(title, systemImage, detail, bounded: true) { Slider(value: value, in: range) { title }.labelsHidden() }
    }

    /// 保留标准标题，自定义右侧控件需自带可访问名称。
    public static func custom<Control: View>(_ title: Text, systemImage: String? = nil, detail: Text? = nil,
                                             @ViewBuilder control: () -> Control) -> some View {
        item(title, systemImage, detail, control: control)
    }

    /// 自定义标题和右侧内容，控件需自带可访问名称。
    public static func custom<Label: View, Control: View>(detail: Text? = nil, @ViewBuilder label: () -> Label,
                                                         @ViewBuilder control: () -> Control) -> some View {
        ESettingsItem(label: label(), systemImage: nil, detail: detail, kind: .custom, control: control())
    }

    /// 完全自定义一行。分组仍提供边距、卡片和分隔线。
    public static func custom<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 0, content: content)
    }

    private static func item<Control: View>(_ title: Text, _ image: String?, _ detail: Text?, bounded: Bool = false,
                                           @ViewBuilder control: () -> Control) -> some View {
        ESettingsItem(label: title, systemImage: image, detail: detail, kind: bounded ? .bounded : .custom, control: control())
            .containerValue(\.eSettingsHasIcon, image != nil)
    }

    private static func button(_ title: Text, _ image: String?, _ detail: Text?, _ kind: ESettingsKind,
                               _ action: @escaping () -> Void) -> some View {
        ESettingsItem(label: title, systemImage: image, detail: detail, kind: kind, control: EmptyView(), action: action)
            .containerValue(\.eSettingsHasIcon, image != nil)
    }
}

public extension ESettingsRow {
    /// 使用本地化资源作为单选的标题。
    static func picker<Value: Hashable>(_ title: LocalizedStringResource, systemImage: String? = nil,
                                        detail: Text? = nil, selection: Binding<Value>, options: [EDropdownOption<Value>]) -> some View {
        picker(Text(title), systemImage: systemImage, detail: detail, selection: selection, options: options)
    }

    /// 使用本地化资源作为多选的标题。
    static func picker<Value: Hashable>(_ title: LocalizedStringResource, systemImage: String? = nil,
                                        detail: Text? = nil, selection: Binding<Set<Value>>, options: [EDropdownOption<Value>]) -> some View {
        picker(Text(title), systemImage: systemImage, detail: detail, selection: selection, options: options)
    }

    /// 使用本地化资源作为开关的标题。
    static func toggle(_ title: LocalizedStringResource, systemImage: String? = nil,
                       detail: Text? = nil, isOn: Binding<Bool>) -> some View {
        toggle(Text(title), systemImage: systemImage, detail: detail, isOn: isOn)
    }

    /// 使用本地化资源作为只读值的标题。
    static func value(_ title: LocalizedStringResource, systemImage: String? = nil,
                      detail: Text? = nil, value: Text) -> some View {
        Self.value(Text(title), systemImage: systemImage, detail: detail, value: value)
    }

    /// 使用本地化资源作为打开下一级的标题。
    static func navigation(_ title: LocalizedStringResource, systemImage: String? = nil,
                           detail: Text? = nil, action: @escaping () -> Void) -> some View {
        navigation(Text(title), systemImage: systemImage, detail: detail, action: action)
    }

    /// 使用本地化资源作为直接执行操作的标题。
    static func action(_ title: LocalizedStringResource, systemImage: String? = nil,
                       detail: Text? = nil, action: @escaping () -> Void) -> some View {
        Self.action(Text(title), systemImage: systemImage, detail: detail, action: action)
    }

    /// 使用本地化资源作为执行需由宿主确认的危险操作的标题。
    static func destructive(_ title: LocalizedStringResource, systemImage: String? = nil,
                            detail: Text? = nil, action: @escaping () -> Void) -> some View {
        destructive(Text(title), systemImage: systemImage, detail: detail, action: action)
    }

    /// 使用本地化资源作为单行输入的标题。
    static func input(_ title: LocalizedStringResource, systemImage: String? = nil,
                      detail: Text? = nil, text: Binding<String>) -> some View {
        input(Text(title), systemImage: systemImage, detail: detail, text: text)
    }

    /// 使用本地化资源作为连续滑动的标题。
    static func slider(_ title: LocalizedStringResource, systemImage: String? = nil,
                       detail: Text? = nil, value: Binding<Double>, in range: ClosedRange<Double>) -> some View {
        slider(Text(title), systemImage: systemImage, detail: detail, value: value, in: range)
    }

    /// 使用本地化资源作为自定义右侧内容的标题。
    static func custom<Control: View>(_ title: LocalizedStringResource, systemImage: String? = nil,
                                      detail: Text? = nil, @ViewBuilder control: () -> Control) -> some View {
        custom(Text(title), systemImage: systemImage, detail: detail, control: control)
    }
}

private enum ESettingsKind {
    case value, bounded, custom, navigation, action, destructive
}

private struct ESettingsItem<Label: View, Control: View>: View {
    @Environment(\.eControlTheme) private var theme
    @Environment(\.dynamicTypeSize) private var typeSize
    let label: Label
    let systemImage: String?
    let detail: Text?
    let kind: ESettingsKind
    let control: Control
    var action: (() -> Void)?

    var body: some View {
        if let action {
            Button(role: kind == .destructive ? .destructive : nil, action: action) {
                HStack(spacing: theme.spacing.group) {
                    heading.frame(maxWidth: .infinity, alignment: .leading)
                    if kind == .navigation {
                        Image(lucide: "chevron-right")
                            .flipsForRightToLeftLayoutDirection(true)
                            .font(theme.typography.secondary)
                            .foregroundStyle(theme.colors.secondary)
                            .accessibilityHidden(true)
                    }
                }
                .padding(.vertical, theme.spacing.inline)
                .frame(minHeight: rowHeight)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        } else {
            ViewThatFits(in: .horizontal) {
                if !typeSize.isAccessibilitySize {
                    HStack(spacing: theme.spacing.group) {
                        heading
                        Spacer(minLength: 0)
                        accessory
                    }
                }
                VStack(alignment: .leading, spacing: theme.spacing.controlGroup) {
                    heading
                    accessory
                }
            }
            .padding(.vertical, theme.spacing.inline)
            .frame(maxWidth: .infinity, minHeight: rowHeight, alignment: .leading)
            .accessibilityElement(children: .contain)
        }
    }

    private var rowHeight: CGFloat {
        theme.settingsRowHeight + (detail == nil ? 0 : theme.spacing.inline * 4)
    }

    @ViewBuilder private var accessory: some View {
        switch kind {
        case .value:
            control.foregroundStyle(theme.colors.secondary).textSelection(.enabled)
        case .bounded:
            control.frame(width: theme.settingsControlWidth)
                .environment(\.eSettingsPickerWidth, theme.settingsControlWidth)
        default:
            control
        }
    }

    private var heading: some View {
        HStack(spacing: theme.spacing.group) {
            if let systemImage {
                Image(lucide: systemImage)
                    .frame(width: theme.size.iconGlyph)
                    .foregroundStyle(kind == .destructive ? theme.colors.danger : theme.colors.secondary)
                    .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: theme.spacing.inline) {
                label.font(theme.typography.body)
                    .foregroundStyle(kind == .destructive ? theme.colors.danger : theme.colors.primary)
                detail?.font(theme.typography.secondary).foregroundStyle(theme.colors.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}
#endif
