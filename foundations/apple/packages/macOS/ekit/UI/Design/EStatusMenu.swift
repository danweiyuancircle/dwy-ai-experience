import AppKit
import SwiftUI

/// A single system status item with a SwiftUI menu window. Install it once in the app's scenes.
@MainActor
public struct EMenuBarExtra<Label: View, Content: View>: Scene {
    private let label: () -> Label
    private let content: () -> Content

    public init(@ViewBuilder content: @escaping () -> Content, @ViewBuilder label: @escaping () -> Label) {
        self.content = content
        self.label = label
    }

    public var body: some Scene {
        MenuBarExtra {
            EStatusMenuHost(content: content())
        } label: {
            label()
        }
        .menuBarExtraStyle(.window)
    }
}

/// Closes this status menu without activating another window. Use `perform` for actions that need focus.
@MainActor
public struct EStatusMenuPresentation {
    var closeWindow: @MainActor () -> Void = {}

    public func dismiss() { closeWindow() }

    /// Defers the action until this menu and its child windows have stopped handling the click.
    public func perform(_ action: @escaping @MainActor () async -> Void) {
        dismiss()
        DispatchQueue.main.async {
            Task { @MainActor in await action() }
        }
    }
}

public extension EnvironmentValues {
    /// Presentation belongs to the enclosing status menu, including its submenus.
    var eStatusMenuPresentation: EStatusMenuPresentation {
        get { self[EStatusMenuPresentationKey.self] }
        set { self[EStatusMenuPresentationKey.self] = newValue }
    }
}

private enum EStatusMenuPresentationKey: EnvironmentKey {
    static var defaultValue: EStatusMenuPresentation { EStatusMenuPresentation() }
}

private struct EStatusMenuHost<Content: View>: View {
    let content: Content
    @State private var anchor = EStatusMenuAnchor.View()

    var body: some View {
        let presentation = EStatusMenuPresentation {
            if let window = anchor.window {
                for child in window.childWindows ?? [] { child.orderOut(nil) }
                window.orderOut(nil)
            }
        }
        content
            .environment(\.eStatusMenuPresentation, presentation)
            .background {
                EStatusMenuAnchor(view: anchor)
                    .frame(width: 0, height: 0)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
            .onExitCommand(perform: presentation.dismiss)
    }
}

private struct EStatusMenuAnchor: NSViewRepresentable {
    let view: View

    func makeNSView(context: Context) -> View { view }
    func updateNSView(_ view: View, context: Context) {}

    final class View: NSView {
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            guard let window else { return }
            // This is the menu's hosted content window. The system status-item button has its own window.
            var behavior = window.collectionBehavior
            behavior.subtract([.primary, .auxiliary, .fullScreenPrimary, .fullScreenNone, .moveToActiveSpace])
            behavior.formUnion([.canJoinAllSpaces, .canJoinAllApplications, .fullScreenAuxiliary])
            window.collectionBehavior = behavior
        }
    }
}

/// A footer command. Omitting an item hides it, and an empty footer omits its divider.
@MainActor
public struct EStatusMenuFooterItem: Identifiable {
    public let id: String
    fileprivate let title: String
    fileprivate let symbol: String
    fileprivate let shortcut: KeyboardShortcut?
    fileprivate let shortcutLabel: String?
    fileprivate let action: () -> Void

    public init(id: String, title: String, symbol: String, shortcut: KeyboardShortcut? = nil,
                shortcutLabel: String? = nil, action: @escaping () -> Void) {
        self.id = id
        self.title = title
        self.symbol = symbol
        self.shortcut = shortcut
        self.shortcutLabel = shortcutLabel
        self.action = action
    }

    /// Pass the app's localized title and route to its settings. The menu closes before opening it.
    public static func settings(title: String, id: String = "statusMenu.settings", shortcut: KeyboardShortcut? = nil,
                                shortcutLabel: String? = nil, action: @escaping () -> Void) -> Self {
        Self(id: id, title: title, symbol: "settings", shortcut: shortcut, shortcutLabel: shortcutLabel, action: action)
    }

    /// Uses the application's normal termination path, including its delegate. Supply a custom action if needed.
    public static func quit(title: String = String(localized: "Quit"), id: String = "statusMenu.quit", shortcut: KeyboardShortcut? = nil,
                            shortcutLabel: String? = nil, action: @escaping () -> Void = { NSApp.terminate(nil) }) -> Self {
        Self(id: id, title: title, symbol: "power", shortcut: shortcut, shortcutLabel: shortcutLabel, action: action)
    }
}

/// Stacks a caller's header and body above an optional footer. Apps own scrolling and custom content.
public struct EStatusMenuLayout<Header: View, Content: View>: View {
    @Environment(\.eStatusMenuPresentation) private var presentation
    @Environment(\.eControlTheme) private var theme
    private let footer: [EStatusMenuFooterItem]
    private let header: Header
    private let content: Content

    public init(footer: [EStatusMenuFooterItem] = [.quit()], @ViewBuilder header: () -> Header,
                @ViewBuilder content: () -> Content) {
        self.footer = footer
        self.header = header()
        self.content = content()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            content
            if !footer.isEmpty {
                Divider().overlay(theme.colors.separator)
                VStack(spacing: theme.spacing.inline / 2) {
                    ForEach(footer) { item in
                        EStatusMenuFooterButton(item: item, presentation: presentation)
                    }
                }
                .padding(theme.spacing.fieldLabel)
            }
        }
    }
}

private struct EStatusMenuFooterButton: View {
    let item: EStatusMenuFooterItem
    let presentation: EStatusMenuPresentation

    var body: some View {
        EStatusMenuRow(title: Text(verbatim: item.title), systemImage: item.symbol,
                       shortcutLabel: item.shortcutLabel.map { Text(verbatim: $0) }) {
            presentation.perform { item.action() }
        }
        .keyboardShortcut(item.shortcut)
        .accessibilityIdentifier(item.id)
    }
}

/// 状态菜单内的普通操作或子菜单入口。子菜单绑定和窗口切换由调用方提供。
public struct EStatusMenuRow: View {
    @Environment(\.eControlTheme) private var theme
    @Environment(\.isEnabled) private var enabled
    @State private var hovered = false
    private let title: Text
    private let systemImage: String
    private let subtitle: Text?
    private let isSelected: Bool
    private let showsSubmenu: Bool
    private let shortcutLabel: Text?
    private let action: () -> Void

    /// `isSelected` 用于持续选中，`showsSubmenu` 显示展开标识。快捷键文本需与实际按键绑定一致。
    public init(title: Text, systemImage: String, subtitle: Text? = nil, isSelected: Bool = false,
                showsSubmenu: Bool = false, shortcutLabel: Text? = nil, action: @escaping () -> Void) {
        self.title = title
        self.systemImage = systemImage
        self.subtitle = subtitle
        self.isSelected = isSelected
        self.showsSubmenu = showsSubmenu
        self.shortcutLabel = shortcutLabel
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            HStack(spacing: theme.spacing.controlGroup) {
                Image(lucide: systemImage)
                    .foregroundStyle(theme.colors.secondaryText)
                    .frame(width: theme.iconGlyph + theme.spacing.inline)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: theme.spacing.inline / 2) {
                    title.lineLimit(1)
                    if let subtitle {
                        subtitle.font(theme.typography.caption).foregroundStyle(theme.colors.secondaryText).lineLimit(1)
                    }
                }
                Spacer(minLength: 0)
                if let shortcutLabel {
                    shortcutLabel.foregroundStyle(theme.colors.secondaryText).accessibilityHidden(true)
                }
                if showsSubmenu {
                    Image(lucide: "chevron-right")
                        .font(theme.typography.caption.weight(.semibold)).foregroundStyle(theme.colors.tertiaryText)
                        .accessibilityHidden(true)
                }
            }
            .font(theme.typography.body.weight(.medium))
            .foregroundStyle(enabled ? theme.colors.text : theme.colors.secondaryText)
            .padding(.horizontal, theme.spacing.controlGroup)
            .padding(.vertical, theme.spacing.inline)
            .frame(minHeight: subtitle == nil ? theme.menuRowHeight : theme.menuDetailRowHeight)
            .background((hovered || isSelected) && enabled ? theme.colors.hover : .clear,
                        in: RoundedRectangle(cornerRadius: theme.fieldRadius, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 }
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

public extension EStatusMenuLayout where Header == EmptyView {
    /// Use when the menu has no separate header.
    init(footer: [EStatusMenuFooterItem] = [.quit()], @ViewBuilder content: () -> Content) {
        self.init(footer: footer, header: { EmptyView() }, content: content)
    }
}
