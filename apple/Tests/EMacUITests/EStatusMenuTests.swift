import XCTest
@testable import EMacUI

final class EStatusMenuTests: XCTestCase {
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
