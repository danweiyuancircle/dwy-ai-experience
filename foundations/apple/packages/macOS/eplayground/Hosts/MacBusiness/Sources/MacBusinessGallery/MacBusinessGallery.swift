import AppKit
import EMacKit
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
    @State private var globalHotkey: EGlobalHotkey?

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
        .defaultLaunchBehavior(CommandLine.arguments.contains("--files") ? .suppressed : .automatic)
        .commands { GalleryWindowCommands() }

        Window("文件浏览器 · 临时示例", id: "files") {
            GalleryFileWindow(provider: dockDelegate.files)
                .eBusinessPreferences(preferences)
                .onAppear {
                    NSApp.setActivationPolicy(.regular)
                    NSApp.activate()
                    EAppLog.info("File browser gallery opened.")
                }
        }
        .defaultSize(width: 920, height: 640)
        .defaultLaunchBehavior(.suppressed)

        Settings {
            gallerySettings(preferences: preferences, shortcuts: shortcuts, account: account)
                .eBusinessPreferences(preferences)
                .background { ESettingsWindowChrome().frame(width: 0, height: 0) }
        }
    }
}

@MainActor
private final class GalleryDockDelegate: NSObject, NSApplicationDelegate {
    let files = GalleryFiles()
    private var openMain: (() -> Void)?

    func applicationDidFinishLaunching(_ notification: Notification) {
        guard CommandLine.arguments.contains("--files") else { return }
        NSApp.setActivationPolicy(.regular)
        let window = NSWindow(contentViewController: NSHostingController(rootView: GalleryFileWindow(provider: files)))
        window.title = "文件浏览器 · 临时示例"
        window.setContentSize(NSSize(width: 920, height: 640))
        window.center()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate()
    }

    func applicationWillTerminate(_ notification: Notification) {
        files.cleanUp()
    }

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
    @Binding var globalHotkey: EGlobalHotkey?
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
            ESettingsGroup {
                ESettingsRow.custom(Text("Settings")) {
                    EButton("Open Sheet") { showSettings = true }
                }
                ESettingsRow.custom(Text("Demo Purchase"), detail: purchaseMessage) {
                    EButton("Open Paywall") { showPaywall = true }
                }
                ESettingsRow.custom(Text("Help and Feedback")) {
                    EButton("Open Help") { showHelp = true }
                }
                ESettingsRow.custom(Text("文件浏览器"), detail: Text("临时示例目录，退出后清除")) {
                    EButton("打开文件浏览器") { openWindow(id: "files") }
                }
                ESettingsRow.custom(Text("File Actions")) {
                    EFileActions(fileName: "example.txt") { .data(Data("Example export\n".utf8)) }
                }
                ESettingsRow.custom {
                    EFileActions.logs(appName: "MacBusinessGallery", settingsTitle: Text("Diagnostics"))
                }
                ESettingsRow.custom(Text("Form Sheet and Shortcut")) {
                    EButton("Open Form") { showForm = true }
                        .keyboardShortcut((try? shortcuts.get())?.shortcut(for: "show-form")?.keyboardShortcut)
                }
                ESettingsRow.custom(Text("Global Gallery Shortcut"), detail: hotkeyError) {
                    EButton(globalHotkey == nil ? "Enable ⌃⌥⇧⌘J" : "Disable Shortcut") { toggleGlobalHotkey() }
                }
                ESettingsRow.custom(Text("Review Eligibility"), detail: reviewMessage) {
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
            EHelpCenter(
                title: Text("Gallery Help"),
                topics: [
                    EHelpTopic(id: "privacy", title: Text("What does this example store?"),
                                 summary: Text("Appearance and shortcut settings are saved locally. Account and purchases are simulated.")),
                ],
                contacts: [
                    .email("help@example.com"), .discord(URL(string: "https://discord.com")!),
                    .qqGroup("123456789"), .wechat("AppSupport")
                ],
                onClose: { showHelp = false }
            )
            .frame(minWidth: 480, minHeight: 420)
        }
        .sheet(isPresented: $showForm) {
            ESheet(title: Text("Example Form"), onClose: { showForm = false }) {
                ECard {
                    ESettingsRow.input(Text("Note"), text: $note)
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
        .ePaywall(
            isPresented: $showPaywall,
            configuration: EPaywallConfiguration(
                title: "Unlock the Preview",
                subtitle: "This is a local simulation. No payment will be made.",
                plans: [
                    EPaywallPlan(id: "annual", title: "Annual", detail: "Simulated subscription", isRecommended: true, billing: .annual),
                    EPaywallPlan(id: "monthly", title: "Monthly", detail: "Simulated subscription", billing: .monthly),
                    EPaywallPlan(id: "lifetime", title: "Lifetime", detail: "Simulated one-time purchase", billing: .lifetime),
                ],
                features: [EPaywallFeature(title: "Export files", free: "Limited", paid: "Included")]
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
            globalHotkey = try EGlobalHotkey(keyCode: UInt16(kVK_ANSI_J), modifiers: [.control, .option, .shift, .command]) {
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
        EBusinessSettingsSection(id: "general", title: Text("General"), systemImage: "sliders-horizontal") {
            EBusinessGeneralSettings(preferences: preferences)
        },
        EBusinessSettingsSection(id: "shortcuts", title: Text("Shortcuts"), systemImage: "command") {
            switch shortcuts {
            case .success(let store): EBusinessShortcutsView(store: store)
            case .failure: EStateView(.failure, title: Text("Shortcuts could not be initialized"))
            }
        },
        EBusinessSettingsSection(id: "account", title: Text("Account and Sync"), systemImage: "circle-user") {
            EBusinessAccountView(session: account, signIn: { try await account.signIn() })
            EBusinessSyncView(state: SyncState(phase: .localOnly, pendingCount: 0, conflictCount: 0,
                                              lastSuccessfulSync: nil, errorCode: nil))
        },
        EBusinessSettingsSection(id: "about", title: Text("About"), systemImage: "info") {
            EBusinessAboutSettings()
        },
    ], onClose: onClose)
}

@MainActor
private func makeGalleryShortcuts() throws -> EBusinessShortcutStore {
    try EBusinessShortcutStore(actions: [
        EBusinessShortcutAction(
            id: "show-form", title: "Open Example Form",
            defaultShortcut: EBusinessShortcut(key: "k", modifiers: [.command, .shift])
        ),
    ], storageKey: "demo.shortcuts")
}
