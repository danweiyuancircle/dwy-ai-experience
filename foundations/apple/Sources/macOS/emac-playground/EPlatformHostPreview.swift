#if os(macOS)
import AppKit
import SwiftUI
import EMacUI

/// 平台桥接的独立演示；选择结果只显示路径，不创建书签、不读取文件也不执行危险操作。
public struct EPlatformHostPreview: View {
    @Environment(\.eControlTheme) private var theme
    @Environment(\.eBusinessBaseTheme) private var baseTheme
    @Environment(EBusinessPreferences.self) private var preferences: EBusinessPreferences?
    @State private var selectedPath: String?
    @State private var window: EToolWindow?
    @State private var showsSheet = false
    @State private var sheetText = ""
    @State private var backgroundActions = 0

    public init() {}

    public var body: some View {
        VStack(alignment: .leading, spacing: theme.spacing.group) {
            EPageHeader(title: Text("Platform dialogs and windows"))
            EButton("Show sheet") { showsSheet = true }
            EButton("Background action (Command-B)") { backgroundActions += 1 }
                .keyboardShortcut("b")
            Text("Background actions: \(backgroundActions)")
            EButton("Show confirmation") {
                let alert = EAlert(title: "Example confirmation", message: "No files will be changed.",
                                   actions: [.init("Continue"), .init("Cancel", role: .cancel)])
                _ = alert.runModal()
            }
            EButton("Choose a directory") {
                guard let selected = EFileDialog.chooseDirectory() else { return }
                selectedPath = selected.path
                selected.stopAccessingSecurityScopedResource()
            }
            if let selectedPath { Text(verbatim: selectedPath).textSelection(.enabled) }
            EButton("Show tool window") {
                window?.close()
                let window = EToolWindow(title: "Shared tool window", size: NSSize(width: 400, height: 180))
                window.setContent(preferences: preferences, theme: baseTheme ?? theme) {
                    EProgressView(Text("Preview only")) {
                        EButton("Close") { [weak window] in window?.close() }
                    }
                }
                self.window = window
                window.center()
                window.makeKeyAndOrderFront(nil)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding()
        .eSheet(isPresented: $showsSheet) {
            ESheet(title: Text("Sheet")) {
                EField("Name") { EInputView("Name", text: $sheetText) }
            } footer: {
                EActionGroup {
                    EButton("Cancel", role: .cancel) { showsSheet = false }
                        .keyboardShortcut(.cancelAction)
                    EButton("Done", emphasis: .primary) { showsSheet = false }
                        .keyboardShortcut(.defaultAction)
                }
                .frame(maxWidth: .infinity, alignment: .trailing)
            }
            .frame(width: 400, height: 240)
        }
        .onDisappear { window?.close(); window = nil }
    }
}
#endif
