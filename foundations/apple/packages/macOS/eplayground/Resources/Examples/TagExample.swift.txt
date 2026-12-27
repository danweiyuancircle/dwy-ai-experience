#if os(macOS)
import SwiftUI
import EMacKit

/// 分类使用纯文字，状态额外提供可选的 Lucide 图标。
struct TagExample: View {
    var bundle: Bundle = .main

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                ETag(Text("Information", bundle: bundle))
                ETag(Text(verbatim: "Pro"), tone: .primary)
            }
            ETag(Text("Succeeded", bundle: bundle), tone: .success, icon: "circle-check")
            ETag(Text("Warning", bundle: bundle), tone: .warning, icon: "triangle-alert")
            ETag(Text("Failed", bundle: bundle), tone: .error, icon: "circle-alert")
        }
    }
}
#endif
