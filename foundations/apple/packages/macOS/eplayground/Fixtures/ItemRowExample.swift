#if os(macOS)
import SwiftUI
import EMacKit

struct ItemRowExample: View {
    var body: some View {
        EItemRow { Label("Action", lucide: "file"); Spacer(); EToggle("Enabled", isOn: .constant(true)) }
    }
}
#endif
