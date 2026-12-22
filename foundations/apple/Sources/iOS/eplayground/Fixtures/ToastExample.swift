#if os(iOS)
import SwiftUI
import EIosKit

struct ToastExample: View {
    @State private var toast = EToastCenter()

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                EButton("Copied") { toast.show("Copied") }
                EButton("Saved") { toast.show("Saved", tone: .success) }
            }
            HStack {
                EButton("Low disk space") { toast.show("Low disk space", tone: .warning) }
                EButton("Operation failed") { toast.show("Operation failed", tone: .error) }
            }
            HStack {
                EButton("Deleted") { toast.show("Deleted", systemImage: "trash") }
                EButton("Added to favorites") { toast.show("Added to favorites", tone: .success, systemImage: "star.fill") }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.bottom, 80)
        .eToast(toast)
    }

}
#endif
