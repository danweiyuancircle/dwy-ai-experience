#if os(macOS)
import SwiftUI

/// 明文支持单行和多行，密码始终使用原生单行安全输入。
public enum EInputType: Sendable {
    case text
    case password
}

/// 输入框默认在有内容时提供清空操作，不附加搜索图标。提交与校验由宿主管理。
public struct EInputView<Leading: View, Trailing: View>: View {
    @FocusState private var focused: Bool
    @Environment(\.eControlTheme) private var theme
    private let title: Text
    @Binding private var text: String
    private let type: EInputType
    private let prompt: Text?
    private let isInvalid: Bool
    private let axis: Axis
    private let showsClearButton: Bool
    private let clearTitle: Text?
    private let leading: Leading
    private let trailing: Trailing

    /// 默认使用单行明文。传 showsClearButton: false 隐藏清空按钮，clearTitle 自定义其辅助功能名称。
    public init(_ title: LocalizedStringResource, text: Binding<String>, type: EInputType = .text,
                prompt: Text? = nil, isInvalid: Bool = false, axis: Axis = .horizontal,
                showsClearButton: Bool = true, clearTitle: Text? = nil,
                @ViewBuilder leading: () -> Leading = { EmptyView() },
                @ViewBuilder trailing: () -> Trailing = { EmptyView() }) {
        self.init(Text(title), text: text, type: type, prompt: prompt, isInvalid: isInvalid, axis: axis,
                  showsClearButton: showsClearButton, clearTitle: clearTitle, leading: leading, trailing: trailing)
    }

    /// 已解析的标题可显式传 Text。axis 只对明文生效，清空操作只更新绑定并恢复焦点。
    public init(_ title: Text, text: Binding<String>, type: EInputType = .text,
                prompt: Text? = nil, isInvalid: Bool = false, axis: Axis = .horizontal,
                showsClearButton: Bool = true, clearTitle: Text? = nil,
                @ViewBuilder leading: () -> Leading = { EmptyView() },
                @ViewBuilder trailing: () -> Trailing = { EmptyView() }) {
        self.title = title
        _text = text
        self.type = type
        self.prompt = prompt
        self.isInvalid = isInvalid
        self.axis = axis
        self.showsClearButton = showsClearButton
        self.clearTitle = clearTitle
        self.leading = leading()
        self.trailing = trailing()
    }

    var clearButtonVisible: Bool { showsClearButton && !text.isEmpty }

    public var body: some View {
        HStack(spacing: theme.spacing.fieldLabel) {
            leading
            Group {
                if type == .password {
                    SecureField(text: $text, prompt: prompt) { title }
                } else {
                    TextField(text: $text, prompt: prompt, axis: axis) { title }
                }
            }
            .textFieldStyle(.plain)
            .focused($focused)
            if clearButtonVisible {
                Button {
                    text = ""
                    focused = true
                } label: {
                    Image(lucide: "circle-x")
                        .frame(minWidth: 18, minHeight: 18)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .foregroundStyle(theme.colors.secondaryText)
                .accessibilityLabel(clearTitle ?? Text("shortcuts.clear", tableName: "Workflow", bundle: .module))
            }
            trailing
        }
        .padding(.horizontal, theme.spacing.controlGroup)
        .padding(.vertical, theme.spacing.inline)
        .frame(minHeight: theme.fieldHeight)
        .accessibilityElement(children: .contain)
        .background(theme.colors.surface, in: RoundedRectangle(cornerRadius: theme.fieldRadius))
        .overlay {
            let border = focused ? Color(nsColor: .keyboardFocusIndicatorColor) : theme.colors.border
            RoundedRectangle(cornerRadius: theme.fieldRadius)
                .strokeBorder(isInvalid ? theme.colors.danger : border, lineWidth: focused ? 3 : theme.borderWidth)
                .allowsHitTesting(false)
        }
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
                // 原生输入框的焦点环会超出布局边界，给滚动裁剪区留出绘制空间。
                .contentMargins(.all, theme.spacing.fieldLabel, for: .scrollContent)
            }
            if Actions.self != EmptyView.self {
                Divider().overlay(theme.colors.separator)
                HStack { Spacer(minLength: 0); actions }
            }
        }
    }
}
#endif
