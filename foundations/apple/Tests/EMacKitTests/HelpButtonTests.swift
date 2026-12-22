#if os(macOS)
import AppKit
import EMacKit
import SwiftUI
import XCTest

@MainActor
final class HelpButtonTests: XCTestCase {
    func testHelpTriggerInheritsTheHostsIconMetrics() {
        _ = NSApplication.shared
        var theme = EControlTheme.standard
        theme.iconSide = 38
        theme.chromeIconSide = 28
        let help = EHelpButton("About this setting", message: "Additional information.")
        let page = NSHostingView(rootView: help.eControlTheme(theme))
        let chrome = NSHostingView(rootView: help.eControlPlacement(.toolbar).eControlTheme(theme))
        XCTAssertEqual(page.fittingSize.width, theme.iconSide, accuracy: 1)
        XCTAssertEqual(page.fittingSize.height, theme.iconSide, accuracy: 1)
        XCTAssertEqual(chrome.fittingSize.width, theme.chromeIconSide, accuracy: 1)
        XCTAssertEqual(chrome.fittingSize.height, theme.chromeIconSide, accuracy: 1)
    }
}
#endif
