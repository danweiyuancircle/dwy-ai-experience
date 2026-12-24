#if os(iOS)
import SwiftUI
import EIosKit

/// 标准行与自定义尾部控件共用分组的分隔线与留白。
struct SettingsGroupExample: View {
    @State private var appearance = 0
    @State private var segment = 0
    @State private var enabled = true

    var body: some View {
        ESettingsGroup {
            ESettingsRow.picker(Text("Appearance"), systemImage: "sun", selection: $appearance, options: [
                EDropdownOption(0, Text("Light"), systemImage: "sun"),
                EDropdownOption(1, Text("Dark"), systemImage: "moon"),
            ])
            ESettingsRow.toggle(Text("Preference"), systemImage: "bell",
                                detail: Text("Changes remain local to this demonstration"), isOn: $enabled)
            ESettingsRow.custom(Text("Segment"), systemImage: "sliders-horizontal") {
                EChoicePicker(Text("Segment"), selection: $segment, presentation: .segmented) {
                    Text("First").tag(0)
                    Text("Second").tag(1)
                }
                .labelsHidden()
            }
        }
    }
}
#endif
