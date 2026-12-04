#if os(macOS)
import AppKit

/// 系统文件分享列表。调用方保留 picker 及原生弱引用的代理，直到本次分享结束。
@MainActor
public final class EFileSharingPicker {
    private let picker: NSSharingServicePicker

    public init(file: URL, delegate: any NSSharingServicePickerDelegate) {
        picker = NSSharingServicePicker(items: [file])
        picker.delegate = delegate
    }

    /// 创建可和系统服务同列展示的动作。系统无法载入指定图标时不提供该动作。
    public static func action(_ title: String, systemImage: String,
                              perform: @escaping () -> Void) -> NSSharingService? {
        guard let image = NSImage(systemSymbolName: systemImage, accessibilityDescription: nil) else { return nil }
        return NSSharingService(title: title, image: image, alternateImage: nil, handler: perform)
    }

    /// 代理收到 AppKit 的 picker 时，可核对回调是否来自本轮展示。
    public func matches(_ sender: NSSharingServicePicker) -> Bool {
        picker === sender
    }

    /// 锚点须已进入窗口；bounds 使用锚点自己的坐标空间。
    public func present(relativeTo bounds: NSRect, of anchor: NSView) {
        picker.show(relativeTo: bounds, of: anchor, preferredEdge: .minY)
    }

    /// 主动结束旧列表，避免旧代理的取消回调影响下一轮。
    public func dismiss() {
        picker.delegate = nil
        picker.close()
    }
}
#endif
