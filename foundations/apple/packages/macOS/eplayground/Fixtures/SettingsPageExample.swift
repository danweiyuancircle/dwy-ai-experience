#if os(macOS)
import SwiftUI
import EMacKit

struct SettingsPageExample: View {
    var bundle: Bundle = .main
    /// SettingsPageExample(properties: true) 展示只读属性。
    var properties = false
    @State private var appearance = 0
    @State private var enabled = false

    var body: some View {
        ESettingsPage(maxContentWidth: 640) {
            if properties {
                EPageHeader(title: Text("Device details", bundle: bundle))
                ESettingsGroup {
                    ESettingsRow.custom { ELabelValue(Text("Device name", bundle: bundle), value: Text(verbatim: "Studio Mac")) }
                    ESettingsRow.custom { ELabelValue(Text("IP address", bundle: bundle), value: Text(verbatim: "192.168.1.12")) }
                    ESettingsRow.custom { ELabelValue(Text("System", bundle: bundle), value: Text(verbatim: "macOS 26")) }
                }
            } else {
                preferences
            }
        }
    }

    @ViewBuilder private var preferences: some View {
        EPageHeader(title: Text("Settings", bundle: bundle))
        ESettingsGroup {
            ESettingsRow.picker(Text("Appearance", bundle: bundle), systemImage: "sun", selection: $appearance, options: [
                EDropdownOption(0, Text("Light", bundle: bundle), systemImage: "sun"),
                EDropdownOption(1, Text("Dark", bundle: bundle), systemImage: "moon"),
            ])
        }
        ESettingsGroup {
            ESettingsRow.toggle(Text("Background work", bundle: bundle), systemImage: "bell", isOn: $enabled)
        }
    }
}
#endif
