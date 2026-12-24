#if os(macOS)
import SwiftUI

/// 内容卡可承载独立控件，也可作为一个整体执行操作。
public struct ECard<Content: View>: View {
    @Environment(\.eControlTheme) private var theme
    private let content: Content

    private let action: (() -> Void)?

    /// 传入 action 时整张卡片是一个按钮，内容中不要再嵌套交互控件。
    public init(action: (() -> Void)? = nil, @ViewBuilder content: () -> Content) {
        self.action = action
        self.content = content()
    }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: theme.cardRadius)
        let label = content
            .padding(theme.spacing.cardInset)
            .frame(maxWidth: .infinity, alignment: .leading)
        Group {
            if let action {
                Button(action: action) { label.contentShape(shape) }
                    .buttonStyle(.plain)
                    .modifier(EActionSelection(radius: theme.cardRadius))
            } else {
                label
            }
        }
        .background(theme.colors.surface, in: shape)
        .overlay { shape.strokeBorder(theme.colors.border, lineWidth: theme.borderWidth).allowsHitTesting(false) }
    }
}

/// 设置行按尾部内容选择交互。仅 action 让整行可点击，其他控件保留自己的焦点。
public struct ESettingsRow<Label: View, Control: View>: View {
    @Environment(\.eControlTheme) private var theme
    @Environment(\.eSettingsRowInset) private var rowInset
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
            Button(action: action) {
                HStack(spacing: theme.spacing.group) {
                    heading.frame(maxWidth: .infinity, alignment: .leading)
                    accessory.fixedSize()
                }
                .frame(minHeight: rowHeight)
                .padding(.vertical, rowInset)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .modifier(EActionSelection(radius: theme.fieldRadius))
            // 将分组给任意子视图的上下留白纳入按钮命中范围，不重复增加行高。
            .padding(.vertical, -rowInset)
        } else {
            row.accessibilityElement(children: .contain)
        }
    }

    private var rowHeight: CGFloat {
        theme.actionHeight + (detail == nil ? 0 : theme.spacing.inline)
    }

    private var row: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: theme.spacing.group) {
                heading
                Spacer(minLength: theme.spacing.group)
                accessory
            }
            VStack(alignment: .leading, spacing: theme.spacing.formRow) { heading; accessory }
        }
        .frame(minHeight: rowHeight)
    }

    @ViewBuilder private var accessory: some View {
        switch trailing {
        case .navigation:
            Image(lucide: "chevron-right").font(theme.typography.secondary)
                .foregroundStyle(theme.colors.secondaryText).accessibilityHidden(true)
        case .value(let value):
            value.foregroundStyle(theme.colors.secondaryText).textSelection(.enabled)
        case .toggle(let title, let isOn):
            EToggle(title, isOn: isOn).labelsHidden().fixedSize()
        case .custom(let control, let title):
            if let title { control.accessibilityLabel(title) } else { control }
        }
    }

    private var heading: some View {
        HStack(spacing: theme.spacing.group) {
            if let systemImage {
                Image(lucide: systemImage)
                    .frame(width: theme.iconGlyph, alignment: .leading)
                    .foregroundStyle(theme.colors.secondaryText).accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: theme.spacing.inline) {
                label.font(theme.typography.body).foregroundStyle(theme.colors.text)
                detail?.font(theme.typography.secondary).foregroundStyle(theme.colors.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

/// 静态标签值，值可使用 Text(verbatim:) 或格式化 Text；不猜测业务数据状态。
public struct ELabelValue: View {
    private let title: Text
    private let value: Text
    private let presentation: ELabelValuePresentation

    public init(_ title: LocalizedStringResource, value: Text, presentation: ELabelValuePresentation = .standard) {
        self.init(Text(title), value: value, presentation: presentation)
    }

    /// 已解析应用文案或原文通过 Text 保留其本地化语义。
    public init(_ title: Text, value: Text, presentation: ELabelValuePresentation = .standard) {
        self.title = title
        self.value = value
        self.presentation = presentation
    }

    public var body: some View {
        switch presentation {
        case .standard:
            ESettingsRow(title) { value.textSelection(.enabled) }
        case .formRow:
            LabeledContent { value } label: { title }
        }
    }
}

extension EStatusTone {
    /// 用当前环境主题解析状态前景色，图标与文字共用同一颜色。
    public func color(_ colors: ESemanticColors) -> Color {
        switch self {
        case .neutral: colors.secondaryText
        case .success: colors.success
        case .warning: colors.warning
        case .error: colors.danger
        }
    }
}

/// 非交互状态标签，图标和文字同时表达状态。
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
        Label { title } icon: { Image(lucide: tone.symbolName).accessibilityHidden(true) }
            .font(theme.typography.caption)
            .foregroundStyle(tone.color(theme.colors))
            .padding(theme.spacing.inline)
            .background(theme.colors.surface, in: Capsule())
            .accessibilityElement(children: .combine)
    }
}

/// 首屏加载、空态与错误共用的展示组合；动作由调用方提供，不隐式启动或重试任务。
public struct EStateView<Actions: View>: View {
    private var tone: EStatusTone {
        switch phase {
        case .failure: .error
        case .success: .success
        case .idle, .empty, .loading: .neutral
        }
    }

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
                Image(lucide: systemImage ?? phase.symbol)
                    .foregroundStyle(tone.color(theme.colors))
                    .accessibilityHidden(true)
            }
            title.font(theme.typography.sectionTitle)
                .foregroundStyle(tone == .neutral ? theme.colors.text : tone.color(theme.colors))
            if let detail {
                detail.foregroundStyle(theme.colors.secondaryText).fixedSize(horizontal: false, vertical: true)
            }
            actions
        }
        .multilineTextAlignment(.center)
        .padding(theme.spacing.pageInset)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .contain)
    }
}
#endif
