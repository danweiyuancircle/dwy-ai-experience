import EMacUI
import BizFoundation
import StoreKit
import SwiftUI

/// 配置本产品的权益和联系渠道，布局与键盘录入使用共享库。
struct SettingsView: View {
    let shortcuts: EBusinessShortcutStore
    let openPaywall: () -> Void
    @Environment(EBusinessPreferences.self) private var preferences
    @Environment(ELocalizationManager.self) private var localization
    @Environment(ELifetimeStore.self) private var store
    @Environment(\.requestReview) private var requestReview
    @Environment(\.openURL) private var openURL
    @Environment(\.dismiss) private var dismiss
    @State private var restoreError: String?
    @State private var isRestoring = false

    var body: some View {
        let config = EBusinessStandardSettings(
            preferences: preferences,
            shortcuts: shortcuts,
            unlock: EBusinessUnlockSettings(
                status: Text(verbatim: loc(store.isPurchased ? "settings_unlock_owned" : "settings_unlock_hint")),
                openUpgrade: store.isPurchased ? nil : openPaywall,
                restore: EBusinessSettingsAction(Text(verbatim: loc("store_restore"))) {
                    Task { await restore() }
                }
            ),
            developer: developer,
            help: EBusinessHelpSettings(
                feedback: EBusinessSettingsAction(Text(verbatim: loc("settings_feedback")), perform: sendFeedback),
                privacy: EBusinessSettingsAction(Text(verbatim: loc("settings_privacy"))) {
                    if let url = AppConfig.privacyURL(localeIdentifier: localization.locale.identifier) { openURL(url) }
                },
                additionalRows: {
                    ESettingsRow(Text(verbatim: loc("settings_export_diagnostics")), systemImage: "square.and.arrow.up") {
                        EFileActions.logs(appName: "__APP_NAME__")
                    }
                }
            ),
            about: EBusinessAboutSettings(rating: EBusinessSettingsAction(Text(verbatim: loc("settings_rate"))) {
                if let url = AppConfig.writeReviewURL { openURL(url) } else { requestReview() }
            })
        )
        EBusinessSettingsPanel(standard: config, onClose: { dismiss() })
            .onAppear { store.startIfNeeded() }
            .alert(loc("store_err_title"), isPresented: Binding(
                get: { restoreError != nil },
                set: { if !$0 { restoreError = nil } }
            )) {
                Button(loc("common_ok"), role: .cancel) {}
            } message: { Text(verbatim: restoreError ?? "") }
    }

    private var developer: EBusinessDeveloperSettings {
        #if DEBUG
        @Bindable var store = store
        return EBusinessDeveloperSettings(unlockAll: $store.debugUnlockAll)
        #else
        return EBusinessDeveloperSettings()
        #endif
    }

    private func restore() async {
        guard !isRestoring else { return }
        isRestoring = true
        defer { isRestoring = false }
        do { try await store.restore() }
        catch { restoreError = error.localizedDescription }
    }

    private var versionText: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? "—"
        let build = info?["CFBundleVersion"] as? String ?? "—"
        return "\(short) (\(build))"
    }

    private var appDisplayName: String {
        (Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String)
            ?? (Bundle.main.object(forInfoDictionaryKey: "CFBundleName") as? String)
            ?? "__APP_NAME__"
    }

    /// 拉起系统邮箱，主题/正文预填 App 名和版本。没装邮箱时由系统自己提示。
    private func sendFeedback() {
        let subject = String(format: loc("feedback_mail_subject"), appDisplayName)
        let body = String(format: loc("feedback_mail_body"), appDisplayName, versionText)
        if let url = AppConfig.feedbackMailtoURL(subject: subject, body: body) {
            openURL(url)
        }
    }
}
