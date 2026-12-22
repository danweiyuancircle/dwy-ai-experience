import SwiftUI
import XCTest
@testable import EMacKit

final class EStatusMenuTests: XCTestCase {
    @MainActor
    func testStatusRowsFitSingleLineAndDetailedEntriesAndHonorTheme() {
        func height(subtitle: Text?, theme: EControlTheme) -> CGFloat {
            NSHostingView(rootView: EStatusMenuRow(title: Text("Tools"), systemImage: "gearshape",
                                                   subtitle: subtitle) {}
                .frame(width: 260)
                .eControlTheme(theme)).fittingSize.height
        }
        let single = height(subtitle: nil, theme: .standard)
        let detailed = height(subtitle: Text("Examples"), theme: .standard)
        XCTAssertGreaterThanOrEqual(single, 24)
        XCTAssertGreaterThanOrEqual(detailed, 42)
        XCTAssertGreaterThan(detailed, single)
        var large = EControlTheme.standard
        large.menuRowHeight = 48
        XCTAssertGreaterThanOrEqual(height(subtitle: nil, theme: large), 48)
        large = .standard
        large.typography.body = .system(size: 38)
        XCTAssertGreaterThan(height(subtitle: nil, theme: large), single)
    }

    @MainActor
    func testDefaultHoverOpensImmediatelyAndCanBeDismissedWhileCrossing() async throws {
        let submenus = EStatusMenuSubmenus<String>()
        submenus.pointer("first", area: .row, inside: true)
        XCTAssertEqual(submenus.selection, "first")
        submenus.pointer("first", area: .row, inside: false)
        try await Task.sleep(for: .milliseconds(40))
        XCTAssertEqual(submenus.selection, "first")
        submenus.pointer("second", area: .row, inside: true)
        XCTAssertEqual(submenus.selection, "second")
        submenus.pointer("second", area: .row, inside: false)
        submenus.select(nil)
        XCTAssertNil(submenus.selection)
    }

    @MainActor
    func testWindowActionRunsAfterMenuDismisses() async {
        var events: [String] = []
        let presentation = EStatusMenuPresentation { events.append("dismiss") }

        await withCheckedContinuation { continuation in
            presentation.perform {
                events.append("open")
                continuation.resume()
            }
            XCTAssertEqual(events, ["dismiss"])
        }
        XCTAssertEqual(events, ["dismiss", "open"])
    }

    @MainActor
    func testLateRowExitDoesNotDismissTheHoveredSubmenu() async throws {
        let submenus = EStatusMenuSubmenus<String>(closeDelay: .milliseconds(20))
        submenus.select("actions")
        submenus.pointer("actions", area: .row, inside: true)
        submenus.pointer("actions", area: .popup, inside: true)
        submenus.pointer("actions", area: .row, inside: false)

        try await Task.sleep(for: .milliseconds(60))
        XCTAssertEqual(submenus.selection, "actions")

        submenus.pointer("actions", area: .popup, inside: false)
        try await Task.sleep(for: .milliseconds(60))
        XCTAssertNil(submenus.selection)
    }
}
