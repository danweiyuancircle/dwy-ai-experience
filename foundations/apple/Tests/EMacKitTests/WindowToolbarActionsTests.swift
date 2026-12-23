#if os(macOS)
import AppKit
import SwiftUI
import XCTest
@testable import EMacKit

@MainActor
final class WindowToolbarActionsTests: XCTestCase {
    func testResizeKeepsOneNativeSurfaceAndCollapsesSecondaryActions() throws {
        _ = NSApplication.shared
        let window = EToolWindow(title: "Preview", size: NSSize(width: 800, height: 300))
        defer { window.close() }
        window.toolbarStyle = .unifiedCompact
        window.setContent {
            Color.clear.eWindowToolbarActions(compactBelow: 600, moreTitle: Text("More"), primary: {
                Button {} label: { Label("Nearby", systemImage: "antenna.radiowaves.left.and.right").eToolbarBadge(2) }
            }, leading: {
                Button("Unlock") {}
            }, trailing: {
                Button("Settings", systemImage: "gearshape") {}
            })
        }
        func width(at size: CGFloat) throws -> CGFloat {
            window.setContentSize(CGSize(width: size, height: 300))
            window.contentView?.layoutSubtreeIfNeeded()
            RunLoop.main.run(until: Date().addingTimeInterval(0.12))
            let items = try XCTUnwrap(window.toolbar?.items)
            XCTAssertEqual(items.count, 1)
            let item = try XCTUnwrap(items.first)
            XCTAssertTrue(item.isBordered)
            XCTAssertNil(item.badge, "A badge on the group would cover the last action")
            return try XCTUnwrap(item.view).frame.width
        }
        let regular = try width(at: 800)
        let compact = try width(at: 599)
        XCTAssertLessThan(compact, regular)
        XCTAssertEqual(try width(at: 600), regular, accuracy: 1)
    }

    func testHiddenActionsLeaveNoMenuOrEmptySpace() throws {
        _ = NSApplication.shared
        let window = EToolWindow(title: "Preview", size: NSSize(width: 800, height: 300))
        defer { window.close() }
        let showUnlock = false
        window.setContent {
            Color.clear.eWindowToolbarActions(compactBelow: 600, moreTitle: Text("More"), primary: {
                Button("Nearby", systemImage: "antenna.radiowaves.left.and.right") {}
            }, leading: {
                if showUnlock { Button("Unlock") {} }
            }, trailing: {
                EmptyView()
            })
        }
        var widths: [CGFloat] = []
        for width: CGFloat in [800, 400] {
            window.setContentSize(CGSize(width: width, height: 300))
            window.contentView?.layoutSubtreeIfNeeded()
            RunLoop.main.run(until: Date().addingTimeInterval(0.12))
            widths.append(try XCTUnwrap(window.toolbar?.items.first?.view).frame.width)
        }
        XCTAssertEqual(widths[0], widths[1], accuracy: 1)
    }

    func testBadgeReservesSpaceOnlyForPositiveCountsAndCapsItsWidth() {
        func size(_ count: Int) -> CGSize {
            NSHostingView(rootView: Image(systemName: "tray").eToolbarBadge(count).fixedSize()).fittingSize
        }
        XCTAssertEqual(size(0), size(-1))
        XCTAssertEqual(size(1).width - size(0).width, 17, accuracy: 0.5, "16 pt 角标和 1 pt 间距")
        XCTAssertGreaterThan(size(1).width, size(0).width)
        XCTAssertGreaterThan(size(12).width, size(1).width)
        XCTAssertEqual(size(100), size(123456))
        XCTAssertLessThanOrEqual(size(100).height, 24)
    }
}
#endif
