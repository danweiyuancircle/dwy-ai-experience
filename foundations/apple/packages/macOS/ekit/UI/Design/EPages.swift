#if os(macOS)
import SwiftUI

/// 网格和分组行由页面滚动，List、Table 和自带滚动的工作区使用 fill。
public enum EManagementLayout: Sendable {
    case scroll, fill
}

/// 管理页固定标题、工具区和可选底栏。业务持有筛选、选择和路由状态。
public struct EManagementPage<Content: View, Tools: View, Actions: View, Footer: View>: View {
    @Environment(\.eControlTheme) private var theme
    private let header: EPageHeader
    private let content: Content
    private let tools: Tools
    private let actions: Actions
    private let layout: EManagementLayout
    private let footer: Footer

    /// content 内放网格或分组行。tools 可选，先放一个 ESearchField，后接任意筛选、按钮或菜单。
    /// 省略搜索时工具按内容宽度排列。actions 独立放置标题旁的页级操作。
    /// footer 放状态或批量操作。自带滚动的内容使用 layout: .fill，保留统一页边距。
    public init(title: Text, subtitle: Text? = nil, layout: EManagementLayout = .scroll,
                @ViewBuilder content: () -> Content,
                @ViewBuilder tools: () -> Tools = { EmptyView() },
                @ViewBuilder actions: () -> Actions = { EmptyView() },
                @ViewBuilder footer: () -> Footer = { EmptyView() }) {
        self.layout = layout
        self.footer = footer()
        header = EPageHeader(title: title, subtitle: subtitle)
        self.content = content()
        self.tools = tools()
        self.actions = actions()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: theme.spacing.group) {
            if Actions.self == EmptyView.self {
                header
            } else {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: theme.spacing.group) { header; EActionGroup { actions } }
                    VStack(alignment: .leading, spacing: theme.spacing.controlGroup) {
                        header
                        ManagementTools(spacing: theme.spacing.controlGroup) { actions }
                    }
                }
            }
            if Tools.self != EmptyView.self {
                ManagementTools(spacing: theme.spacing.controlGroup) { tools }
            }
            switch layout {
            case .scroll:
                ScrollView {
                    VStack(alignment: .leading, spacing: theme.spacing.section) { content }
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .contentMargins(.vertical, theme.spacing.inline, for: .scrollContent)
            case .fill:
                content.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
            if Footer.self != EmptyView.self {
                Divider()
                footer
            }
        }
        .padding(theme.spacing.pageInset)
        .background(theme.colors.background)
    }
}

/// 只在管理工具区参与测量，不改变独立搜索框的尺寸。
enum ManagementSearch: LayoutValueKey {
    static let defaultValue = false
}

// 保持单一视图树，窗口缩放换行时搜索框不丢失输入焦点。
private struct ManagementTools: Layout {
    let spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let frames = layout(subviews, width: proposal.width)
        return CGSize(width: frames.map(\.maxX).max() ?? 0, height: frames.map(\.maxY).max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (view, rect) in zip(subviews, layout(subviews, width: bounds.width)) {
            view.place(at: CGPoint(x: bounds.minX + rect.minX, y: bounds.minY + rect.minY),
                       proposal: ProposedViewSize(rect.size))
        }
    }

    private func layout(_ views: Subviews, width: CGFloat?) -> [CGRect] {
        guard let first = views.first else { return [] }
        let limit = width.flatMap { $0.isFinite ? $0 : nil }
        var sizes = views.map { $0.sizeThatFits(.unspecified) }
        if first[ManagementSearch.self] {
            let available = limit ?? 180
            let remaining = available - sizes.dropFirst().reduce(0) { $0 + spacing + $1.width }
            // 不够搜索的理想宽度时，全部附加操作从第二行开始。
            sizes[0].width = remaining >= 180 ? remaining : available
        }
        var frames: [CGRect] = []
        var y: CGFloat = 0
        var start = 0
        while start < sizes.count {
            var end = start
            var x: CGFloat = 0
            var height: CGFloat = 0
            while end < sizes.count {
                var size = sizes[end]
                if let limit, end > start, x + size.width > limit { break }
                if let limit, size.width > limit {
                    size = views[end].sizeThatFits(ProposedViewSize(width: limit, height: nil))
                }
                frames.append(CGRect(origin: CGPoint(x: x, y: y), size: size))
                height = max(height, size.height)
                x += size.width + spacing
                end += 1
            }
            for index in start..<end { frames[index].origin.y += (height - frames[index].height) / 2 }
            y += height + spacing
            start = end
        }
        return frames
    }
}

/// 独立编辑页。标题和操作区固定，字段由 EForm 滚动。弹窗继续使用 ESheet。
public struct EEditorPage<Content: View, Actions: View>: View {
    @Environment(\.eControlTheme) private var theme
    private let header: EPageHeader
    private let content: Content
    private let actions: Actions

    private let maxContentWidth: CGFloat

    /// content 传字段或分组，actions 按取消、保存顺序传按钮。宽度不含页面边距。
    public init(title: Text, subtitle: Text? = nil, maxContentWidth: CGFloat = 640,
                @ViewBuilder content: () -> Content, @ViewBuilder actions: () -> Actions) {
        self.maxContentWidth = maxContentWidth
        header = EPageHeader(title: title, subtitle: subtitle)
        self.content = content()
        self.actions = actions()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: theme.spacing.section) {
            header
            EForm { content } actions: { EActionGroup { actions } }
        }
        .frame(maxWidth: maxContentWidth, alignment: .leading)
        .padding(theme.spacing.pageInset)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(theme.colors.background)
    }
}

#endif
