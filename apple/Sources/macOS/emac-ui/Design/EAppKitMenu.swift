#if os(macOS)
import AppKit

/// 给 AppKit 响应者创建原生菜单，保留系统的目标派发和操作可用性检查。
@MainActor
public enum EAppKitMenu {
    /// 描述一个原生菜单项。标题由调用方本地化，action 交给菜单的 target 处理。
    public struct Item {
        fileprivate let title: String
        fileprivate let action: Selector
        fileprivate let keyEquivalent: String
        fileprivate let systemImage: String?

        /// keyEquivalent 使用 AppKit 的按键语义。空字符串表示无快捷键。
        public init(_ title: String, action: Selector, keyEquivalent: String = "", systemImage: String? = nil) {
            self.title = title
            self.action = action
            self.keyEquivalent = keyEquivalent
            self.systemImage = systemImage
        }
    }

    /// 复制已有系统菜单，再追加调用方的操作。AppKit 弱引用 target，调用方须持有它直到菜单关闭。
    public static func make(_ items: [Item], target: AnyObject, appendingTo inheritedMenu: NSMenu? = nil) -> NSMenu {
        let menu = inheritedMenu?.copy() as? NSMenu ?? NSMenu()
        if !menu.items.isEmpty && !items.isEmpty {
            menu.addItem(.separator())
        }
        for item in items {
            let entry = menu.addItem(withTitle: item.title, action: item.action, keyEquivalent: item.keyEquivalent)
            if let systemImage = item.systemImage {
                entry.image = NSImage(systemSymbolName: systemImage, accessibilityDescription: nil)
            }
            entry.target = target
        }
        return menu
    }
}
#endif
