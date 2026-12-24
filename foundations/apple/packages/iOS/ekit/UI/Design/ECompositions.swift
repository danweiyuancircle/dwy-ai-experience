#if os(iOS)
import SwiftUI

/// 正文卡保留动态实色。仅显式悬浮的整卡操作使用交互玻璃。
public struct ECard<Content: View>: View {
    @Environment(\.eControlTheme) private var theme
    @Environment(\.eControlPlacement) private var placement
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorScheme) private var scheme
    @Environment(\.colorSchemeContrast) private var contrast
    private let action: (() -> Void)?
    private let content: Content

    /// 传入 action 时整卡是一个按钮，内容中不要再嵌套独立控件。
    public init(action: (() -> Void)? = nil, @ViewBuilder content: () -> Content) {
        self.action = action
        self.content = content()
    }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: theme.radius.card)
        let label = content
            .padding(theme.spacing.cardInset)
            .frame(maxWidth: .infinity, alignment: .leading)
        let card = Group {
            if let action {
                Button(action: action) { label }
                    .buttonStyle(EActionButtonStyle(
                        tint: theme.accentPair(scheme: scheme, contrast: contrast).accent))
            } else {
                label
            }
        }
        if placement.usesCardGlass(hasAction: action != nil, reduceTransparency: reduceTransparency) {
            card.glassEffect(.regular.interactive(), in: shape)
        } else {
            card.background(theme.colors.surface, in: shape)
                .overlay {
                    shape.strokeBorder(theme.colors.border, lineWidth: theme.borderWidth)
                        .allowsHitTesting(false)
                }
        }
    }
}

/// 设置行按尾部内容选择交互。仅 action 让整行可点击，其他控件保留自己的焦点。
public struct ESettingsRow<Label: View, Control: View>: View {
    @Environment(\.eControlTheme) private var theme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    private let label: Label
    private let detail: Text?
    private enum Accessory {
        case custom(Control, Text?)
        case value(Text)
        case toggle(Text, Binding<Bool>)
        case navigation(() -> Void)
    }
    private let trailing: Accessory
    private let systemImage: String?

    private init(label: Label, systemImage: String?, detail: Text?, trailing: Accessory) {
        self.label = label
        self.systemImage = systemImage
        self.detail = detail
        self.trailing = trailing
    }

    /// 自定义标题和控件时，由调用方提供控件的可访问名称。
    public init(detail: Text? = nil, @ViewBuilder label: () -> Label, @ViewBuilder control: () -> Control) {
        self.init(label: label(), systemImage: nil, detail: detail, trailing: .custom(control(), nil))
    }

    public init(_ title: Text, systemImage: String? = nil, detail: Text? = nil,
                @ViewBuilder control: () -> Control) where Label == Text {
        self.init(label: title, systemImage: systemImage, detail: detail, trailing: .custom(control(), title))
    }

    public init(_ title: LocalizedStringResource, systemImage: String? = nil, detail: LocalizedStringResource? = nil,
                @ViewBuilder control: () -> Control) where Label == Text {
        self.init(Text(title), systemImage: systemImage, detail: detail.map { Text($0) }, control: control)
    }

    public init(_ title: LocalizedStringResource, systemImage: String? = nil, detail: LocalizedStringResource? = nil,
                value: Text) where Label == Text, Control == EmptyView {
        self.init(Text(title), systemImage: systemImage, detail: detail.map { Text($0) }, value: value)
    }

    public init(_ title: LocalizedStringResource, systemImage: String? = nil, detail: LocalizedStringResource? = nil,
                isOn: Binding<Bool>) where Label == Text, Control == EmptyView {
        self.init(Text(title), systemImage: systemImage, detail: detail.map { Text($0) }, isOn: isOn)
    }

    public init(_ title: LocalizedStringResource, systemImage: String? = nil, detail: LocalizedStringResource? = nil,
                action: @escaping () -> Void) where Label == Text, Control == EmptyView {
        self.init(Text(title), systemImage: systemImage, detail: detail.map { Text($0) }, action: action)
    }

    /// 只读值允许选择和复制。
    public init(_ title: Text, systemImage: String? = nil, detail: Text? = nil, value: Text)
    where Label == Text, Control == EmptyView {
        self.init(label: title, systemImage: systemImage, detail: detail, trailing: .value(value))
    }

    public init(_ title: Text, systemImage: String? = nil, detail: Text? = nil, isOn: Binding<Bool>)
    where Label == Text, Control == EmptyView {
        self.init(label: title, systemImage: systemImage, detail: detail, trailing: .toggle(title, isOn))
    }

    /// 打开二级页面或面板，不能在按钮中再嵌入交互控件。
    public init(_ title: Text, systemImage: String? = nil, detail: Text? = nil, action: @escaping () -> Void)
    where Label == Text, Control == EmptyView {
        self.init(label: title, systemImage: systemImage, detail: detail, trailing: .navigation(action))
    }

    public var body: some View {
        if case .navigation(let action) = trailing {
            EButton(emphasis: .plain, action: action) { row.contentShape(Rectangle()) }
        } else {
            row.accessibilityElement(children: .contain)
        }
    }

    private var row: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: theme.spacing.controlGroup) { heading; accessory }
            } else {
                HStack(spacing: theme.spacing.formRow) {
                    heading
                    Spacer(minLength: theme.spacing.controlGroup)
                    accessory
                }
            }
        }
        .frame(maxWidth: .infinity, minHeight: theme.size.row, alignment: .leading)
    }

    @ViewBuilder private var accessory: some View {
        switch trailing {
        case .navigation:
            Image(lucide: "chevron-right").flipsForRightToLeftLayoutDirection(true).font(theme.typography.secondary)
                .foregroundStyle(theme.colors.secondary).accessibilityHidden(true)
        case .value(let value):
            value.foregroundStyle(theme.colors.secondary).textSelection(.enabled)
        case .toggle(let title, let isOn):
            EToggle(title, isOn: isOn).labelsHidden()
        case .custom(let control, let title):
            if let title { control.accessibilityLabel(title) } else { control }
        }
    }

    private var heading: some View {
        HStack(spacing: theme.spacing.group) {
            if let systemImage {
                Image(lucide: systemImage).foregroundStyle(theme.colors.secondary).accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: theme.spacing.inline) {
                label.font(theme.typography.body).foregroundStyle(theme.colors.primary)
                detail?.font(theme.typography.secondary).foregroundStyle(theme.colors.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

/// 只读标签值；原文通过 Text(verbatim:) 提供，保留换行和选择能力。
public struct ELabelValue<Label: View, Value: View>: View {
    @Environment(\.eControlTheme) private var theme
    private let label: Label
    private let value: Value
    private let presentation: ELabelValuePresentation

    public init(
        presentation: ELabelValuePresentation = .standard,
        @ViewBuilder label: () -> Label,
        @ViewBuilder value: () -> Value
    ) {
        self.presentation = presentation
        self.label = label()
        self.value = value()
    }

    public var body: some View {
        switch presentation {
        case .standard:
            VStack(alignment: .leading, spacing: theme.spacing.fieldLabel) {
                label.font(theme.typography.caption).foregroundStyle(theme.colors.secondary)
                value.font(theme.typography.body).foregroundStyle(theme.colors.primary).textSelection(.enabled)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        case .formRow:
            LabeledContent { value } label: { label }
        }
    }
}

public extension ELabelValue where Label == Text, Value == Text {
    init(_ label: LocalizedStringResource, value: Text, presentation: ELabelValuePresentation = .standard) {
        self.init(Text(label), value: value, presentation: presentation)
    }

    /// 保留调用方提供的本地化标签和原文值。
    init(_ label: Text, value: Text, presentation: ELabelValuePresentation = .standard) {
        self.init(presentation: presentation, label: { label }, value: { value })
    }
}

extension EStatusTone {
    func color(in theme: EControlTheme) -> Color {
        switch self {
        case .neutral: theme.colors.primary
        case .success: theme.colors.success
        case .warning: theme.colors.warning
        case .error: theme.colors.danger
        }
    }
}

/// 非交互状态标签不隐含按钮；长状态文案可换行。
public struct EStatusBadge: View {
    @Environment(\.eControlTheme) private var theme
    private let title: Text
    private let tone: EStatusTone

    public init(_ title: LocalizedStringResource, tone: EStatusTone = .neutral) {
        self.init(Text(title), tone: tone)
    }

    public init(_ title: Text, tone: EStatusTone = .neutral) {
        self.title = title
        self.tone = tone
    }

    public var body: some View {
        Label { title } icon: { Image(lucide: tone.symbolName) }
            .font(theme.typography.caption)
            .foregroundStyle(tone.color(in: theme))
            .padding(theme.spacing.controlGroup)
            .background(theme.colors.selection, in: Capsule())
    }
}

/// 首屏加载、空态与错误共用的展示组合；动作由调用方提供，不隐式启动或重试任务。
public struct EStateView<Actions: View>: View {
    @Environment(\.eControlTheme) private var theme
    private let phase: EContentState
    private let title: Text
    private let detail: Text?
    private let actions: Actions
    private let systemImage: String?

    public init(_ phase: EContentState, title: LocalizedStringResource,
                detail: LocalizedStringResource? = nil, systemImage: String? = nil, @ViewBuilder actions: () -> Actions = { EmptyView() }) {
        self.init(phase, title: Text(title), detail: detail.map { Text($0) }, systemImage: systemImage, actions: actions)
    }

    public init(_ phase: EContentState, title: Text, detail: Text? = nil, systemImage: String? = nil,
                @ViewBuilder actions: () -> Actions = { EmptyView() }) {
        self.phase = phase
        self.title = title
        self.detail = detail
        self.actions = actions()
        self.systemImage = systemImage
    }

    public var body: some View {
        VStack(spacing: theme.spacing.group) {
            if phase == .loading {
                ProgressView().accessibilityHidden(true)
            } else {
                Image(lucide: systemImage ?? phase.symbol).font(.title).foregroundStyle(theme.colors.secondary).accessibilityHidden(true)
            }
            title.font(theme.typography.sectionTitle).foregroundStyle(theme.colors.primary)
            if let detail { detail.font(theme.typography.secondary).foregroundStyle(theme.colors.secondary) }
            actions
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(theme.spacing.section)
    }

}
#endif
