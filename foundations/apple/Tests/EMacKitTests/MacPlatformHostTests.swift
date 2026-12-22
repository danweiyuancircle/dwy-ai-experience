#if os(macOS)
import AppKit
import SwiftUI
import XCTest
import UniformTypeIdentifiers
@testable import EMacKit

@MainActor
final class MacPlatformHostTests: XCTestCase {
    func testMainWindowSelectsExistingWindowBeforeMinimizedWindow() {
        let main = EMainWindow(id: "window-test-main")
        let tool = NSWindow()
        let minimized = MinimizedTestWindow()
        let visible = NSWindow()
        for window in [tool, minimized, visible] { window.isReleasedWhenClosed = false }
        defer { for window in [tool, minimized, visible] { window.close() } }
        minimized.identifier = main.identifier
        visible.identifier = main.identifier

        XCTAssertNil(main.target(in: [tool]))
        XCTAssertTrue(main.target(in: [tool, minimized]) === minimized)
        XCTAssertTrue(main.target(in: [tool, minimized, visible]) === visible)
        XCTAssertTrue(main.handleDockReopen(in: .shared, hasVisibleWindows: true) {
            XCTFail("Dock should defer to AppKit when windows are visible")
        })
    }

    func testCollapseGuardOnlyChangesTheContainingSplitViewItem() {
        let controller = NSSplitViewController()
        let sidebar = NSSplitViewItem(sidebarWithViewController: NSViewController())
        let other = NSSplitViewItem(viewController: NSViewController())
        sidebar.canCollapse = true
        other.canCollapse = true
        controller.addSplitViewItem(sidebar)
        controller.addSplitViewItem(other)
        let window = NSWindow(contentViewController: controller)
        window.isReleasedWhenClosed = false
        defer { window.close() }
        window.setContentSize(NSSize(width: 800, height: 600))
        controller.view.layoutSubtreeIfNeeded()
        let attachment = ESidebarCollapseAttachment()
        sidebar.viewController.view.addSubview(attachment)
        XCTAssertTrue(attachment.window === window)
        XCTAssertFalse(sidebar.canCollapse)
        XCTAssertTrue(other.canCollapse)
    }

    func testAlertKeepsResponseOrderAndMarksDestructiveAction() {
        let alert = EAlert(title: "Delete", message: "Confirm", style: .critical,
                           actions: [.init("Delete", role: .destructive), .init("Cancel", role: .cancel)])
        XCTAssertEqual(alert.nativeAlert.messageText, "Delete")
        XCTAssertEqual(alert.nativeAlert.buttons.map(\.title), ["Delete", "Cancel"])
        XCTAssertTrue(alert.nativeAlert.buttons[0].hasDestructiveAction)
        XCTAssertEqual(alert.nativeAlert.buttons[0].keyEquivalent, "")
        XCTAssertEqual(alert.nativeAlert.buttons[1].keyEquivalent, "\u{1b}")
        alert.setActionEnabled(false, at: 0)
        XCTAssertFalse(alert.nativeAlert.buttons[0].isEnabled)
    }

    func testAlertCancellationKeepsTheNativeSecondButtonResponse() {
        let alert = EAlert(title: "Confirmation", actions: [.init("Continue"), .init("Cancel", role: .cancel)])
        let timer = Timer(timeInterval: 0.1, target: alert.nativeAlert.buttons[1],
                          selector: #selector(NSButton.performClick(_:)), userInfo: nil, repeats: false)
        RunLoop.main.add(timer, forMode: .modalPanel)
        defer { timer.invalidate() }
        XCTAssertEqual(alert.runModal(), .alertSecondButtonReturn)
    }

    func testToolWindowKeepsCloseAndLifetimePolicyAndCanHostSharedContent() {
        let window = EToolWindow(title: "Tool", size: NSSize(width: 640, height: 480))
        XCTAssertTrue(window.styleMask.contains(.closable))
        XCTAssertTrue(window.styleMask.contains(.resizable))
        XCTAssertFalse(window.isReleasedWhenClosed)
        window.setContent { Text("Ready") }
        XCTAssertNotNil(window.contentView)
        window.close()
    }

    func testApplyingAppAppearancePreservesIndependentWindowOverride() throws {
        _ = NSApplication.shared
        let window = EToolWindow(title: "Local preview", size: NSSize(width: 320, height: 180))
        defer { window.close() }
        let manager = EThemeManager.shared
        window.appearance = NSAppearance(named: manager.preferredColorScheme == .dark
                                         ? .accessibilityHighContrastAqua : .accessibilityHighContrastDarkAqua)
        // AppKit 会把高对比外观规范化为 Aqua 或 DarkAqua，比较窗口实际接受的显式覆盖。
        let overrideName = try XCTUnwrap(window.appearance?.name)
        manager.applyAppAppearance()
        XCTAssertEqual(window.appearance?.name, overrideName)
    }

    func testToolWindowTracksSharedTextSizeWithoutResettingHostTheme() async throws {
        let suite = "ToolTheme.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let preferences = EBusinessPreferences(defaults: defaults)
        var theme = EControlTheme.standard
        theme.typography = ETypography(bodySize: 14)
        theme.accent = .purple
        let window = EToolWindow(title: "Tool", size: NSSize(width: 320, height: 180))
        defer { window.close() }
        window.setContent(preferences: preferences, theme: theme) { ToolThemeProbe() }
        let host = try XCTUnwrap(window.contentView)
        XCTAssertEqual(host.fittingSize, NSSize(width: 140, height: 40))
        preferences.textSize = .large
        await Task.yield()
        host.layoutSubtreeIfNeeded()
        XCTAssertEqual(host.fittingSize, NSSize(width: 160, height: 40))
    }

    func testSettingsSceneAppliesWindowChromeAfterAttachment() {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 800, height: 600),
                              styleMask: [.titled, .closable], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView?.addSubview(ESettingsWindowChrome.ETitleView())
        XCTAssertTrue(window.styleMask.contains(.resizable))
        XCTAssertTrue(window.styleMask.contains(.miniaturizable))
        XCTAssertEqual(window.toolbarStyle, .unifiedCompact)
        window.close()
    }
}

private struct ToolThemeProbe: View {
    @Environment(\.eControlTheme) private var theme

    var body: some View {
        Color.clear.frame(width: theme.typography.nativeBodySize * 10, height: theme.accent == .purple ? 40 : 20)
    }
}

private final class MinimizedTestWindow: NSWindow {
    override var isMiniaturized: Bool { true }
}
#endif
