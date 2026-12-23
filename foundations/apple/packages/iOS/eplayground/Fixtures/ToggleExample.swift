#if os(iOS)
import SwiftUI
import EIosKit

/// 绑定只表达用户选择，后台提交由调用方管理。
struct ToggleExample: View {
    @State private var notifications = true
    @State private var sync = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            EToggle(isOn: $notifications) { Text("Notifications") }
            EToggle(isOn: $sync) { Text("Background sync") }
            Text(verbatim: "Notifications: \(notifications), sync: \(sync)")
        }
    }
}
#endif
