#if os(iOS)
import SwiftUI
import DesignKitIOS

/// 独立的状态图标继承主题和前景色，并提供本地化的辅助功能名称。
struct IconExample: View {
    var body: some View {
        EIcon(systemName: "star.fill")
            .accessibilityLabel(Text("Favorite"))
    }
}
#endif
