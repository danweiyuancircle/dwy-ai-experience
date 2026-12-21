import SwiftUI

/// Holds the one open submenu for a set of sibling rows. Keep one instance in the menu's view state.
@Observable @MainActor
public final class EStatusMenuSubmenus<ID: Equatable> {
    enum Area { case row, popup }

    public private(set) var selection: ID?
    private let openDelay: Duration
    private let closeDelay: Duration
    @ObservationIgnored private var hovered: (id: ID, area: Area)?
    @ObservationIgnored private var pending: Task<Void, Never>?

    /// 默认随指针打开；离开行时保留跨越子菜单间隙的时间。
    public init(openDelay: Duration = .zero, closeDelay: Duration = .milliseconds(280)) {
        self.openDelay = openDelay
        self.closeDelay = closeDelay
    }

    /// Opens the given submenu immediately, or closes the active submenu when passed nil.
    public func select(_ id: ID?) {
        pending?.cancel()
        pending = nil
        if id == nil { hovered = nil }
        selection = id
    }

    func pointer(_ id: ID, area: Area, inside: Bool) {
        if inside {
            hovered = (id, area)
        } else {
            guard let hovered, hovered.id == id, hovered.area == area else { return }
            self.hovered = nil
        }
        pending?.cancel()
        if inside, selection == id { return }
        let delay = inside ? openDelay : closeDelay
        if delay == .zero {
            select(inside ? id : nil)
            return
        }
        pending = Task { [weak self] in
            do { try await Task.sleep(for: delay) }
            catch { return }
            guard !Task.isCancelled else { return }
            self?.select(inside ? id : nil)
        }
    }
}

public extension View {
    /// Adds a trailing submenu with pointer and keyboard navigation. The row's primary click remains configurable.
    func eStatusMenuSubmenu<ID: Equatable, Submenu: View>(
        _ id: ID, in state: EStatusMenuSubmenus<ID>, @ViewBuilder content: @escaping () -> Submenu
    ) -> some View {
        modifier(EStatusMenuSubmenuModifier(id: id, state: state, submenu: content))
    }
}

private struct EStatusMenuSubmenuModifier<ID: Equatable, Submenu: View>: ViewModifier {
    let id: ID
    let state: EStatusMenuSubmenus<ID>
    let submenu: () -> Submenu
    @Environment(\.isEnabled) private var enabled
    @FocusState private var focused: Bool

    func body(content: Content) -> some View {
        content
            .focused($focused)
            .onHover { if enabled { state.pointer(id, area: .row, inside: $0) } }
            .accessibilityAction(.showMenu) { if enabled { state.select(id) } }
            .onKeyPress(.rightArrow) {
                guard enabled else { return .ignored }
                state.select(id)
                return .handled
            }
            .popover(isPresented: Binding(
                get: { state.selection == id },
                set: { if !$0, state.selection == id { state.select(nil) } }
            ), attachmentAnchor: .point(.trailing), arrowEdge: .trailing) {
                submenu()
                    .onHover { state.pointer(id, area: .popup, inside: $0) }
                    .onKeyPress(.leftArrow) { returnToRow(); return .handled }
                    .onExitCommand(perform: returnToRow)
            }
    }

    private func returnToRow() {
        state.select(nil)
        focused = true
    }
}
