#if os(macOS)
import AppKit
import SwiftUI
import XCTest
import EMacKit
@testable import EMacPlayground

final class ECapabilityPreviewTests: XCTestCase {
    @MainActor
    func testToolbarPreviewCollapsesAndRestoresActions() throws {
        _ = NSApplication.shared
        let window = EToolWindow(title: "Preview", size: NSSize(width: 680, height: 240))
        defer { window.close() }
        window.setContent { EToolbarPreview() }
        var widths: [CGFloat] = []
        for width: CGFloat in [680, 420, 680] {
            window.setContentSize(NSSize(width: width, height: 240))
            window.contentView?.layoutSubtreeIfNeeded()
            RunLoop.main.run(until: Date().addingTimeInterval(0.12))
            let items = window.toolbar?.items ?? []
            XCTAssertEqual(items.count, 1)
            widths.append(try XCTUnwrap(items.first?.view).frame.width)
        }
        XCTAssertLessThan(widths[1], widths[0])
        XCTAssertEqual(widths[2], widths[0], accuracy: 1)
    }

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
