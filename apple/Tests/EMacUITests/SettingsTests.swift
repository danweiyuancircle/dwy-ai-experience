#if os(macOS)
import AppKit
import EMacUI
import SwiftUI
import XCTest
@testable import EMacUI

@MainActor
final class BusinessSettingsTests: XCTestCase {
    func testTextSizePersistsAndScalesTheSuppliedTheme() throws {
        let suite = "BusinessSettingsTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }

        var base = EControlTheme.standard
        base.colors.accent = .purple
        base.typography = ETypography(bodySize: 14)
        let preferences = EBusinessPreferences(defaults: defaults)
        XCTAssertEqual(preferences.controlTheme(from: base).typography.nativeBodySize, 14)
        preferences.textSize = .small
        XCTAssertEqual(preferences.controlTheme(from: base).typography.nativeBodySize, 13)
        defaults.set("extraLarge", forKey: "business.appearance.textSize")
        XCTAssertEqual(EBusinessPreferences(defaults: defaults).textSize, .large)
        preferences.textSize = .large

        let restored = EBusinessPreferences(defaults: defaults)
        XCTAssertEqual(restored.textSize, .large)
        XCTAssertEqual(restored.controlTheme(from: base).typography.nativeBodySize, 16)
        XCTAssertEqual(restored.controlTheme(from: base).colors.accent, .purple)
    }

    func testSettingsPanelHostsAppSectionsAndHandlesMissingSelection() {
        let general = EBusinessSettingsSection(id: "general", title: Text("General"), systemImage: "gearshape") {
            ECard { Text("App-specific content") }
        }
        let tools = EBusinessSettingsSection(id: "tools", title: Text("Tools"), systemImage: "wrench") {
            Text("Other options")
        }
        XCTAssertEqual(EBusinessSettingsPanel.selectedSection(in: [general, tools], id: "tools")?.id, "tools")
        XCTAssertEqual(EBusinessSettingsPanel.selectedSection(in: [general, tools], id: "removed")?.id, "general")
        XCTAssertNil(EBusinessSettingsPanel.selectedSection(in: [], id: nil))

        _ = NSApplication.shared
        let host = NSHostingView(rootView: EBusinessSettingsPanel(sections: [general, tools], onClose: {}))
        XCTAssertGreaterThanOrEqual(host.fittingSize.width, 540)
        XCTAssertGreaterThanOrEqual(host.fittingSize.height, 360)
    }

    func testBusinessSheetKeepsItsActionsOutsideScrollableContent() {
        _ = NSApplication.shared
        let view = ESheet(title: Text("Options"), onClose: {}) {
            Text(String(repeating: "Long content. ", count: 100)).frame(width: 260)
        } footer: {
            Button("Save") {}
        }
        let host = NSHostingView(rootView: view.frame(width: 400, height: 470))
        XCTAssertEqual(host.fittingSize.width, 400, accuracy: 1)
        XCTAssertEqual(host.fittingSize.height, 470, accuracy: 1)
    }

    func testSidebarMaterialMatchesSystemTransparencyPreferenceAndSectionCount() {
        _ = NSApplication.shared
        let sections = ["General", "About"].map { title in
            EBusinessSettingsSection(id: title, title: Text(verbatim: title), systemImage: "gear") { Text(title) }
        }
        func usesSidebarMaterial(_ sections: [EBusinessSettingsSection]) -> Bool {
            let content = EBusinessSettingsPanel(sections: sections)
                .frame(width: 760, height: 520)
            let host = NSHostingView(rootView: content)
            let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 760, height: 520),
                                  styleMask: [.borderless], backing: .buffered, defer: false)
            window.contentView = host
            host.layoutSubtreeIfNeeded()
            func containsMaterial(_ view: NSView) -> Bool {
                if let effect = view as? NSVisualEffectView, effect.material == .sidebar,
                   effect.blendingMode == .behindWindow { return true }
                return view.subviews.contains(where: containsMaterial)
            }
            return containsMaterial(host)
        }
        XCTAssertEqual(usesSidebarMaterial(sections), !NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency)
        XCTAssertFalse(usesSidebarMaterial([sections[0]]))
    }

    func testStandardSectionsKeepProductOptionsAndGateDeveloperAccessByBuild() {
        let product = EBusinessSettingsSection(id: "plugin", title: Text("Plugin"), systemImage: "shippingbox") {
            Text("Version")
        }
        #if DEBUG
        let developer = EBusinessDeveloperSettings(unlockAll: .constant(false)) { Text("Inspect") }
        _ = EBusinessDeveloperSettings(unlockAll: nil) { Text("Inspect") }
        #else
        let developer = EBusinessDeveloperSettings()
        #endif
        let settings = EBusinessStandardSettings(customSections: [product], general: { Text("General") },
            shortcuts: { Text("Keys") }, unlock: { Text("Purchase") }, developer: developer,
            help: { Text("Help") }, about: { Text("Version") })
        var expected = ["general", "plugin", "hotkeys", "unlock"]
        #if DEBUG
        expected.append("developer")
        #endif
        XCTAssertEqual(settings.sections.map(\.id), expected + ["helpFeedback", "about"])
    }
}
#endif
