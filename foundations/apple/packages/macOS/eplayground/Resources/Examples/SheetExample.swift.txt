#if os(macOS)
import SwiftUI
import EMacKit

struct SheetExample: View {
    @Environment(\.eControlTheme) private var theme
    private let bundle: Bundle
    @State private var draft: NameDraft?
    @State private var showsSettings = false
    @State private var name = ""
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
                    EInput(Text("Name", bundle: bundle), text: $draft.name)
                        .accessibilityIdentifier("playground.designkit.mac.sheet.name")
                }
            } toolbar: {
                ECopyButton(draft.trimmedName, title: resource("Copy name"), confirmation: resource("Copied"))
                    .disabled(draft.trimmedName.isEmpty)
            } footer: {
                EActionGroup {
                    EButton(resource("Cancel"), role: .cancel) { self.draft = nil }
                        .accessibilityIdentifier("playground.designkit.mac.sheet.cancel")
                    EButton(resource("Save"), emphasis: .primary) {
                        name = draft.trimmedName
                        self.draft = nil
                    }
                    .disabled(!draft.canSave)
                    .keyboardShortcut(.defaultAction)
                    .accessibilityIdentifier("playground.designkit.mac.sheet.save")
                }
                .frame(maxWidth: .infinity, alignment: .trailing)
            }
            .frame(width: 400, height: 240)
        }
        .eBusinessSettingsSheet(isPresented: $showsSettings) {
            BusinessSettingsPanelExample { showsSettings = false }
        }
    }

    private func resource(_ value: String.LocalizationValue) -> LocalizedStringResource {
        LocalizedStringResource(value, bundle: .atURL(bundle.bundleURL))
    }
}

@Observable final class NameDraft: Identifiable {
    private let original: String
    var name: String
    var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }
    var canSave: Bool { !trimmedName.isEmpty && trimmedName != original }

    init(_ name: String) {
        original = name
        self.name = name
    }
}
#endif
