#if os(macOS)
import SwiftUI

/// 摘要卡用于设备或项目，图标卡用于应用或素材。列数由可用宽度决定。
public enum ECardGridLayout: Sendable {
    case summary, tile

    func minimumWidth(_ theme: EControlTheme) -> CGFloat {
        (self == .summary ? 332 : 104) + 2 * theme.spacing.cardInset
    }
}

private extension EnvironmentValues {
    @Entry var cardGridLayout = ECardGridLayout.summary
}

/// 自适应卡片网格。由外层提供滚动和稳定的项目 ID，窄面板自动回到一列。
public struct ECardGrid<Content: View>: View {
    @Environment(\.eControlTheme) private var theme
    private let layout: ECardGridLayout
    private let minimumColumnWidth: CGFloat?
    private let content: Content

    /// 直接放入 ECardItem，或放入带常驻独立控件的静态 ECard。
    /// minimumColumnWidth 为含卡片内边距的最小列宽（正值，单位 pt），省略时随布局和主题密度变化。
    public init(_ layout: ECardGridLayout, minimumColumnWidth: CGFloat? = nil,
                @ViewBuilder content: () -> Content) {
        self.layout = layout
        self.minimumColumnWidth = minimumColumnWidth
        self.content = content()
    }

    public var body: some View {
        let gap = theme.spacing.group
        let column = GridItem(.adaptive(minimum: minimumColumnWidth ?? layout.minimumWidth(theme)), spacing: gap)
        LazyVGrid(columns: [column], spacing: gap) { content }
            .environment(\.cardGridLayout, layout)
    }
}

/// 功能图标默认使用主题底板；自带底板的应用图标用 original，由调用方控制尺寸和颜色。
public enum ECardIconStyle: Sendable {
    case themed, original
}

/// 整卡主操作和悬浮次操作是同级控件。持续选择用 eActionSelected，确认和路由留给宿主。
public struct ECardItem<Icon: View, Label: View, Actions: View>: View {
    @Environment(\.cardGridLayout) private var layout
    @Environment(\.eControlTheme) private var theme
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pointer = false
    @State private var actionsWidth: CGFloat = 0
    @FocusState private var focused: Bool
    private enum LabelContent {
        case standard(Text, Text?)
        case custom(Label)
    }

    private let label: LabelContent
    private let action: () -> Void
    private let iconStyle: ECardIconStyle
    private let icon: Icon
    private let actions: Actions

    /// icon 传 EIcon 或可缩放的图片。摘要卡可放一组纯图标操作，图标卡用单个操作或下拉菜单。
    public init(title: Text, detail: Text? = nil, action: @escaping () -> Void,
                iconStyle: ECardIconStyle = .themed,
                @ViewBuilder icon: () -> Icon, @ViewBuilder actions: () -> Actions = { EmptyView() })
    where Label == EmptyView {
        self.label = .standard(title, detail)
        self.iconStyle = iconStyle
        self.action = action
        self.icon = icon()
        self.actions = actions()
    }

    /// label 替换标题与副标题，多个子项按主题间距纵向排列。整卡已是按钮，交互控件只放在 actions 中。
    public init(action: @escaping () -> Void, iconStyle: ECardIconStyle = .themed, @ViewBuilder icon: () -> Icon,
                @ViewBuilder label: () -> Label, @ViewBuilder actions: () -> Actions = { EmptyView() }) {
        self.label = .custom(label())
        self.iconStyle = iconStyle
        self.action = action
        self.icon = icon()
        self.actions = actions()
    }

    static func showsActions(pointer: Bool, focused: Bool, voiceOver: Bool) -> Bool {
        pointer || focused || voiceOver
    }

    public var body: some View {
        let visible = Self.showsActions(pointer: pointer, focused: focused, voiceOver: voiceOver)
        ECard(action: action) {
            if layout == .summary {
                HStack(spacing: theme.spacing.group) {
                    glyph
                    labels
                }
                .padding(.trailing, actionsWidth)
            } else {
                VStack(spacing: theme.spacing.controlGroup) {
                    glyph
                    labels
                }
                .frame(maxWidth: .infinity)
            }
        }
        .overlay(alignment: layout == .summary ? .trailing : .topTrailing) {
            if Actions.self != EmptyView.self {
                // 操作区常驻，避免移入按钮时重建跟踪区域或改变标题宽度。
                EActionGroup(spacing: theme.spacing.inline) { actions }
                    .eActionSelected(false)
                    .fixedSize()
                    .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { actionsWidth = $0 }
                    .padding(layout == .summary ? theme.spacing.controlGroup : theme.spacing.inline)
                    .opacity(visible ? 1 : 0)
                    .allowsHitTesting(visible)
                    .accessibilityHidden(!visible)
                    .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: visible)
            }
        }
        .focused($focused)
        .onContinuousHover { phase in
            switch phase {
            case .active: pointer = true
            case .ended: pointer = false
            }
        }
        .onDisappear { pointer = false }
    }

    @ViewBuilder private var glyph: some View {
        switch iconStyle {
        case .original: icon.accessibilityHidden(true)
        case .themed: themedGlyph
        }
    }

    private var themedGlyph: some View {
        let side = layout == .summary ? theme.actionHeight + theme.spacing.group : theme.actionHeight + theme.spacing.section
        var style = theme
        style.iconGlyph = side / 2
        return icon
            .environment(\.eControlTheme, style)
            .foregroundStyle(theme.accent)
            .frame(width: side, height: side)
            .background(theme.accent.opacity(0.1), in: RoundedRectangle(cornerRadius: theme.cardRadius, style: .continuous))
            .accessibilityHidden(true)
    }

    private var labels: some View {
        VStack(alignment: layout == .summary ? .leading : .center, spacing: theme.spacing.inline) {
            switch label {
            case .standard(let title, let detail):
                title.font(theme.typography.sectionTitle)
                    .lineLimit(layout == .summary ? 1 : 2, reservesSpace: layout == .tile)
                    .multilineTextAlignment(layout == .summary ? .leading : .center)
                detail?.font(theme.typography.secondary).foregroundStyle(theme.colors.secondaryText)
                    .lineLimit(1).truncationMode(.middle)
            case .custom(let content):
                content
            }
        }
    }
}
#endif
