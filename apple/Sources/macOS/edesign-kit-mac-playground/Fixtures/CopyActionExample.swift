#if os(macOS)
import SwiftUI
import DesignKitMac

/// 复制后原位显示对勾，并向 VoiceOver 播报确认文案。
struct CopyActionExample: View {
    var bundle: Bundle = .main

    var body: some View {
        HStack(spacing: 8) {
            Text(verbatim: "192.168.1.2").textSelection(.enabled)
            ECopyAction("192.168.1.2", title: resource("Copy IP address"), confirmation: resource("Copied"))
                .accessibilityIdentifier("playground.designkit.mac.copy-action")
        }
    }

    private func resource(_ value: String.LocalizationValue) -> LocalizedStringResource {
        LocalizedStringResource(value, bundle: .atURL(bundle.bundleURL))
    }
}
#endif
