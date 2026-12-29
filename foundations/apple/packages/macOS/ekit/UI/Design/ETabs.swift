#if os(macOS)
import SwiftUI

/// 可编辑的工作区标签栏。ID 必须稳定且唯一，页面内容与生命周期由宿主管理。
public struct ETabs<Item: Identifiable, Icon: View>: View {
    @Environment(\.eControlTheme) private var theme
    @Binding private var items: [Item]
    @Binding private var selection: Item.ID?
    private let canClose: (Item) -> Bool
    private let onAdd: (() -> Item?)?
    private let title: (Item) -> Text
    private let icon: (Item) -> Icon
    private var requestClose: ((Item) -> Void)?
    private var addTitle = Text("tabs.add", tableName: "Tabs", bundle: .module)
    private var status: ((Item) -> Text)?
    private var showsList = true
    @FocusState private var focused: Item.ID?

    /// 首项不可关闭时固定在滚动区外。省略 onAdd 隐藏加号，返回 nil 取消，已有 ID 只切换。
    /// icon 仅承载非交互内容。关闭前需要异步确认时，由宿主先禁止直接关闭并自行更新绑定。
    public init(items: Binding<[Item]>, selection: Binding<Item.ID?>,
                canClose: @escaping (Item) -> Bool = { _ in true },
                onAdd: (() -> Item?)? = nil, title: @escaping (Item) -> Text,
                @ViewBuilder icon: @escaping (Item) -> Icon) {
        _items = items
        _selection = selection
        self.canClose = canClose
        self.onAdd = onAdd
        self.title = title
        self.icon = icon
    }

    /// 纯文本标签与图标标签使用相同的选择和关闭规则。
    public init(items: Binding<[Item]>, selection: Binding<Item.ID?>,
                canClose: @escaping (Item) -> Bool = { _ in true },
                onAdd: (() -> Item?)? = nil, title: @escaping (Item) -> Text) where Icon == EmptyView {
        self.init(items: items, selection: selection, canClose: canClose, onAdd: onAdd, title: title) { _ in EmptyView() }
    }

    /// 宿主管理会话时只通知增删请求，不预先改变选择。首个不可关闭项固定在左侧。
    /// status 为读屏和悬停提供带状态的完整标题。空间受限的窗口工具栏可隐藏标签列表菜单。
    public init(items: [Item], selection: Binding<Item.ID>, canClose: @escaping (Item) -> Bool,
                addTitle: Text, onAdd: (() -> Void)?, onClose: @escaping (Item) -> Void,
                showsList: Bool = true, title: @escaping (Item) -> Text, status: @escaping (Item) -> Text,
                @ViewBuilder icon: @escaping (Item) -> Icon) {
        let selected = Binding<Item.ID?>(get: { selection.wrappedValue }, set: { value in
            if let value { selection.wrappedValue = value }
        })
        self.init(items: .constant(items), selection: selected, canClose: canClose,
                  onAdd: onAdd.map { request in { request(); return nil } }, title: title, icon: icon)
        self.requestClose = onClose
        self.addTitle = addTitle
        self.status = status
        self.showsList = showsList
    }

    func add() {
        guard let item = onAdd?() else { return }
        if !items.contains(where: { $0.id == item.id }) { items.append(item) }
        selection = item.id
    }

    func close(_ id: Item.ID) {
        guard let index = items.firstIndex(where: { $0.id == id }), canClose(items[index]) else { return }
        if let requestClose {
            requestClose(items[index])
            return
        }
        items.remove(at: index)
        if selection == id { selection = index < items.count ? items[index].id : items.last?.id }
    }

    public var body: some View {
        let pinned = items.first.flatMap { canClose($0) ? nil : $0 }
        let scrolling = items.dropFirst(pinned == nil ? 0 : 1)
        HStack(spacing: theme.spacing.inline) {
            if let pinned { chip(pinned) }
            if !scrolling.isEmpty {
                ScrollViewReader { reader in
                    ScrollView(.horizontal) {
                        HStack(spacing: theme.spacing.inline) {
                            ForEach(scrolling) { item in chip(item).id(item.id) }
                        }
                        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { contentWidth = $0 }
                    }
                    .scrollIndicators(.hidden)
                    .frame(maxWidth: contentWidth > 0 ? contentWidth : nil)
                    .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { viewport in
                        if let selection, viewport < contentWidth { reader.scrollTo(selection) }
                    }
                    .onChange(of: selection, initial: true) {
                        if let selection { reader.scrollTo(selection) }
                    }
                }
            }
            if onAdd != nil {
                Button(action: add) {
                    Image(lucide: "plus").resizable().scaledToFit()
                        .frame(width: theme.tabAddGlyph, height: theme.tabAddGlyph)
                        .frame(width: theme.tabHeight, height: theme.tabHeight)
                        .background(theme.colors.hover.opacity(0.6), in: RoundedRectangle(cornerRadius: theme.fieldRadius, style: .continuous))
                        .contentShape(Rectangle())
                }
                .accessibilityLabel(addTitle)
                .help(addTitle)
            }
            Spacer(minLength: 0)
            if showsList && !items.isEmpty {
                Menu {
                    ForEach(items) { item in
                        Button { selection = item.id } label: {
                            if selection == item.id { Label { title(item) } icon: { Image(lucide: "check") } }
                            else { title(item) }
                        }
                    }
                } label: {
                    Image(lucide: "chevron-down").frame(width: 26, height: theme.tabHeight)
                }
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .fixedSize()
                .accessibilityLabel(Text("tabs.all", tableName: "Tabs", bundle: .module))
                .help(Text("tabs.all", tableName: "Tabs", bundle: .module))
            }
        }
        .buttonStyle(.plain)
    }

    @State private var contentWidth: CGFloat = 0

    private func chip(_ item: Item) -> some View {
        let selected = selection == item.id
        let closable = canClose(item)
        let shape = RoundedRectangle(cornerRadius: theme.badgeRadius, style: .continuous)
        return HStack(spacing: 0) {
            Button { selection = item.id } label: {
                HStack(spacing: theme.spacing.fieldLabel) {
                    icon(item)
                    title(item).lineLimit(1).truncationMode(.tail).frame(maxWidth: 160)
                        .fixedSize(horizontal: true, vertical: false)
                }
                .padding(.leading, theme.spacing.group)
                .padding(.trailing, closable ? theme.spacing.inline : theme.spacing.group)
                .frame(height: theme.tabHeight)
                .contentShape(Rectangle())
            }
            .focused($focused, equals: item.id)
            .onKeyPress(keys: [.leftArrow, .rightArrow, .delete]) { key in
                guard let index = items.firstIndex(where: { $0.id == item.id }) else { return .ignored }
                if key.key == .delete {
                    guard closable else { return .ignored }
                    close(item.id)
                } else {
                    let target = index + (key.key == .leftArrow ? -1 : 1)
                    guard items.indices.contains(target) else { return .ignored }
                    selection = items[target].id
                }
                focused = selection
                return .handled
            }
            .accessibilityAddTraits(selected ? .isSelected : [])
            .accessibilityLabel(status?(item) ?? title(item))
            .help(status?(item) ?? title(item))
            if closable {
                Button { close(item.id) } label: {
                    Image(lucide: "x").font(.caption.weight(.medium))
                        .frame(width: 26, height: theme.tabHeight).contentShape(Rectangle())
                }
                .accessibilityLabel(Text("tabs.close \(title(item))", tableName: "Tabs", bundle: .module))
                .help(Text("tabs.close \(title(item))", tableName: "Tabs", bundle: .module))
            }
        }
        .font(theme.typography.body.weight(selected ? .semibold : .medium))
        .foregroundStyle(selected ? theme.colors.text : theme.colors.secondaryText)
        .background(selected ? theme.colors.hover : Color.clear, in: shape)
        .overlay { if selected { shape.strokeBorder(theme.colors.border, lineWidth: theme.borderWidth).allowsHitTesting(false) } }
    }
}
#endif
