#if os(macOS)
import AppKit
import SwiftUI
import XCTest
import EMacKit

@MainActor
final class EImageNativeTests: XCTestCase {
    func testDecodedImageKeepsOriginalDimensions() {
        let size = CGSize(width: 32, height: 20)
        let image = EImage(nsImage: NSImage(size: size))
        XCTAssertEqual(NSHostingView(rootView: image).fittingSize, size)
        XCTAssertEqual(NSHostingView(rootView: image.native).fittingSize, size)
    }

    func testMenuIconPreservesRequestedCanvasWithAndWithoutTint() {
        for tint in [Color?.none, .orange] {
            let icon = EImage.menuIcon("star", tint: tint, size: 18)
            XCTAssertEqual(NSHostingView(rootView: icon).fittingSize, CGSize(width: 18, height: 18))
        }
    }
}
#endif
