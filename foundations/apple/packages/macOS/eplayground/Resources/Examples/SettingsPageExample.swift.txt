#if os(macOS)
import SwiftUI
import EMacKit

struct SettingsPageExample: View {
    var bundle: Bundle = .main
    /// SettingsPageExample(properties: true) 展示只读属性。
    var properties = false
    @State private var showingSettings = false
    @State private var appearance = 0
    @State private var language = 0
    @State private var showName = true
    @State private var destination = 0
    @State private var confirm = true
    @State private var retention = 30
    @State private var notify = true
    @State private var sound = false

    var body: some View {
        if properties {
            ESettingsPage(maxContentWidth: 640) {
                EPageHeader(title: Text("Device details", bundle: bundle))
                ESettingsGroup {
                    ESettingsRow.custom { ELabelValue(Text("Device name", bundle: bundle), value: Text(verbatim: "Studio Mac")) }
                    ESettingsRow.custom { ELabelValue(Text("IP address", bundle: bundle), value: Text(verbatim: "192.168.1.12")) }
                    ESettingsRow.custom { ELabelValue(Text("System", bundle: bundle), value: Text(verbatim: "macOS 26")) }
                }
            }
        } else {
            EButton(LocalizedStringResource("Open settings", bundle: .atURL(bundle.bundleURL))) { showingSettings = true }
                .accessibilityIdentifier("playground.settings-page.open")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .eBusinessSettingsSheet(isPresented: $showingSettings) {
                    EBusinessSettingsPanel(sections: sections, onClose: { showingSettings = false })
                }
        }
    }

    // 状态由呈现设置的页面持有，切换分类和重新打开面板时保留用户选择。
    var sections: [EBusinessSettingsSection] {
        [
            EBusinessSettingsSection(id: "general", title: Text("General", bundle: bundle), systemImage: "sliders-horizontal") {
                ESettingsGroup {
                    ESettingsRow.picker(Text("Appearance", bundle: bundle), systemImage: "sun", selection: $appearance, options: [
                        EDropdownOption(0, Text("Follow system", bundle: bundle)),
                        EDropdownOption(1, Text("Light", bundle: bundle)),
                        EDropdownOption(2, Text("Dark", bundle: bundle)),
                    ])
                    ESettingsRow.picker(Text("Language", bundle: bundle), systemImage: "globe", selection: $language, options: [
                        EDropdownOption(0, Text("简体中文", bundle: bundle)),
                        EDropdownOption(1, Text("English", bundle: bundle)),
                        EDropdownOption(2, Text("Follow system", bundle: bundle)),
                    ])
                    ESettingsRow.toggle(Text("Show device name", bundle: bundle), systemImage: "monitor", isOn: $showName)
                }
            },
            EBusinessSettingsSection(id: "transfer", title: Text("File transfer", bundle: bundle), systemImage: "download") {
                ESettingsGroup {
                    ESettingsRow.picker(Text("Save to", bundle: bundle), systemImage: "folder", selection: $destination, options: [
                        EDropdownOption(0, Text("Downloads", bundle: bundle)),
                        EDropdownOption(1, Text("Documents", bundle: bundle)),
                        EDropdownOption(2, Text("Always ask", bundle: bundle)),
                    ])
                    ESettingsRow.toggle(Text("Confirm before receiving", bundle: bundle), systemImage: "shield", isOn: $confirm)
                    ESettingsRow.picker(Text("Keep history", bundle: bundle), systemImage: "history", selection: $retention, options: [
                        EDropdownOption(30, Text("30 days", bundle: bundle)),
                        EDropdownOption(7, Text("7 days", bundle: bundle)),
                        EDropdownOption(0, Text("Never", bundle: bundle)),
                    ])
                }
            },
            EBusinessSettingsSection(id: "notifications", title: Text("Notifications", bundle: bundle), systemImage: "bell") {
                ESettingsGroup {
                    ESettingsRow.toggle(Text("Notify on completion", bundle: bundle), systemImage: "bell", isOn: $notify)
                    ESettingsRow.toggle(Text("Play sound", bundle: bundle), systemImage: "volume-2", isOn: $sound)
                }
            }
        ]
    }
}
#endif
