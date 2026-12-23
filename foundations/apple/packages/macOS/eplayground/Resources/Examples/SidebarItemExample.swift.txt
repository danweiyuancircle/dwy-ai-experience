#if os(macOS)
import SwiftUI
import EMacKit

struct SidebarItemExample: View {
    var body: some View {
        ESidebarItem { Label("Files", systemImage: "folder") }
    }
}
#endif
