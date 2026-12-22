#if os(macOS)
import AppKit

/// 系统剪贴板写入。先清空再写，避免上一次的富文本或文件类型残留后被粘贴方优先读取。
public enum EPasteboard {
    /// 返回系统写入结果。只有返回 true 时才能提示复制成功。
    @MainActor
    @discardableResult
    public static func copy(_ text: String, to pasteboard: NSPasteboard = .general) -> Bool {
        pasteboard.clearContents()
        return pasteboard.setString(text, forType: .string)
    }
}
#endif
