#if os(iOS)
import SwiftUI
import EIosKit

/// 相同操作在正文和悬浮位置使用不同材质。
struct CardExample: View {
    @State private var selected = false

    var body: some View {
        VStack(spacing: 16) {
            ECard { Text("Content card") }
            ECard(action: { selected.toggle() }) {
                Label("Select card", systemImage: selected ? "checkmark.circle.fill" : "circle")
            }
            .eActionSelected(selected)
            ECard(action: { selected.toggle() }) {
                Label("Floating action", systemImage: selected ? "checkmark.circle.fill" : "circle")
            }
            .eActionSelected(selected)
            .eControlPlacement(.floating)
        }
    }
}
#endif
