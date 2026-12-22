#if os(macOS)
import SwiftUI
import EMacKit

/// 独立状态图标使用产品本地化名称，字号和字重由当前主题提供。
struct ImageExample: View {
    var bundle: Bundle = .main

    var body: some View {
        EImage(systemName: "star")
            .accessibilityLabel(Text("Custom icon", bundle: bundle))
    }
}
#endif
