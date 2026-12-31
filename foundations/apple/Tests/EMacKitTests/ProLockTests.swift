#if os(macOS)
import SwiftUI
import XCTest
@testable import EMacKit

@MainActor
final class ProLockTests: XCTestCase {
    func testPlacementsRespectPlatformMetrics() {
        XCTAssertEqual(EProLockPlacement.inline.side, 11)
        XCTAssertEqual(EProLockPlacement.primary.side, EProLockPlacement.inline.side)
        XCTAssertEqual(EProLockPlacement.icon.side, 10)
        XCTAssertEqual(EProLockPlacement.row.side, 12)
        XCTAssertEqual(EProLockPlacement.tile.side, 12)
    }

    func testDecorationDoesNotResizeIconOrTile() {
        for placement in [EProLockPlacement.icon, .tile] {
            for locked in [true, false] {
                let view = Text("Export").frame(width: 120, height: 48)
                    .eProLock(locked, placement: placement, hint: Text("Requires Pro"))
                let size = NSHostingView(rootView: view).fittingSize
                XCTAssertEqual(size.width, 120, accuracy: 1)
                XCTAssertEqual(size.height, 48, accuracy: 1)
            }
        }
    }
}
#endif
