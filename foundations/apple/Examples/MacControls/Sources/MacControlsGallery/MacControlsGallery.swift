import AppKit
import SwiftUI
import EMacPlayground
import EMacKit

/// 主窗口与系统菜单栏共用偏好；设置始终附着在同一个目录窗口。
@main
struct MacControlsGallery: App {
    @Environment(\.openWindow) private var openWindow
    @State private var preferences = EBusinessPreferences()
    @State private var showsSettings = false

    init() {
        _ = EAppLog.bootstrap()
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
                            ESettingsRow(Text("Settings", bundle: .module), value: Text(verbatim: "⌘,"))
                        }
                    },
                    EBusinessSettingsSection(id: "about", title: Text("About", bundle: .module), systemImage: "info.circle") {
                        EBusinessSettingsGroup {
                            ESettingsRow(Text("Component library", bundle: .module), value: Text(verbatim: "EMacKit"))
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

        EMenuBarExtra {
            EGalleryStatusMenu(preferences: preferences, openGallery: presentGallery)
                .eBusinessPreferences(preferences)
        } label: {
            Label("EMacKit Playground", systemImage: "square.grid.2x2")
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

    var body: some View {
        EStatusMenuLayout(footer: [
            .settings(title: localized("Settings")) { openGallery(true) },
            .quit(title: localized("Quit Playground"))
        ]) {
            Text(verbatim: "EMacKit Playground")
                .font(theme.typography.sectionTitle).padding(theme.spacing.group)
        } content: {
            VStack(spacing: theme.spacing.inline) {
                EStatusMenuRow(title: Text("Open Playground", bundle: .module), systemImage: "macwindow") {
                    presentation.perform { openGallery(false) }
                }
                EPicker(Text("Appearance", bundle: .module), selection: Binding(
                    get: { preferences.appearance.mode }, set: { preferences.appearance.mode = $0 }
                )) {
                    ForEach(ThemeMode.allCases) { mode in
                        Label { Text(label(for: mode), bundle: .module) } icon: {
                            Image(systemName: mode.symbolName)
                        }.tag(mode)
                    }
                }
                .padding(.horizontal, theme.spacing.controlGroup)
            }
            .padding(.horizontal, theme.spacing.fieldLabel).padding(.bottom, theme.spacing.fieldLabel)
        }
        .frame(width: 272)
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
