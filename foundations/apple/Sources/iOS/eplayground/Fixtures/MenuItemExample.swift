#if os(iOS)
import SwiftUI
import EIosKit

struct MenuItemExample: View {
    @State private var selection = ""

    var body: some View {
        VStack {
            EMenu("Actions") {
                EMenuItem(Text("Open"), systemImage: "folder") { selection = "Opened" }
                EMenuItem(Text("Review"), systemImage: "exclamationmark.triangle", tone: .warning) {
                    selection = "Review requested"
                }
                EMenuItem(Text("Delete"), systemImage: "trash", role: .destructive) { selection = "Delete requested" }
            }
            Text(selection)
        }
    }
}
#endif
