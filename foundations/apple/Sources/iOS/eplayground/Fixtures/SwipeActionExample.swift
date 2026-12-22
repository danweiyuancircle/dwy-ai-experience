#if os(iOS)
import SwiftUI
import EIosKit

struct SwipeActionExample: View {
    @State private var deleteRequested = false

    var body: some View {
        List {
            Text(deleteRequested ? "Delete requested" : "Swipe to reveal Delete")
                .swipeActions(allowsFullSwipe: false) {
                    ESwipeAction(role: .destructive, action: { deleteRequested = true }) {
                        Label("Delete", systemImage: "trash")
                    }
                }
        }
        .frame(height: 100)
    }
}
#endif
