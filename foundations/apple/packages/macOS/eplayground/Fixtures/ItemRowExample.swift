#if os(macOS)
import SwiftUI
import EMacKit

struct ItemRowExample: View {
    var body: some View {
        EItemRow { Label("Action", systemImage: "doc"); Spacer(); EToggle("Enabled", isOn: .constant(true)) }
    }
}
#endif
