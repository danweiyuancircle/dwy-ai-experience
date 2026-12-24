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
            ESettingsRow.value(title, value: value)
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
