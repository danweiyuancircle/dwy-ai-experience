import AppKit
import SwiftUI
import EMacPlayground
import EMacUI

/// 主窗口与系统菜单栏共用偏好；设置始终附着在同一个目录窗口。
@main
struct MacControlsGallery: App {
    @Environment(\.openWindow) private var openWindow
    @State private var preferences = EBusinessPreferences()
    @State private var showsSettings = false

    init() {
        _ = EAppLog.bootstrap()
        EThemeManager.shared.configureDefault(.system)
    }

    var body: some Scene {
        Window("Mac Controls", id: "gallery") {
            Group {
                if ProcessInfo.processInfo.arguments.contains("--platform-host-preview") {
                    EPlatformHostPreview()
                } else {
                    EPlayground(openSettings: { showsSettings = true })
                }
            }
            .toolbar {
                Button { showsSettings = true } label: {
                    Label { Text("Settings", bundle: .module) } icon: { Image(systemName: "gearshape") }
                }
            }
            .eBusinessSettingsSheet(isPresented: $showsSettings) {
                EBusinessSettingsPanel(sections: [
                    EBusinessSettingsSection(id: "general", title: Text("General", bundle: .module), systemImage: "gearshape") {
                        EBusinessGeneralSettings(preferences: preferences)
                    },
                    EBusinessSettingsSection(id: "shortcuts", title: Text("Shortcuts", bundle: .module), systemImage: "keyboard") {
                        EBusinessSettingsGroup {
                            EBusinessInfoRow(title: Text("Settings", bundle: .module), value: Text(verbatim: "⌘,"))
                        }
                    },
                    EBusinessSettingsSection(id: "about", title: Text("About", bundle: .module), systemImage: "info.circle") {
                        EBusinessSettingsGroup {
                            EBusinessInfoRow(title: Text("Component library", bundle: .module), value: Text(verbatim: "EMacUI"))
                        }
                    }
                ], onClose: { showsSettings = false })
            }
            .eBusinessPreferences(preferences)
            .onAppear {
                NSApp.setActivationPolicy(.regular)
                if let icon = Bundle.module.url(forResource: "Playground", withExtension: "icns") {
                    NSApp.applicationIconImage = NSImage(contentsOf: icon)
                }
                NSApp.activate()
            }
        }
        .defaultSize(width: 1100, height: 800)
        .commands {
            CommandGroup(replacing: .appSettings) {
                Button { presentGallery(settings: true) } label: { Text("Settings", bundle: .module) }
                    .keyboardShortcut(",", modifiers: .command)
            }
        }

        EStatusMenu {
            EGalleryStatusMenu(preferences: preferences, openGallery: presentGallery)
                .eBusinessPreferences(preferences)
        } label: {
            Label("EMacUI Playground", systemImage: "square.grid.2x2")
        }
    }

    private func presentGallery(settings: Bool) {
        openWindow(id: "gallery")
        NSApp.activate()
        if settings { showsSettings = true }
    }
}

private struct EGalleryStatusMenu: View {
    let preferences: EBusinessPreferences
    let openGallery: (Bool) -> Void
    @Environment(\.eStatusMenuPresentation) private var presentation
    @Environment(\.eControlTheme) private var theme
    @Environment(\.locale) private var locale
    @State private var submenus = EStatusMenuSubmenus<String>()

    var body: some View {
        EStatusMenuLayout(footer: [
            .settings(title: localized("Settings")) { openGallery(true) },
            .quit(title: localized("Quit Playground"))
        ]) {
            Text(verbatim: "EMacUI Playground")
                .font(theme.typography.sectionTitle).padding(theme.spacing.group)
        } content: {
            VStack(spacing: 2) {
                EStatusMenuRow(title: Text("Open Playground", bundle: .module), systemImage: "macwindow") {
                    presentation.perform { openGallery(false) }
                }
                EStatusMenuRow(title: Text("Appearance", bundle: .module), systemImage: "circle.lefthalf.filled",
                               isSelected: submenus.selection == "appearance", showsSubmenu: true) { submenus.select("appearance") }
                .eStatusMenuSubmenu("appearance", in: submenus) {
                    VStack(spacing: 2) {
                        ForEach(ThemeMode.allCases) { mode in
                            let selected = preferences.appearance.mode == mode
                            EStatusMenuRow(title: Text(label(for: mode), bundle: .module),
                                           systemImage: selected ? "checkmark" : mode.symbolName, isSelected: selected) {
                                preferences.appearance.mode = mode
                                submenus.select(nil)
                            }
                        }
                    }
                    .padding(6).frame(width: 176)
                }
            }
            .padding(.horizontal, 6).padding(.bottom, 6)
        }
        .frame(width: 272)
        .onDisappear { submenus.select(nil) }
    }

    private func label(for mode: ThemeMode) -> LocalizedStringKey {
        switch mode {
        case .system: "System"
        case .light: "Light"
        case .dark: "Dark"
        }
    }

    private func localized(_ key: String.LocalizationValue) -> String {
        String(localized: LocalizedStringResource(key, locale: locale, bundle: .atURL(Bundle.module.bundleURL)))
    }
}
