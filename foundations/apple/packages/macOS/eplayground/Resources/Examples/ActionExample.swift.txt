#if os(macOS)
import SwiftUI
import EMacKit

/// 由 EDropdown 展示动作，角色与禁用状态由 EAction 声明。
struct ActionExample: View {
    var bundle: Bundle = .main
    @State private var count = 0

    var body: some View {
        VStack {
            EDropdown(Text("Actions", bundle: bundle)) {
                EAction(Text("Run action", bundle: bundle), systemImage: "play") { count += 1 }
                EAction(Text("Disabled action", bundle: bundle), systemImage: "lock") {}.disabled(true)
                Divider()
                EAction(Text("Destructive action", bundle: bundle), systemImage: "trash", role: .destructive) { count = 0 }
            }
            Text("Action count: \(count)", bundle: bundle)
        }
    }
}
#endif
