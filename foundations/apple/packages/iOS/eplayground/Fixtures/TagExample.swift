#if os(iOS)
import SwiftUI
import EIosKit

/// 分类使用纯文字，状态额外提供可选的 Lucide 图标。
struct TagExample: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                ETag(Text("Information"))
                ETag(Text(verbatim: "Pro"), tone: .primary)
            }
            ETag(Text("Succeeded"), tone: .success, icon: "circle-check")
            ETag(Text("Warning"), tone: .warning, icon: "triangle-alert")
            ETag(Text("Failed"), tone: .error, icon: "circle-alert")
        }
    }
}
#endif
