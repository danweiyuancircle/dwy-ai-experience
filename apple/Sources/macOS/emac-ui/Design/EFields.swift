#if os(macOS)
import SwiftUI

/// 原生编辑器与附属操作的字段外壳。内容可增长，焦点、输入法和编辑器配置仍由调用方拥有。
/// 已经使用 ETextField/ESecureField 的内容不要再套此壳，以免重复内边距。
public struct EFieldShell<Content: View>: View {
    private let isSearch: Bool
    private let content: Content

    /// 搜索场景使用主题 searchHeight；普通单行字段使用 fieldHeight，不固定裁剪内容。
    public init(isSearch: Bool = false, @ViewBuilder content: () -> Content) {
        self.isSearch = isSearch
        self.content = content()
    }

    public var body: some View {
        content.modifier(EFieldChrome(isSearch: isSearch))
    }
}

/// 供组合字段使用的原生编辑器。外壳、焦点和输入校验由宿主提供。
public struct ETextInput: View {
    private let title: Text
    @Binding private var text: String
    private let axis: Axis

    public init(_ title: Text, text: Binding<String>, axis: Axis = .horizontal) {
        self.title = title
        self._text = text
        self.axis = axis
    }

    public var body: some View {
        Group {
            if axis == .vertical {
                TextField(text: $text, axis: .vertical) { title }
            } else {
                TextField(text: $text) { title }
            }
        }
        .textFieldStyle(.plain)
    }
}

/// 供组合字段使用的安全编辑器。调用方配置 AutoFill、焦点和提交行为。
public struct ESecureInput: View {
    private let title: Text
    @Binding private var text: String

    public init(_ title: Text, text: Binding<String>) {
        self.title = title
        self._text = text
    }

    public var body: some View {
        SecureField(text: $text) { title }.textFieldStyle(.plain)
    }
}

/// 原生文本框。垂直输入的行数、焦点和内容校验由调用方管理。
public struct ETextField: View {
    private let title: Text
    @Binding private var text: String
    private let axis: Axis

    public init(_ title: LocalizedStringResource, text: Binding<String>) {
        self.init(Text(title), text: text)
    }

    public init(_ title: LocalizedStringResource, text: Binding<String>, axis: Axis) {
        self.init(Text(title), text: text, axis: axis)
    }

    /// Text 保留调用方的 bundle、插值及 verbatim 语义。
    public init(_ title: Text, text: Binding<String>) {
        self.init(title, text: text, axis: .horizontal)
    }

    public init(_ title: Text, text: Binding<String>, axis: Axis) {
        self.title = title
        self._text = text
        self.axis = axis
    }

    public var body: some View {
        EFieldShell { ETextInput(title, text: $text, axis: axis) }
    }
}

/// 原生安全输入，密码仅通过绑定回写，库不记录或转成普通文本展示。
public struct ESecureField: View {
    private let title: Text
    @Binding private var text: String

    public init(_ title: LocalizedStringResource, text: Binding<String>) {
        self.init(Text(title), text: text)
    }

    public init(_ title: Text, text: Binding<String>) {
        self.title = title
        self._text = text
    }

    public var body: some View {
        EFieldShell { ESecureInput(title, text: $text) }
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

/// 搜索输入仅即时回写绑定，清空不等于提交或删除历史。
public struct ESearchField: View {
    @Environment(\.eControlTheme) private var theme
    private let title: Text
    private let clearTitle: Text
    @Binding private var text: String

    public init(_ title: LocalizedStringResource, text: Binding<String>, clearTitle: LocalizedStringResource) {
        self.init(Text(title), text: text, clearTitle: Text(clearTitle))
    }

    public init(_ title: Text, text: Binding<String>, clearTitle: Text) {
        self.title = title
        self._text = text
        self.clearTitle = clearTitle
    }

    public var body: some View {
        EFieldShell(isSearch: true) {
            HStack(spacing: theme.spacing.fieldLabel) {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary).accessibilityHidden(true)
                TextField(text: $text) { title }.textFieldStyle(.plain)
                if !text.isEmpty {
                    Button { text = "" } label: {
                        Image(systemName: "xmark.circle.fill")
                    }
                    .accessibilityLabel(clearTitle)
                    .help(clearTitle)
                    .buttonStyle(.borderless)
                }
            }
        }
    }
}

/// 可滚动表单正文和保持可达的右对齐动作；不注册 Enter/Esc 或执行业务校验。
public struct EForm<Content: View, Actions: View>: View {
    @Environment(\.eControlTheme) private var theme
    private let content: Content
    private let actions: Actions

    public init(@ViewBuilder content: () -> Content, @ViewBuilder actions: () -> Actions) {
        self.content = content()
        self.actions = actions()
    }

    public var body: some View {
        VStack(spacing: theme.spacing.group) {
            ScrollView {
                VStack(alignment: .leading, spacing: theme.spacing.formRow) { content }
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            Divider()
            HStack { Spacer(minLength: 0); actions }
        }
    }
}
#endif
