#if os(macOS)
import AppKit
import StoreKit
import SwiftUI
import EMacUI

/// Stable sidebar and launch identifiers for interactive platform and business capabilities.
enum ECapabilityItem: String, CaseIterable, Identifiable {
    case account, purchase, help, review, sync, shortcuts, permissions, files, windows, logs, cache, formatting

    var id: String { rawValue }
    var title: LocalizedStringKey { LocalizedStringKey(rawValue) }

    var symbol: String {
        switch self {
        case .account: "person.crop.circle"
        case .purchase: "bag"
        case .help: "questionmark.circle"
        case .review: "star"
        case .sync: "arrow.triangle.2.circlepath"
        case .shortcuts: "keyboard"
        case .permissions: "hand.raised"
        case .files: "folder"
        case .windows: "macwindow"
        case .logs: "text.alignleft"
        case .cache: "externaldrive"
        case .formatting: "number"
        }
    }
}

private func capText(_ key: LocalizedStringKey) -> Text {
    Text(key, tableName: "Capabilities", bundle: .module)
}

/// Each destination owns its local inputs; operations that need a service expose their requirements.
struct ECapabilityPreview: View {
    let item: ECapabilityItem

    var body: some View {
        ESettingsPage {
            EPageHeader(title: capText(item.title))
            page.id(item)
        }
    }

    @ViewBuilder private var page: some View {
        switch item {
        case .account: EAccountCapability()
        case .purchase: EPurchaseCapability()
        case .help:
            EHelpCenter(title: capText("Frequently asked questions"), topics: [
                EHelpTopic(id: "settings", title: capText("How do I open settings?"),
                              summary: capText("Use the toolbar gear or press Command–Comma."))
            ], contacts: [
                EFeedbackContact(id: "component", title: capText("Copy library name"), action: .copy("EMacUI"), image: Image(systemName: "doc.on.doc"))
            ])
        case .review: EReviewCapability()
        case .sync:
            EBusinessSyncView(state: SyncState(phase: .localOnly, pendingCount: 0, conflictCount: 0,
                                              lastSuccessfulSync: nil, errorCode: nil))
            capText("Connect a sync coordinator and a remote endpoint to enable synchronization.")
        case .shortcuts: EShortcutCapability()
        case .permissions: EPermissionCapability()
        case .files:
            capText("Save or share a UTF-8 sample file using the system panel.")
            EFileActions(fileName: "playground.txt") { .data(Data("EMacUI Playground\n".utf8)) }
        case .windows: EPlatformHostPreview()
        case .logs: ELogCapability()
        case .cache: ECacheCapability()
        case .formatting: EFormattingCapability()
        }
    }
}

private struct EAccountCapability: View {
    @State private var email = ""

    var body: some View {
        capText("Signing in requires a configured authentication backend. This local check sends no data.")
        EInputView(capText("Example email address"), text: $email)
        if !email.isEmpty {
            capText(EEmailPasswordRules.isValidEmail(email) ? "Valid email format" : "Invalid email format")
        }
    }
}

private struct EPurchaseCapability: View {
    @State private var productID = ""
    @State private var result: Text?

    var body: some View {
        capText("Enter a product ID configured for this app in StoreKit or App Store Connect to look up its price.")
        EInputView(Text(verbatim: "Product ID"), text: $productID)
            .onChange(of: productID) { result = nil }
        EButton(action: {
            let requested = productID
            // The transaction listener belongs to the host. A catalog lookup only needs product metadata.
            do {
                let products = try await Product.products(for: [requested.trimmingCharacters(in: .whitespacesAndNewlines)])
                guard requested == productID else { return }
                result = products.first.map { Text(verbatim: "\($0.displayName) · \($0.displayPrice)") }
                    ?? capText("No matching StoreKit product was returned.")
            } catch {
                if requested == productID { result = Text(verbatim: error.localizedDescription) }
            }
        }) { capText("Look up product") }
        .disabled(productID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        if let result { result }
    }
}

private struct EReviewCapability: View {
    @State private var eligible: Bool?
    private let prompter = EBusinessReviewPrompter(storageKey: "playground.capabilities.review")

    var body: some View {
        capText("Copying the example counts as one completed action. Three actions qualify for a review request, subject to the cooldown. This demo checks eligibility only.")
        EButton(action: {
            guard EPasteboard.copy("EMacUI Playground") else { return }
            eligible = prompter.recordSuccessfulEvent()
        }) { capText("Copy example and check eligibility") }
        if let eligible { capText(eligible ? "Eligible for a request" : "Not eligible yet") }
    }
}

private struct EShortcutCapability: View {
    @State private var store: EBusinessShortcutStore?
    @State private var count = 0
    @State private var failure: String?
    @Environment(\.locale) private var locale

    var body: some View {
        VStack(alignment: .leading) {
            if let store {
                EBusinessShortcutsView(store: store)
                EButton(action: { count += 1 }) { capText("Run example action") }
                    .keyboardShortcut(store.shortcut(for: "run")?.keyboardShortcut)
                LabeledContent { Text(count.formatted()) } label: { capText("Times run") }
            }
            if let failure { Text(verbatim: failure) }
        }
        .task(id: locale) {
            do {
                let title = String(localized: LocalizedStringResource("Run example action", table: "Capabilities",
                                   locale: locale, bundle: .atURL(Bundle.module.bundleURL)))
                store = try EBusinessShortcutStore(actions: [
                    BusinessShortcutAction(id: "run", title: title,
                                           defaultShortcut: BusinessShortcut(key: "k", modifiers: [.command, .shift]))
                ], storageKey: "playground.capabilities.shortcuts")
                failure = nil
            } catch {
                store = nil
                failure = error.localizedDescription
            }
        }
    }
}

private struct EPermissionCapability: View {
    @State private var state: PermissionState?
    @State private var settingsFailed = false
    private let permissions = EMacPermissions()

    var body: some View {
        LabeledContent {
            if let state { capText(LocalizedStringKey(state.rawValue)) }
        } label: { capText("Accessibility permission") }
        EButton(action: refresh) { capText("Read current status") }
        EButton(action: { settingsFailed = !permissions.openSettings(for: .accessibility) }) { capText("Open Accessibility settings") }
        if settingsFailed { capText("The system settings pane could not be opened.") }
        Color.clear.frame(height: 0)
            .onAppear(perform: refresh)
            .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in refresh() }
    }

    private func refresh() { state = permissions.status(for: .accessibility) }
}

private struct ELogCapability: View {
    @State private var result: LocalizedStringKey?

    var body: some View {
        capText("Write one diagnostic entry, then save or share this app’s log archive.")
        if EAppLog.currentConfig != nil {
            EButton(action: {
                EAppLog.info("EMacUI Playground diagnostic")
                EAppLog.flush()
                result = "Diagnostic entry submitted"
            }) { capText("Write diagnostic entry") }
            if let result { capText(result) }
            EFileActions.logs(fileNamePrefix: "EMacUI-Playground")
        } else {
            capText("Initialize the app logger at startup to enable diagnostic logs.")
        }
    }
}

private struct ECacheCapability: View {
    @State private var value = "EMacUI"
    @State private var result: Text?
    // Only this example's key can be cleared, even when embedded in a business app.
    private let cache = EDiskCache(root: FileManager.default.temporaryDirectory.appendingPathComponent("EMacUI-Playground"))
    private let key = "capability-demo"

    var body: some View {
        EInputView(capText("Cache value"), text: $value)
        EActionGroup {
            EButton(action: {
                do {
                    try cache.save(value, namespace: "sample", key: "value", cacheKey: key)
                    result = capText("Saved to disk")
                } catch { result = Text(verbatim: error.localizedDescription) }
            }) { capText("Save") }
            EButton(action: {
                do {
                    let stored = try cache.load(String.self, namespace: "sample", key: "value", cacheKey: key)
                    result = stored.map { Text(verbatim: $0) } ?? capText("No cached value")
                } catch { result = Text(verbatim: error.localizedDescription) }
            }) { capText("Read") }
            EButton(action: {
                do { try cache.clear(cacheKey: key); result = capText("No cached value") }
                catch { result = Text(verbatim: error.localizedDescription) }
            }) { capText("Clear example cache") }
        }
        if let result { result }
    }
}

private struct EFormattingCapability: View {
    @State private var bytes = "1048576"
    @State private var seconds = "125"

    var body: some View {
        EField(capText("Bytes")) { EInputView(capText("Bytes"), text: $bytes) }
        if let value = UInt64(bytes) { Text(verbatim: EByteCount.compact(value)) }
        else { capText("Enter a nonnegative whole number.") }
        EField(capText("Seconds")) { EInputView(capText("Seconds"), text: $seconds) }
        if let value = Int(seconds), value >= 0 { Text(verbatim: ETimeFormat.mmss(value)) }
        else { capText("Enter a nonnegative whole number.") }
    }
}
#endif
