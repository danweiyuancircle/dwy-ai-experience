#if os(macOS)
import SwiftUI
import EMacKit

/// 目录预览只修改本地显示状态。主窗口传入应用偏好，关闭由弹窗宿主负责。
package struct BusinessSettingsPanelExample: View {
    private let preferences: EBusinessPreferences?
    private let onClose: (() -> Void)?
    private let bundle = Bundle.module
    static var exampleContacts: [EFeedbackContact] {
        [
            .email("help@example.com"), .discord(URL(string: "https://discord.com")!),
            .qqGroup("123456789"), .wechat("AppSupport")
        ]
    }

    @State private var language = AppLanguage.system
    @State private var appearance = ThemeMode.system
    @State private var textSize = EBusinessTextSize.standard

    @State private var lastSettingsAction: (section: EBusinessSettingsCategory, title: Text)?
    #if DEBUG
    @State private var unlocksForPreview = false
    #endif

    package init(preferences: EBusinessPreferences? = nil, onClose: (() -> Void)? = nil) {
        self.preferences = preferences
        self.onClose = onClose
    }

    package var body: some View {
        #if DEBUG
        let developer = EBusinessDeveloperSettings(unlockAll: $unlocksForPreview)
        #else
        let developer = EBusinessDeveloperSettings()
        #endif
        EBusinessSettingsPanel(standard: standardSettings(developer: developer), onClose: onClose)
    }

    func standardSettings(developer: EBusinessDeveloperSettings) -> EBusinessStandardSettings {
        EBusinessStandardSettings(
            general: {
                if let preferences {
                    EBusinessGeneralSettings(preferences: preferences)
                } else {
                    EBusinessGeneralSettings(
                        languages: Array(AppLanguage.allCases),
                        language: $language,
                        appearance: $appearance,
                        textSize: $textSize
                    )
                }
            },
            shortcuts: { EShortcutCapability() },
            unlock: {
                EBusinessUnlockSettings(status: Text("Preview only", bundle: bundle), openUpgrade: nil,
                                       restore: previewAction("Restore Purchases", in: .unlock))
                actionResult(in: .unlock)
            },
            developer: developer,
            help: {
                EBusinessHelpSettings(
                    help: previewAction("Help", in: .helpFeedback),
                    contacts: Self.exampleContacts,
                    privacy: previewAction("Privacy Policy", in: .helpFeedback)
                ) {
                    if EAppLog.currentConfig != nil {
                        ESettingsRow(Text("Logs", bundle: bundle), systemImage: "square.and.arrow.up") {
                            EFileActions.logs(appName: ProcessInfo.processInfo.processName)
                        }
                    } else {
                        capText("Initialize the app logger at startup to enable diagnostic logs.")
                    }
                }
                actionResult(in: .helpFeedback)
            },
            about: {
                EBusinessAboutSettings(rating: previewAction("Rate this app", in: .about))
                actionResult(in: .about)
            }
        )
    }

    private func previewAction(_ title: String.LocalizationValue, in section: EBusinessSettingsCategory) -> EBusinessSettingsAction {
        let label = Text(resource(title))
        return EBusinessSettingsAction(label) { lastSettingsAction = (section, label) }
    }

    @ViewBuilder private func actionResult(in section: EBusinessSettingsCategory) -> some View {
        if let lastSettingsAction, lastSettingsAction.section == section {
            ELabelValue(lastSettingsAction.title, value: Text("Preview only", bundle: bundle))
        }
    }

    private func resource(_ value: String.LocalizationValue) -> LocalizedStringResource {
        LocalizedStringResource(value, bundle: .atURL(bundle.bundleURL))
    }
}

#endif
