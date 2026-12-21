#if os(iOS)
import UIKit

/// 系统剪贴板写入。整体替换内容，与 Mac 的先清空再写语义一致。
public enum EPasteboard {
    @MainActor
    public static func copy(_ text: String) {
        UIPasteboard.general.string = text
    }
}
#endif
