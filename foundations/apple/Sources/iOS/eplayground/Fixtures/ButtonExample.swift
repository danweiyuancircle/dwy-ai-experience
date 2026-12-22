#if os(iOS)
import SwiftUI
import EIosKit

/// 独立可复制示例：所有层级、角色、忙碌与禁用。
struct ButtonExample: View {
    let isBusy: Bool
    @State private var count = 0
    @State private var refreshes = 0

    init(isBusy: Bool = false) { self.isBusy = isBusy }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            EButton("Primary action", emphasis: .primary, isBusy: isBusy) { count += 1 }
            EButton("Secondary action", emphasis: .secondary) { count += 1 }
            EButton("Plain action") { count += 1 }
            EButton("Destructive action", role: .destructive) { count += 1 }
            EButton("Disabled action") {}.disabled(true)
            HStack {
                EButton("Add item", systemImage: "plus", iconOnly: true, isBusy: isBusy) { count += 1 }
                EMenu("Options", systemImage: "ellipsis") {
                    Button("Reset") { count = 0 }
                }
                EButton("Delete item", systemImage: "trash", role: .destructive) { count += 1 }
            }
            // 异步动作：按钮自己转圈、忽略连点，结束后恢复。把自己的刷新方法放在闭包里。
            EButton("Refresh", systemImage: "arrow.clockwise") {
                try? await Task.sleep(for: .seconds(1))
                refreshes += 1
            }
            Text("Refresh count: \(refreshes)")
            Text("Action count: \(count)")
        }
    }
}
#endif
