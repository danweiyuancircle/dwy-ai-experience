#if os(macOS)
import AppKit
import SwiftUI
import EMacKit

/// 平台桥接的独立演示；选择结果只显示路径，不创建书签、不读取文件也不执行危险操作。
public struct EPlatformHostPreview: View {
    @Environment(\.eControlTheme) private var theme
    @Environment(\.eBusinessBaseTheme) private var baseTheme
    @Environment(EBusinessPreferences.self) private var preferences: EBusinessPreferences?
    @Environment(\.locale) private var locale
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
            EButton {
                let title = String(localized: "Toolbar", table: "Capabilities", bundle: .module, locale: locale)
                let window = EToolWindow(title: title, size: NSSize(width: 680, height: 240))
                window.contentMinSize = NSSize(width: 360, height: 220)
                window.setContent(preferences: preferences, theme: baseTheme ?? theme) {
                    EToolbarPreview()
                }
                present(window)
            } label: { capText("Preview window toolbar") }
            EButton("Show tool window") {
                let window = EToolWindow(title: "Shared tool window", size: NSSize(width: 400, height: 180))
                window.setContent(preferences: preferences, theme: baseTheme ?? theme) {
                    EProgress(Text("Preview only")) {
                        EButton("Close") { [weak window] in window?.close() }
                    }
                }
                present(window)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding()
        .eSheet(isPresented: $showsSheet) {
            ESheet(title: Text("Sheet")) {
                EField("Name") { EInput("Name", text: $sheetText) }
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

    private func present(_ next: EToolWindow) {
        window?.close()
        window = next
        next.center()
        next.makeKeyAndOrderFront(nil)
    }
}

/// 放在工具窗的内容根，缩放示例时不会重排组件目录所在窗口的操作。
struct EToolbarPreview: View {
    @Environment(\.eControlTheme) private var theme
    @State private var showsReset = true
    @State private var unread = 2
    @State private var showsInbox = false

    var body: some View {
        VStack(alignment: .leading, spacing: theme.spacing.group) {
            capText("Narrow this window to move Reset and Add into More. Inbox stays visible.")
            EToggle(capText("Show Reset"), isOn: $showsReset)
            Stepper(value: $unread, in: 0...100) {
                HStack { capText("Unread"); Text(unread, format: .number).monospacedDigit() }
            }
        }
        .padding(theme.spacing.section)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .eWindowToolbarActions(compactBelow: 520, moreTitle: capText("More"), primary: {
            Button { showsInbox = true } label: {
                EBadge(count: unread) {
                    Label { capText("Inbox") } icon: { Image(lucide: "inbox") }
                }
            }
            .help(capText("Inbox"))
            .popover(isPresented: $showsInbox) {
                EButton { unread = 0; showsInbox = false } label: { capText("Mark all as read") }
                    .padding()
            }
        }, leading: {
            if showsReset {
                Button { unread = 2 } label: { capText("Reset") }
            }
        }, trailing: {
            Button { unread += 1 } label: {
                Label { capText("Add") } icon: { Image(lucide: "plus") }
            }
            .help(capText("Add"))
            .disabled(unread == 100)
        })
    }
}
#endif
