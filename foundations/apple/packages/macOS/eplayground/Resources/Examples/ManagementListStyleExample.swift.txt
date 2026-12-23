#if os(macOS)
import SwiftUI
import EMacKit

struct ManagementListStyleExample: View {
    var body: some View {
        List { ESettingsRow("Application") { EToggle("Enabled", isOn: .constant(true)) } }
            .modifier(EManagementListStyle()).frame(height: 140)
    }
}
#endif
