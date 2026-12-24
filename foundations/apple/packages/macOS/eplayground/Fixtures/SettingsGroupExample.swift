#if os(macOS)
import SwiftUI
import EMacKit

/// 独立可复制示例；默认使用应用 bundle，Playground 显式注入其资源 bundle。
struct SettingsGroupExample: View {
    private let bundle: Bundle
    @State private var appearance = 0
    @State private var segment = 0
    @State private var enabled = false

    init(bundle: Bundle = .main) {
        self.bundle = bundle
    }

    var body: some View {
        ESettingsGroup {
            ESettingsRow.picker(Text("Appearance", bundle: bundle), systemImage: "sun", selection: $appearance, options: [
                EDropdownOption(0, Text("Light", bundle: bundle), systemImage: "sun"),
                EDropdownOption(1, Text("Dark", bundle: bundle), systemImage: "moon"),
            ])
            ESettingsRow.toggle(Text("Background work", bundle: bundle), systemImage: "bell",
                                detail: Text("This long explanation wraps and the control moves below the title when space is limited", bundle: bundle), isOn: $enabled)
                .accessibilityIdentifier("playground.designkit.mac.settings-row.control")
            ESettingsRow.custom(Text("Segment", bundle: bundle), systemImage: "sliders-horizontal") {
                EChoicePicker(Text("Segment", bundle: bundle), selection: $segment, presentation: .segmented) {
                    Text("First", bundle: bundle).tag(0)
                    Text("Second", bundle: bundle).tag(1)
                }
                .labelsHidden()
            }
        }
    }
}
#endif
