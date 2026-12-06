import AppKit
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
    @State private var exportError: String?
    @State private var isExporting = false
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
                    EBusinessNavRow(systemImage: "square.and.arrow.up", title: Text(verbatim: loc("settings_export_logs")),
                                   action: exportLogs)
                        .disabled(isExporting)
                }
            ),
            about: EBusinessAboutSettings(rating: EBusinessSettingsAction(Text(verbatim: loc("settings_rate"))) {
                if let url = AppConfig.writeReviewURL { openURL(url) } else { requestReview() }
            })
        )
        EBusinessSettingsPanel(standard: config, onClose: { dismiss() })
            .onAppear { store.startIfNeeded() }
            .alert(loc(exportError == nil ? "store_err_title" : "settings_export_logs_failed"),
                   isPresented: Binding(get: { exportError != nil || restoreError != nil }, set: { shown in
                       if !shown { exportError = nil; restoreError = nil }
                   })) {
                Button(loc("common_ok"), role: .cancel) {}
            } message: { Text(verbatim: exportError ?? restoreError ?? "") }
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

    private func exportLogs() {
        isExporting = true
        defer { isExporting = false }
        do {
            let name = ELogExport.makeFileName(prefix: "__APP_NAME__")
            let url = try ELogExport.exportZip(fileName: name)
            presentMacShare(url: url)
            EAppLog.logger(category: "settings").info("log export ready: \(url.lastPathComponent)")
        } catch {
            exportError = error.localizedDescription
            EAppLog.logger(category: "settings").error("log export failed: \(error.localizedDescription)")
        }
    }

    /// 系统分享面板；无 key window 时退回在 Finder 中显示 zip。
    private func presentMacShare(url: URL) {
        guard let window = NSApp.keyWindow ?? NSApp.windows.first,
              let contentView = window.contentView
        else {
            NSWorkspace.shared.activateFileViewerSelecting([url])
            return
        }
        let picker = NSSharingServicePicker(items: [url])
        let rect = NSRect(
            x: contentView.bounds.midX,
            y: contentView.bounds.midY,
            width: 1,
            height: 1
        )
        picker.show(relativeTo: rect, of: contentView, preferredEdge: .minY)
    }
}
