#if os(iOS)
import SwiftUI

/// 统一文本、密码和搜索输入。前后操作放在同一个字段内，焦点、提交和校验由宿主管理。
public struct ETextField<Leading: View, Trailing: View>: View {
    @Environment(\.eControlTheme) private var theme
    @Environment(\.displayScale) private var displayScale
    private let title: Text
    @Binding private var text: String
    private let type: ETextFieldType
    private let prompt: Text?
    private let isInvalid: Bool
    private let axis: Axis
    private let clearTitle: Text?
    private let leading: Leading
    private let trailing: Trailing

    /// 默认使用单行输入。搜索清除仅清空绑定，密码始终使用原生安全编辑器。
    public init(_ title: LocalizedStringResource, text: Binding<String>, type: ETextFieldType = .text,
                prompt: Text? = nil, isInvalid: Bool = false, axis: Axis = .horizontal, clearTitle: Text? = nil,
                @ViewBuilder leading: () -> Leading = { EmptyView() },
                @ViewBuilder trailing: () -> Trailing = { EmptyView() }) {
        self.init(Text(title), text: text, type: type, prompt: prompt, isInvalid: isInvalid, axis: axis,
                  clearTitle: clearTitle, leading: leading, trailing: trailing)
    }

    /// 已解析的标题可显式传 Text。axis 只对普通文本生效，clearTitle 只用于搜索。
    public init(_ title: Text, text: Binding<String>, type: ETextFieldType = .text,
                prompt: Text? = nil, isInvalid: Bool = false, axis: Axis = .horizontal, clearTitle: Text? = nil,
                @ViewBuilder leading: () -> Leading = { EmptyView() },
                @ViewBuilder trailing: () -> Trailing = { EmptyView() }) {
        self.title = title
        _text = text
        self.type = type
        self.prompt = prompt
        self.isInvalid = isInvalid
        self.axis = axis
        self.clearTitle = clearTitle
        self.leading = leading()
        self.trailing = trailing()
    }

    public var body: some View {
        HStack(spacing: theme.spacing.fieldLabel) {
            leading
            if type == .search {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary).accessibilityHidden(true)
            }
            if type == .password {
                SecureField(text: $text, prompt: prompt) { title }
            } else if type == .text && axis == .vertical {
                TextField(text: $text, prompt: prompt, axis: .vertical) { title }
            } else {
                TextField(text: $text, prompt: prompt) { title }
            }
            if type == .search && !text.isEmpty {
                EButton(clearTitle ?? Text("clear", bundle: .module), iconOnly: true, action: { text = "" }) {
                    EIcon(systemName: "xmark.circle.fill")
                }
            }
            trailing
        }
        .textFieldStyle(.plain)
        .font(theme.typography.body)
        .padding(.horizontal, theme.spacing.formRow)
        .frame(minHeight: type == .search ? theme.size.search : theme.size.field)
        .background(theme.colors.surface, in: RoundedRectangle(cornerRadius: theme.radius.field))
        .overlay {
            RoundedRectangle(cornerRadius: theme.radius.field)
                .strokeBorder(
                    isInvalid ? theme.colors.danger : theme.colors.separator,
                    lineWidth: theme.hairline(displayScale: displayScale)
                )
        }
    }
}

/// 表单字段的标签和说明组合；错误优先于 hint，不自动清值或移动焦点。
/// 原生编辑器仍需带自己的可访问标题，避免 VoiceOver 只读到装饰标签。
public struct EField<Label: View, Content: View>: View {
    @Environment(\.eControlTheme) private var theme
    private let label: Label
    private let hint: Text?
    private let error: Text?
    private let content: Content

    /// 标题、提示和错误沿用调用方的本地化资源。
    public init(_ title: LocalizedStringResource, hint: LocalizedStringResource? = nil,
                error: LocalizedStringResource? = nil, @ViewBuilder content: () -> Content) where Label == Text {
        self.init(Text(title), hint: hint.map { Text($0) }, error: error.map { Text($0) }, content: content)
    }

    public init(_ title: Text, hint: Text? = nil, error: Text? = nil,
                @ViewBuilder content: () -> Content) where Label == Text {
        self.init(hint: hint, error: error, label: { title }, content: content)
    }

    public init(
        hint: Text? = nil,
        error: Text? = nil,
        @ViewBuilder label: () -> Label,
        @ViewBuilder content: () -> Content
    ) {
        self.hint = hint
        self.error = error
        self.label = label()
        self.content = content()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: theme.spacing.fieldLabel) {
            label.font(theme.typography.sectionTitle)
            content
            if let error {
                SwiftUI.Label { error } icon: { Image(systemName: "exclamationmark.circle") }
                    .font(theme.typography.caption)
                    .foregroundStyle(theme.colors.danger)
            } else if let hint {
                hint.font(theme.typography.caption).foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// 移动端动作区纵向铺满；按钮角色及提交/取消行为由调用方显式提供。
public struct EActionGroup<Content: View>: View {
    @Environment(\.eControlTheme) private var theme
    @Environment(\.eControlPlacement) private var placement
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    private let content: Content

    public init(@ViewBuilder content: () -> Content) { self.content = content() }

    public var body: some View {
        if #available(iOS 26, *), placement.usesGlass(for: .secondary), !reduceTransparency {
            GlassEffectContainer(spacing: theme.spacing.controlGroup) { actions }
        } else {
            actions
        }
    }

    private var actions: some View {
        VStack(spacing: theme.spacing.controlGroup) { content }
            .environment(\.eActionGroupExpandsButtons, true)
    }
}

private struct EActionGroupExpandsButtonsKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    var eActionGroupExpandsButtons: Bool {
        get { self[EActionGroupExpandsButtonsKey.self] }
        set { self[EActionGroupExpandsButtonsKey.self] = newValue }
    }
}

/// 滚动表单不固定高度；宿主通过自己的 FocusState/键盘工具栏提供主动收键盘路径。
public struct EForm<Content: View, Actions: View>: View {
    @Environment(\.eControlTheme) private var theme
    @Environment(\.horizontalSizeClass) private var sizeClass
    private let style: EFormStyle
    private let content: Content
    private let actions: Actions

    public init(style: EFormStyle = .plain, @ViewBuilder content: () -> Content,
                @ViewBuilder actions: () -> Actions = { EmptyView() }) {
        self.style = style
        self.content = content()
        self.actions = actions()
    }

    public var body: some View {
        VStack(spacing: theme.spacing.group) {
            switch style {
            case .grouped:
                Form { content }.formStyle(.grouped)
            case .plain:
                ScrollView {
                    VStack(alignment: .leading, spacing: theme.spacing.section) { content }
                        .padding(theme.spacing.pageInset(horizontalSizeClass: sizeClass))
                }
                .scrollDismissesKeyboard(.interactively)
                .background(theme.colors.background)
            }
            if Actions.self != EmptyView.self {
                Divider()
                HStack { Spacer(minLength: 0); actions }
            }
        }
    }
}

#endif
