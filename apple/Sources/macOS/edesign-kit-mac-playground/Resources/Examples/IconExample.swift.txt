#if os(macOS)
import SwiftUI
import DesignKitMac

/// 独立状态图标使用产品本地化名称，字号和字重由当前主题提供。
struct IconExample: View {
    var bundle: Bundle = .main

    var body: some View {
        EIcon(systemName: "star")
            .accessibilityLabel(Text("Custom icon", bundle: bundle))
    }
}
#endif
