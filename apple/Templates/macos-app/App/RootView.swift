import SwiftUI
import BusinessKitMac
import PurchaseCore
import StoreKit
import DesignCore
import DesignKitMac
import L10nKit
import LogKit

// MARK: - ① App 层 · 根路由

struct RootView: View {
    @Environment(LocalizationManager.self) private var localization
    @Environment(\.requestReview) private var requestReview
    @Environment(\.eControlTheme) private var controlTheme
    @Environment(LifetimeStore.self) private var store
    @State private var showSettings = false
    @State private var showPaywall = false
    @State private var openPaywallAfterSettings = false
    @State private var shortcuts = Result {
        try BusinessShortcutStore(actions: [
            BusinessShortcutAction(id: "openSettings", title: loc("settings_title"))
        ], storageKey: "settings.shortcuts")
    }

    var body: some View {
        // loc() 0.2.0 不登记 Observation；读 language 才能让切语言当场重绘。
        let _ = localization.language
        NavigationStack {
            VStack(spacing: controlTheme.spacing.group) {
                Text(loc("home_title"))
                    .font(controlTheme.typography.pageTitle)
                    .foregroundStyle(controlTheme.colors.text)
                Text(loc("home_subtitle"))
                    .font(controlTheme.typography.secondary)
                    .foregroundStyle(controlTheme.colors.secondaryText)
                    .multilineTextAlignment(.center)
                Button(loc("settings_title")) { showSettings = true }
                .keyboardShortcut((try? shortcuts.get())?.shortcut(for: "openSettings")?.keyboardShortcut)
                .buttonStyle(.borderedProminent)
                .scalePress()
            }
            .padding(controlTheme.spacing.pageInset)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(controlTheme.colors.background)
            .navigationTitle(loc("home_title"))
        }
        .businessSettingsSheet(isPresented: $showSettings, onDismiss: {
            if openPaywallAfterSettings {
                openPaywallAfterSettings = false
                showPaywall = true
            }
        }) {
            switch shortcuts {
            case .success(let store):
                SettingsView(shortcuts: store) {
                    openPaywallAfterSettings = true
                    showSettings = false
                }
            case .failure(let error):
                EContentState(.failure, title: Text(verbatim: error.localizedDescription)) {
                    Button(loc("common_close")) { showSettings = false }
                }
            }
        }
        .macPaywall(isPresented: $showPaywall, configuration: PaywallConfiguration.make(locale: localization.locale),
                    store: MacPaywallStore(lifetimeStore: store))
        .onAppear {
            AppLog.logger(category: "ui").info("RootView appear")
            ReviewPrompt.recordLaunch(requestReview: requestReview)
        }
    }
}
