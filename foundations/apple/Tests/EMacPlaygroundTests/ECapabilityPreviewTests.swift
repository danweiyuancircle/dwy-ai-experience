#if os(macOS)
import AppKit
import SwiftUI
import XCTest
@testable import EMacPlayground

final class ECapabilityPreviewTests: XCTestCase {
    @MainActor
    func testEveryCapabilityHasAValidSidebarSymbolAndRendersWithoutAppConfiguration() {
        _ = NSApplication.shared
        for item in ECapabilityItem.allCases {
            XCTAssertNotNil(NSImage(systemSymbolName: item.symbol, accessibilityDescription: nil), item.id)
            let view = ECapabilityPreview(item: item)
                .environment(\.locale, Locale(identifier: "zh-Hans"))
                .frame(width: 560, height: 420)
            let host = NSHostingView(rootView: view)
            host.frame = NSRect(x: 0, y: 0, width: 560, height: 420)
            host.layoutSubtreeIfNeeded()
            XCTAssertEqual(host.fittingSize, NSSize(width: 560, height: 420), item.id)
        }
    }
}
#endif
