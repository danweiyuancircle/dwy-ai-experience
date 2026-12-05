#if os(iOS)
import SwiftUI
import EIOSUI

struct BlockingProgressOverlayExample: View {
    @State private var isWaiting = false

    var body: some View {
        EButton("Start preview") { isWaiting = true }
            .frame(maxWidth: .infinity, minHeight: 160)
            .accessibilityHidden(isWaiting)
            .overlay {
                if isWaiting {
                    EBlockingProgressOverlay(title: Text("Preparing preview"), progress: 0.45,
                                             cancel: { isWaiting = false }) { Text("Cancel") }
                }
            }
    }
}
#endif
