import AppKit
import ESharedCore
import EMacUI
import Carbon.HIToolbox
import SwiftUI
import ESync

@main
struct MacBusinessGallery: App {
    fileprivate static let mainWindow = EMainWindow(id: "business")
    @NSApplicationDelegateAdaptor(GalleryDockDelegate.self) private var dockDelegate
    @State private var preferences = EBusinessPreferences()
    @State private var shortcuts = Result { try makeGalleryShortcuts() }
    @State private var account = makeGalleryAccount()
    @State private var globalHotkey: EMacGlobalHotkey?

    init() {
        let logs = FileManager.default.temporaryDirectory.appendingPathComponent("MacBusinessGallery-Logs", isDirectory: true)
        EAppLog.bootstrap(config: LogConfig(subsystem: "com.dwy.mac-business-gallery", directoryURL: logs, alsoLogToConsole: false))
        EAppLog.info("Mac business component gallery opened.")
    }

    var body: some Scene {
        Window("Mac Business Kit", id: Self.mainWindow.identifier.rawValue) {
            BusinessGalleryHome(preferences: preferences, shortcuts: shortcuts, account: account,
                                globalHotkey: $globalHotkey, installOpenAction: dockDelegate.installOpenAction)
                .eBusinessPreferences(preferences)
                .background { Self.mainWindow.marker }
                .onAppear {
                    NSApp.setActivationPolicy(.regular)
                    NSApp.activate()
                }
        }
        .defaultSize(width: 800, height: 600)
        .commands { GalleryWindowCommands() }

        Settings {
            gallerySettings(preferences: preferences, shortcuts: shortcuts, account: account)
                .eBusinessPreferences(preferences)
                .background { ESettingsWindowChrome().frame(width: 0, height: 0) }
        }
    }
}

@MainActor
private final class GalleryDockDelegate: NSObject, NSApplicationDelegate {
    private var openMain: (() -> Void)?

    func installOpenAction(_ action: @escaping () -> Void) {
        openMain = action
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        guard let openMain else { return true }
        return MacBusinessGallery.mainWindow.handleDockReopen(in: sender, hasVisibleWindows: flag, open: openMain)
    }
}

private struct GalleryWindowCommands: Commands {
    @Environment(\.openWindow) private var openWindow

    var body: some Commands {
        CommandGroup(after: .windowList) {
            Button("Show Gallery") {
                let main = MacBusinessGallery.mainWindow
                main.show { openWindow(id: main.identifier.rawValue) }
            }
        }
    }
}

private struct BusinessGalleryHome: View {
    @Environment(\.openWindow) private var openWindow
    let preferences: EBusinessPreferences
    let shortcuts: Result<EBusinessShortcutStore, any Error>
    let account: EAuthSessionStore
    @Binding var globalHotkey: EMacGlobalHotkey?
    let installOpenAction: (@escaping () -> Void) -> Void
    @State private var hotkeyError: Text?
    @State private var showSettings = false
    @State private var showHelp = false
    @State private var showForm = false
    @State private var showPaywall = false
    @State private var purchasedProducts: Set<String> = []
    @State private var purchaseMessage: Text?
    @State private var note = ""
    @State private var review = EBusinessReviewPrompter(storageKey: "demo.review", minimumSuccessfulEvents: 3, cooldown: 60)
    @State private var reviewMessage: Text?

    var body: some View {
        ESettingsPage(maxContentWidth: 640) {
            EPageHeader(
                title: Text("Mac Business Kit"),
                subtitle: Text("Shared settings and business flows")
            )
            ECard {
                ESettingsRow(Text("Settings")) {
                    EButton("Open Sheet") { showSettings = true }
                }
                Divider()
                ESettingsRow(Text("Demo Purchase"), detail: purchaseMessage) {
                    EButton("Open Paywall") { showPaywall = true }
                }
                Divider()
                ESettingsRow(Text("Help and Feedback")) {
                    EButton("Open Help") { showHelp = true }
                }
                Divider()
                ESettingsRow(Text("File Actions")) {
                    EMacFileActions(fileName: "example.txt") { .data(Data("Example export\n".utf8)) }
                }
                Divider()
                ESettingsRow(Text("Diagnostics")) {
                    EMacFileActions.logs(fileNamePrefix: "MacBusinessGallery")
                }
                Divider()
                ESettingsRow(Text("Form Sheet and Shortcut")) {
                    EButton("Open Form") { showForm = true }
                        .keyboardShortcut((try? shortcuts.get())?.shortcut(for: "show-form")?.keyboardShortcut)
                }
                Divider()
                ESettingsRow(Text("Global Gallery Shortcut"), detail: hotkeyError) {
                    EButton(globalHotkey == nil ? "Enable ⌃⌥⇧⌘J" : "Disable Shortcut") { toggleGlobalHotkey() }
                }
                Divider()
                ESettingsRow(Text("Review Eligibility"), detail: reviewMessage) {
                    EButton("Record Action") {
                        reviewMessage = review.recordSuccessfulEvent()
                            ? Text("Eligible to request a rating") : Text("Action recorded")
                    }
                }
            }
        }
        .onAppear {
            let open = openWindow
            let id = MacBusinessGallery.mainWindow.identifier.rawValue
            installOpenAction { open(id: id) }
        }
        .sheet(isPresented: $showSettings) {
            gallerySettings(preferences: preferences, shortcuts: shortcuts, account: account,
                            onClose: { showSettings = false })
        }
        .sheet(isPresented: $showHelp) {
            EMacHelpCenter(
                title: Text("Gallery Help"),
                topics: [
                    EMacHelpTopic(id: "privacy", title: Text("What does this example store?"),
                                 summary: Text("Appearance and shortcut settings are saved locally. Account and purchases are simulated.")),
                ],
                contacts: [
                    EMacFeedbackContact(id: "reference", title: Text("Copy Example Reference"), action: .copy("gallery-example")),
                ],
                onClose: { showHelp = false }
            )
            .frame(minWidth: 480, minHeight: 420)
        }
        .sheet(isPresented: $showForm) {
            ESheet(title: Text("Example Form"), onClose: { showForm = false }) {
                ECard {
                    ESettingsRow(Text("Note")) { ETextField(Text("Note"), text: $note) }
                }
            } footer: {
                HStack {
                    Spacer()
                    EButton("Done", emphasis: .primary) { showForm = false }
                        .keyboardShortcut(.defaultAction)
                }
            }
            .frame(width: 460, height: 320)
        }
        .eMacPaywall(
            isPresented: $showPaywall,
            configuration: EMacPaywallConfiguration(
                title: "Unlock the Preview",
                subtitle: "This is a local simulation. No payment will be made.",
                plans: [
                    EMacPaywallPlan(id: "annual", title: "Annual", detail: "Simulated subscription", isRecommended: true, billing: .annual),
                    EMacPaywallPlan(id: "monthly", title: "Monthly", detail: "Simulated subscription", billing: .monthly),
                    EMacPaywallPlan(id: "lifetime", title: "Lifetime", detail: "Simulated one-time purchase", billing: .lifetime),
                ],
                features: [EMacPaywallFeature(title: "Export files", free: "Limited", paid: "Included")]
            ),
            store: EPurchaseStore(
                snapshot: { EPurchaseSnapshot(prices: ["annual": "$9.99", "monthly": "$0.99", "lifetime": "$14.99"],
                                              purchasedProductIDs: purchasedProducts) },
                load: {},
                purchase: { product in
                    purchasedProducts.insert(product)
                    return .purchased
                },
                restore: {}
            ),
            onUnlocked: { _ in purchaseMessage = Text("Simulated purchase completed") }
        )
    }

    private func toggleGlobalHotkey() {
        hotkeyError = nil
        if let globalHotkey {
            globalHotkey.invalidate()
            self.globalHotkey = nil
            return
        }
        let open = openWindow
        let main = MacBusinessGallery.mainWindow
        do {
            globalHotkey = try EMacGlobalHotkey(keyCode: UInt16(kVK_ANSI_J), modifiers: [.control, .option, .shift, .command]) {
                main.show { open(id: main.identifier.rawValue) }
            }
        } catch {
            hotkeyError = Text("Could not register the global shortcut.")
        }
    }
}

@MainActor
private func gallerySettings(
    preferences: EBusinessPreferences,
    shortcuts: Result<EBusinessShortcutStore, any Error>,
    account: EAuthSessionStore,
    onClose: (() -> Void)? = nil
) -> some View {
    EBusinessSettingsPanel(sections: [
        EBusinessSettingsSection(id: "general", title: Text("General"), systemImage: "slider.horizontal.3") {
            EBusinessGeneralSettings(preferences: preferences)
        },
        EBusinessSettingsSection(id: "shortcuts", title: Text("Shortcuts"), systemImage: "command") {
            switch shortcuts {
            case .success(let store): EBusinessShortcutsView(store: store)
            case .failure: EContentState(.failure, title: Text("Shortcuts could not be initialized")) { EmptyView() }
            }
        },
        EBusinessSettingsSection(id: "account", title: Text("Account and Sync"), systemImage: "person.crop.circle") {
            EBusinessAccountView(session: account, signIn: { try await account.signIn() })
            EBusinessSyncView(state: SyncState(phase: .localOnly, pendingCount: 0, conflictCount: 0,
                                              lastSuccessfulSync: nil, errorCode: nil))
        },
        EBusinessSettingsSection(id: "about", title: Text("About"), systemImage: "info.circle") {
            EBusinessAboutSettings()
        },
    ], onClose: onClose)
}

@MainActor
private func makeGalleryShortcuts() throws -> EBusinessShortcutStore {
    try EBusinessShortcutStore(actions: [
        BusinessShortcutAction(
            id: "show-form", title: "Open Example Form",
            defaultShortcut: BusinessShortcut(key: "k", modifiers: [.command, .shift])
        ),
    ], storageKey: "demo.shortcuts")
}
