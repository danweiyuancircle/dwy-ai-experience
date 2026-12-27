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
                Button {} label: { EBadge(count: 2) { Label("Nearby", lucide: "radio") } }
            }, leading: {
                Button("Unlock") {}
            }, trailing: {
                Button {} label: { Label("Settings", lucide: "settings") }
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
                Button {} label: { Label("Nearby", lucide: "radio") }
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

    func testBadgeUsesTopTrailingCornerInBothAppearances() throws {
        for scheme in [ColorScheme.light, .dark] {
            for placement in [EControlPlacement.content, .toolbar] {
                let sample = EBadge(count: 108) { Color.gray.frame(width: 16, height: 16) }.eControlPlacement(placement)
                    .frame(width: 60, height: 44, alignment: .bottomLeading)
                    .environment(\.colorScheme, scheme)
                let bitmap = NSBitmapImageRep(cgImage: try XCTUnwrap(ImageRenderer(content: sample).cgImage))
                let upper = try XCTUnwrap(bitmap.colorAt(x: 18, y: 25)?.usingColorSpace(.sRGB))
                XCTAssertGreaterThan(upper.blueComponent, upper.redComponent)
                XCTAssertEqual(bitmap.colorAt(x: 18, y: 40)?.alphaComponent, 0)
            }
        }
    }

    func testOverlayLeavesLabelSizeUnchanged() {
        let label = Color.clear.frame(width: 24, height: 24)
        let expected = CGSize(width: 24, height: 24)
        XCTAssertEqual(NSHostingView(rootView: EBadge(count: 123) { label }).fittingSize, expected)
        XCTAssertEqual(NSHostingView(rootView: EBadge(dot: true) { label }).fittingSize, expected)
        XCTAssertEqual(NSHostingView(rootView: EBadge(dot: false) { label }).fittingSize, expected)
        XCTAssertEqual(EBadge(count: 9, max: 9) { EmptyView() }.value, "9")
        XCTAssertEqual(EBadge(count: 10, max: 9) { EmptyView() }.value, "9+")
    }

    func testBadgeReservesSpaceOnlyForPositiveCountsAndCapsItsWidth() {
        func size(_ count: Int) -> CGSize {
            NSHostingView(rootView: EBadge(count: count) { Color.clear.frame(width: 16, height: 16) }.eControlPlacement(.toolbar).fixedSize()).fittingSize
        }
        XCTAssertEqual(size(0), size(-1))
        XCTAssertEqual(size(1).height, 24, accuracy: 0.5, "角标中心与图标顶边对齐")
        XCTAssertLessThan(size(1).width, 32, "角标必须与图标横向重叠")
        XCTAssertGreaterThan(size(1).width, size(0).width)
        XCTAssertGreaterThan(size(12).width, size(1).width)
        XCTAssertEqual(size(100), size(123456))
        XCTAssertLessThanOrEqual(size(100).height, 24)
    }
}
#endif
