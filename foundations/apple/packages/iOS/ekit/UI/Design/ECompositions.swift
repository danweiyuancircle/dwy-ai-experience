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
