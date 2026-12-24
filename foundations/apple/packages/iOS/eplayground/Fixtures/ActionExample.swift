#if os(iOS)
import SwiftUI
import EIosKit

struct ActionExample: View {
    @State private var selection = ""

    var body: some View {
        VStack {
            EDropdown("Actions") {
                EAction(Text("Open"), systemImage: "folder") { selection = "Opened" }
                EAction(Text("Review"), systemImage: "triangle-alert", tone: .warning) {
                    selection = "Review requested"
                }
                EAction(Text("Delete"), systemImage: "trash", role: .destructive) { selection = "Delete requested" }
            }
            Text(selection)
        }
    }
}
#endif
