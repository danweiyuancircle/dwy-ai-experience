#if os(iOS)
import SwiftUI
import EIosKit

/// 通过 .eAlert 挂载到当前 scene 的视图；关闭后回写 isPresented。
struct AlertExample: View {
    @State private var isPresented = false

    @State private var confirming = false
    @State private var error: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            EButton("Show alert") { isPresented = true }
                .eAlert("Information", isPresented: $isPresented) {
                    Button("Got it", role: .cancel) {}
                } message: { Text("Changes remain local to this demonstration") }
            EButton("Show confirmation") { confirming = true }
                .eAlert("Delete example?", isPresented: $confirming) {
                    Button("Cancel", role: .cancel) {}
                    Button("Delete", role: .destructive) { error = "Example deletion failed." }
                }
                .eAlert(Text("Failure"), error: $error, dismissTitle: Text("Got it"))
            Text(verbatim: "Presented: \(isPresented)")
        }
    }
}
#endif
