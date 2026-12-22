#if os(macOS)
import SwiftUI
import EMacKit

/// 关闭和提交由宿主控制。反馈示例可打开外部应用或复制内容，接入时替换示例渠道。
struct SheetExample: View {
    static var exampleContacts: [EFeedbackContact] {
        [
            .email("help@example.com"), .discord(URL(string: "https://discord.com")!),
            .qqGroup("123456789"), .wechat("AppSupport")
        ]
    }

    @Environment(\.eControlTheme) private var theme
    private let bundle: Bundle
    @State private var draft: NameDraft?
    @State private var showsSettings = false
    @State private var name = ""
    @State private var showDetails = true
    @State private var lastSettingsAction: (section: EBusinessSettingsCategory, title: Text)?
    #if DEBUG
    @State private var unlocksForPreview = false
    #endif

    init(bundle: Bundle = .main) {
        self.bundle = bundle
    }

    var body: some View {
        VStack(alignment: .leading, spacing: theme.spacing.group) {
            EActionGroup {
                EButton(resource("Show sheet")) {
                    draft = NameDraft(name)
                }
                .accessibilityIdentifier("playground.designkit.mac.sheet.show-form")
                EButton(resource("Show business settings")) {
                    lastSettingsAction = nil
                    showsSettings = true
                }
                    .accessibilityIdentifier("playground.designkit.mac.sheet.show-settings")
            }
            if !name.isEmpty {
                Text(verbatim: name).accessibilityIdentifier("playground.designkit.mac.sheet.saved-name")
            }
        }
        .eSheet(item: $draft) { draft in
            @Bindable var draft = draft
            ESheet(title: Text("Edit name", bundle: bundle), onClose: { self.draft = nil }) {
                EField(Text("Name", bundle: bundle)) {
                    EInputView(Text("Name", bundle: bundle), text: $draft.name)
                        .accessibilityIdentifier("playground.designkit.mac.sheet.name")
                }
            } footer: {
                EActionGroup {
                    EButton(resource("Cancel"), role: .cancel) { self.draft = nil }
                        .accessibilityIdentifier("playground.designkit.mac.sheet.cancel")
                    EButton(resource("Save"), emphasis: .primary) {
                        name = draft.name
                        self.draft = nil
                    }
                    .keyboardShortcut(.defaultAction)
                    .accessibilityIdentifier("playground.designkit.mac.sheet.save")
                }
                .frame(maxWidth: .infinity, alignment: .trailing)
            }
            .frame(width: 400, height: 240)
        }
        .eBusinessSettingsSheet(isPresented: $showsSettings, standard: standardSettings)
    }

    private var standardSettings: EBusinessStandardSettings {
        #if DEBUG
        let developer = EBusinessDeveloperSettings(unlockAll: $unlocksForPreview)
        #else
        let developer = EBusinessDeveloperSettings()
        #endif
        return EBusinessStandardSettings(
            general: {
                EBusinessSettingsGroup {
                    ESettingsRow(Text("Show details", bundle: bundle), systemImage: "list.bullet",
                                      isOn: $showDetails)
                }
            },
            shortcuts: {
                EBusinessSettingsGroup {
                    ESettingsRow(Text("Example shortcut", bundle: bundle), systemImage: "command",
                                    value: Text(verbatim: "⇧⌘K"))
                }
            },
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
                )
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

@Observable private final class NameDraft: Identifiable {
    var name: String

    init(_ name: String) { self.name = name }
}
#endif
