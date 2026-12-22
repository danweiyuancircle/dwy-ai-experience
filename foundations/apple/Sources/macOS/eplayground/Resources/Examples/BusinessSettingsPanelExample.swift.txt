#if os(macOS)
import SwiftUI
import EMacKit

/// 设置侧栏用本地状态演示。不写用户偏好，也不改本机外观。
struct BusinessSettingsPanelExample: View {
    @State private var language = AppLanguage.system
    @State private var appearance = ThemeMode.system
    @State private var textSize = EBusinessTextSize.standard

    var body: some View {
        EBusinessSettingsPanel(
            title: Text("Settings", bundle: .module),
            sections: [
                EBusinessSettingsSection(id: "general", title: Text("General", bundle: .module), systemImage: "gearshape") {
                    EBusinessGeneralSettings(
                        languages: Array(AppLanguage.allCases),
                        language: $language,
                        appearance: $appearance,
                        textSize: $textSize
                    )
                },
                EBusinessSettingsSection(id: "about", title: Text("About", bundle: .module), systemImage: "info.circle") {
                    EBusinessAboutSettings(bundle: .module)
                }
            ]
        )
    }
}
#endif
