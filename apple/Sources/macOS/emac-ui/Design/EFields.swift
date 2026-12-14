#if os(macOS)
import SwiftUI

/// 统一文本、密码和搜索输入。前后操作放在同一个字段内，焦点、提交和校验由宿主管理。
public struct ETextField<Leading: View, Trailing: View>: View {
    @Environment(\.eControlTheme) private var theme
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
                EButton(clearTitle ?? Text("shortcuts.clear", tableName: "Workflow", bundle: .module), iconOnly: true, action: { text = "" }) {
                    EIcon(systemName: "xmark.circle.fill")
                }
            }
            trailing
        }
        .textFieldStyle(.plain)
        .modifier(EFieldChrome(isSearch: type == .search, isInvalid: isInvalid))
    }
}

/// 标签、输入槽与说明组合；校验与提交属于宿主，错误优先于普通说明。
public struct EField<Content: View>: View {
    @Environment(\.eControlTheme) private var theme
    private let title: Text
    private let hint: Text?
    private let error: Text?
    private let content: Content

    public init(_ title: LocalizedStringResource, hint: LocalizedStringResource? = nil,
                error: LocalizedStringResource? = nil, @ViewBuilder content: () -> Content) {
        self.init(Text(title), hint: hint.map { Text($0) }, error: error.map { Text($0) }, content: content)
    }

    /// 原文消息通过 Text(verbatim:) 传入，避免把用户内容误当本地化 key。
    public init(_ title: Text, hint: Text? = nil, error: Text? = nil, @ViewBuilder content: () -> Content) {
        self.title = title
        self.hint = hint
        self.error = error
        self.content = content()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: theme.spacing.fieldLabel) {
            title.font(theme.typography.secondary).foregroundStyle(theme.colors.secondaryText)
            content.accessibilityLabel(title)
            if let error {
                error.font(theme.typography.secondary).foregroundStyle(theme.colors.danger)
                    .fixedSize(horizontal: false, vertical: true)
            } else if let hint {
                hint.font(theme.typography.secondary).foregroundStyle(theme.colors.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .contain)
    }
}

/// 可滚动表单正文和保持可达的右对齐动作；不注册 Enter/Esc 或执行业务校验。
public struct EForm<Content: View, Actions: View>: View {
    @Environment(\.eControlTheme) private var theme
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
                    VStack(alignment: .leading, spacing: theme.spacing.formRow) { content }
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            if Actions.self != EmptyView.self {
                Divider()
                HStack { Spacer(minLength: 0); actions }
            }
        }
    }
}
#endif
