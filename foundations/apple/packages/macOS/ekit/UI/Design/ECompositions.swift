#if os(macOS)
import SwiftUI

/// 设置和工具页共用页头；文案由宿主解析，长标题不固定行高。
public struct EPageHeader: View {
    @Environment(\.eControlTheme) private var theme
    private let title: Text
    private let subtitle: Text?

    public init(title: Text, subtitle: Text? = nil) {
        self.title = title
        self.subtitle = subtitle
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: theme.spacing.fieldLabel) {
            title.font(theme.typography.pageTitle).foregroundStyle(theme.colors.text)
            if let subtitle {
                subtitle.font(theme.typography.secondary).foregroundStyle(theme.colors.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// 设置页的滚动、留白与阅读宽度统一入口；业务方只提供正文。
public struct ESettingsPage<Content: View>: View {
    @Environment(\.eControlTheme) private var theme
    private let maxContentWidth: CGFloat?
    private let content: Content

    public init(maxContentWidth: CGFloat? = nil, @ViewBuilder content: () -> Content) {
        self.maxContentWidth = maxContentWidth
        self.content = content()
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: theme.spacing.section) { content }
                .frame(maxWidth: maxContentWidth, alignment: .leading)
                .padding(theme.spacing.pageInset)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(theme.colors.background)
    }
}

/// 选择列表的图标和行高规格。摘要行给两行文字和图标底板留出空间。
public enum EItemLayout: Sendable {
    case compact, summary

    fileprivate func height(_ theme: EControlTheme) -> CGFloat {
        self == .summary ? theme.actionHeight + 2 * theme.spacing.group + theme.borderWidth : theme.actionHeight
    }

    fileprivate func iconWidth(_ theme: EControlTheme) -> CGFloat {
        self == .summary ? theme.actionHeight : theme.iconGlyph
    }
}

private extension EnvironmentValues {
    @Entry var itemLayout: EItemLayout = .compact
}

/// 带图标的单操作列表。每个可见子项是一条 EItemRow，组内共用主题背景、分隔线和滚动上限。
public struct EItemGroup<Content: View>: View {
    @Environment(\.eControlTheme) private var theme
    private let layout: EItemLayout
    private let maxVisibleRows: Int?
    private let content: Content

    /// 不指定 maxVisibleRows 时随内容展开；指定正数时由分组管理纵向滚动。
    public init(_ layout: EItemLayout, maxVisibleRows: Int? = nil, @ViewBuilder content: () -> Content) {
        self.layout = layout
        self.maxVisibleRows = maxVisibleRows
        self.content = content()
    }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: theme.cardRadius, style: .continuous)
        Group(subviews: content) { rows in
            if let first = rows.first {
                let list = VStack(spacing: 0) {
                    ForEach(rows) { row in
                        if row.id != first.id {
                            theme.colors.border.frame(height: theme.borderWidth)
                                .padding(.leading, theme.spacing.cardInset + layout.iconWidth(theme) + theme.spacing.group)
                                .padding(.trailing, theme.spacing.cardInset)
                                .accessibilityHidden(true)
                        }
                        row
                    }
                }
                Group {
                    if let limit = maxVisibleRows, limit > 0, rows.count > limit {
                        ScrollView { list }
                            .frame(height: CGFloat(limit) * layout.height(theme) + CGFloat(limit - 1) * theme.borderWidth)
                    } else {
                        list
                    }
                }
                .background(theme.colors.surface)
                .clipShape(shape)
                .overlay { shape.strokeBorder(theme.colors.border, lineWidth: theme.borderWidth).allowsHitTesting(false) }
            }
        }
        .environment(\.itemLayout, layout)
    }
}

/// 普通多操作行保留内部焦点；选择列表中的单操作行由整行按钮处理点击。
public struct EItemRow<Content: View>: View {
    @Environment(\.eControlTheme) private var theme
    @Environment(\.itemLayout) private var layout
    @State private var hovered = false
    private let isSelected: Bool
    private let content: Content
    private let command: (image: String, tint: Color?, action: () -> Void)?

    /// 自定义复合行，可包含多个独立操作。
    public init(isSelected: Bool = false, @ViewBuilder content: () -> Content) {
        self.isSelected = isSelected
        self.content = content()
        command = nil
    }

    /// EItemGroup 的单操作行。图标使用 Lucide 名称，内容仅放入非交互标签。
    public init(systemImage: String, tint: Color? = nil, action: @escaping () -> Void,
                @ViewBuilder content: () -> Content) {
        isSelected = false
        self.content = content()
        command = (systemImage, tint, action)
    }

    public var body: some View {
        if let command {
            let tint = command.tint ?? theme.accent
            let side = layout.iconWidth(theme)
            let glyph = layout == .summary ? theme.iconGlyph + theme.spacing.inline : theme.iconGlyph
            Button(action: command.action) {
                HStack(spacing: theme.spacing.group) {
                    Image(lucide: command.image).resizable().scaledToFit()
                        .foregroundStyle(tint)
                        .frame(width: glyph, height: glyph)
                        .frame(width: side, height: side)
                        .background(layout == .summary ? tint.opacity(0.1) : .clear,
                                    in: RoundedRectangle(cornerRadius: theme.fieldRadius, style: .continuous))
                        .accessibilityHidden(true)
                    content
                }
                .padding(.horizontal, theme.spacing.cardInset)
                .frame(maxWidth: .infinity, minHeight: layout.height(theme), alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .background(hovered ? theme.colors.hover : .clear)
            .onHover { hovered = $0 }
        } else {
            composite
        }
    }

    private var composite: some View {
        HStack(spacing: theme.spacing.group) { content }
            .padding(.horizontal, theme.spacing.group)
            .padding(.vertical, theme.spacing.inline)
            .frame(maxWidth: .infinity, minHeight: theme.actionHeight)
            .background(isSelected ? theme.colors.selection.opacity(0.20) : (hovered ? theme.colors.hover : .clear),
                        in: RoundedRectangle(cornerRadius: theme.fieldRadius, style: .continuous))
            .contentShape(Rectangle())
            .onHover { hovered = $0 }
            .accessibilityElement(children: .contain)
            .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// 侧栏项只提供统一文字、图标及密度；原生 List 仍拥有选择与键盘导航。
public struct ESidebarItem<Content: View>: View {
    @Environment(\.eControlTheme) private var theme
    private let content: Content

    public init(@ViewBuilder content: () -> Content) { self.content = content() }

    public var body: some View {
        content.font(theme.typography.body)
            .frame(maxWidth: .infinity, minHeight: theme.actionHeight, alignment: .leading)
            .padding(.vertical, theme.spacing.inline)
    }
}

/// 紧凑管理列表的原生平台样式，业务方不再重复指定控件外观。
public struct EManagementListStyle: ViewModifier {
    public init() {}
    public func body(content: Content) -> some View {
        content.listStyle(.plain).scrollContentBackground(.hidden)
            .toggleStyle(.switch).controlSize(.small).buttonStyle(.borderless)
    }
}
#endif
