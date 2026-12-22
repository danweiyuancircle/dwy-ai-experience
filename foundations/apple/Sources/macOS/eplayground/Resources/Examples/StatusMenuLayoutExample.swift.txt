#if os(macOS)
import SwiftUI
import EMacKit

/// 状态菜单内容只展示布局。退出动作不结束应用，方便在 Playground 里反复看。
struct StatusMenuLayoutExample: View {
    @State private var opened = false

    var body: some View {
        EStatusMenuLayout(footer: [
            .settings(title: "Settings") { opened = true },
            .quit(action: { opened = false })
        ]) {
            Text("ADBox")
                .font(.headline)
                .padding(12)
        } content: {
            Text(opened ? "Settings requested" : "Menu content")
                .padding(12)
        }
        .frame(width: 240)
    }
}
#endif
