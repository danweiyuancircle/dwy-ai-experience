#if os(macOS)
import SwiftUI
import EMacKit

struct SettingsPageExample: View {
    var body: some View {
        ESettingsPage { EPageHeader(title: Text("Settings")); EInputView("Name", text: .constant("Example")) }.frame(height: 220)
    }
}
#endif
