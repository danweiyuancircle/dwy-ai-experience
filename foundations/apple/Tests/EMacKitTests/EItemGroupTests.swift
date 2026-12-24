#if os(macOS)
import AppKit
import SwiftUI
import XCTest
@testable import EMacKit

@MainActor
final class EItemGroupTests: XCTestCase {
    private func height(_ layout: EItemLayout, count: Int, theme: EControlTheme) -> CGFloat {
        _ = NSApplication.shared
        let group = EItemGroup(layout, maxVisibleRows: 3) {
            ForEach(0..<count, id: \.self) { index in
                EItemRow(systemImage: "tv", action: {}) { Text(String(index)) }
            }
        }.frame(width: 360).eControlTheme(theme)
        return NSHostingView(rootView: group).fittingSize.height
    }

    func testVisibleRowsHaveOneSeparatorAndScrollAfterThird() {
        for layout in [EItemLayout.compact, .summary] {
            var theme = EControlTheme.standard
            let row = height(layout, count: 1, theme: theme)
            let threeRows = row * 3 + 2 * theme.borderWidth
            XCTAssertEqual(height(layout, count: 3, theme: theme), threeRows, accuracy: 0.5)
            XCTAssertEqual(height(layout, count: 8, theme: theme), threeRows, accuracy: 0.5)
            theme.actionHeight += 6
            XCTAssertEqual(height(layout, count: 8, theme: theme), threeRows + 18, accuracy: 0.5)
        }
    }
}
#endif
