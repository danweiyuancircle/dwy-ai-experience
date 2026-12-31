#if os(iOS)
import SwiftUI
import XCTest
@testable import EIosKit

@MainActor
final class ProLockTests: XCTestCase {
    func testPlacementsRespectPlatformMetrics() {
        XCTAssertEqual(EProLockPlacement.inline.side, 13)
        XCTAssertEqual(EProLockPlacement.primary.side, EProLockPlacement.inline.side)
        XCTAssertEqual(EProLockPlacement.icon.side, 11)
        XCTAssertEqual(EProLockPlacement.row.side, 12)
        XCTAssertEqual(EProLockPlacement.tile.side, 12)
    }

    func testDecorationDoesNotResizeIconOrTile() {
        for placement in [EProLockPlacement.icon, .tile] {
            for locked in [true, false] {
                let view = Text("Export").frame(width: 120, height: 48)
                    .eProLock(locked, placement: placement, hint: Text("Requires Pro"))
                let size = UIHostingController(rootView: view).sizeThatFits(in: CGSize(width: 240, height: 120))
                XCTAssertEqual(size.width, 120, accuracy: 1)
                XCTAssertEqual(size.height, 48, accuracy: 1)
            }
        }
    }
}
#endif
