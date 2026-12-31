#if os(macOS)
import SwiftUI
import EMacKit

/// 内容区和窗口工具栏都将角标悬浮在图标右上角，为 99+ 留出间距。
struct BadgeExample: View {
    var bundle: Bundle = .main

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            HStack(spacing: 32) {
                ForEach([0, 1, 12, 108], id: \.self) { count in
                    EBadge(count: count) { favorite }
                }
            }
            HStack(spacing: 32) {
                EBadge(dot: true) { favorite }
                    .accessibilityValue(Text("Added to favorites", bundle: bundle))
                EBadge(count: 108) { favorite }.eControlPlacement(.toolbar)
            }
            // 角标与标签沿用各自的警告背景和前景色。
            HStack(spacing: 24) {
                EBadge(count: 12, max: 9, tone: .warning) { favorite }
                ETag(Text("Warning", bundle: bundle), tone: .warning, icon: "triangle-alert")
            }
        }
        .padding()
    }

    private var favorite: some View {
        EIcon("star")
            .frame(width: 18, height: 18)
            .accessibilityLabel(Text("Favorite", bundle: bundle))
    }
}
#endif
