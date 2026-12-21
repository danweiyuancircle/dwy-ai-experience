#if os(macOS)
import SwiftUI
import EMacUI

struct SidebarItemExample: View {
    var body: some View {
        ESidebarItem { Label("Files", systemImage: "folder") }
    }
}
#endif
