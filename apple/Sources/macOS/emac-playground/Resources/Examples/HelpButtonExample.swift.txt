#if os(macOS)
import SwiftUI
import EMacUI

/// 同一个设置行在普通页面和原生 sheet 中展示各自锚定的帮助。
struct HelpButtonExample: View {
    private let bundle: Bundle
    @State private var showDetails = true
    @State private var showsSheet = false

    init(bundle: Bundle = .main) {
        self.bundle = bundle
    }

    var body: some View {
        VStack(alignment: .leading) {
            settingsRow
            EButton(resource("Show sheet")) { showsSheet = true }
                .accessibilityIdentifier("playground.designkit.mac.help-button.sheet")
        }
        .eSheet(isPresented: $showsSheet) {
            ESheet(title: Text("Show details", bundle: bundle), onClose: { showsSheet = false }) {
                settingsRow
            } footer: { EmptyView() }
            .frame(width: 340, height: 160)
        }
    }

    private var settingsRow: some View {
        HStack {
            ESwitch(Text("Show details", bundle: bundle), isOn: $showDetails)
            EHelpButton(resource("About showing details"),
                        message: resource("Displays additional information below each item."))
                .accessibilityIdentifier("playground.designkit.mac.help-button.trigger")
        }
    }

    private func resource(_ value: String.LocalizationValue) -> LocalizedStringResource {
        LocalizedStringResource(value, bundle: .atURL(bundle.bundleURL))
    }
}
#endif
