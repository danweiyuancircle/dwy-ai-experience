#if os(iOS)
import SwiftUI
import DesignKitIOS

/// 纯图标操作必须提供可访问名称。
struct IconActionExample: View {
    let isBusy: Bool
    @State private var count = 0

    init(isBusy: Bool = false) { self.isBusy = isBusy }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                EIconAction("Add item", systemImage: "plus", isBusy: isBusy) { count += 1 }
                EMenu("Options", systemImage: "ellipsis") {
                    Button("Reset") { count = 0 }
                }
                EButton("Delete item", systemImage: "trash", role: .destructive) { count += 1 }
            }
            Text(verbatim: "Tap count: \(count)")
        }
    }
}
#endif
