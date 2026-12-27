#if os(macOS)
import AppKit
import SwiftUI
import XCTest
@testable import EMacKit

@MainActor
final class EImageNativeTests: XCTestCase {
    func testDecodedImageKeepsOriginalDimensions() {
        let size = CGSize(width: 32, height: 20)
        let image = EImage(nsImage: NSImage(size: size))
        XCTAssertEqual(NSHostingView(rootView: image).fittingSize, size)
        XCTAssertEqual(NSHostingView(rootView: image.native).fittingSize, size)
    }

    func testMenuTemplateKeepsSharedLucideAndOtherMenuSizesIntact() {
        let source = NSImage.lucide("star")
        let originalSize = source.size
        let first = EImage.menuTemplate("star", size: 16)
        let second = EImage.menuTemplate("star", size: 22)
        XCTAssertTrue(first.isTemplate)
        XCTAssertFalse(first === source)
        XCTAssertEqual(first.size, CGSize(width: 16, height: 16))
        XCTAssertEqual(second.size, CGSize(width: 22, height: 22))
        XCTAssertEqual(source.size, originalSize)
    }

    func testMenuIconPreservesRequestedCanvasWithAndWithoutTint() {
        for tint in [Color?.none, .orange] {
            let icon = EImage.menuIcon("star", tint: tint, size: 18)
            XCTAssertEqual(NSHostingView(rootView: icon).fittingSize, CGSize(width: 18, height: 18))
        }
    }

    func testNativeMenuUsesTemplatesForLowContrastAndDisabledItems() throws {
        var theme = EControlTheme()
        theme.colors.warning = Color(nsColor: .selectedContentBackgroundColor)
        let host = NSHostingView(rootView: Text("Menu").frame(width: 150, height: 50).contextMenu {
            EAction("Display", systemImage: "monitor") {}
            EAction("Status", systemImage: "star", tone: .warning) {}
            EAction("Disabled", systemImage: "star", tone: .warning) {}.disabled(true)
        }.eControlTheme(theme))
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 150, height: 50),
                              styleMask: .borderless, backing: .buffered, defer: false)
        window.contentView = host
        let event = try XCTUnwrap(NSEvent.mouseEvent(with: .rightMouseDown, location: NSPoint(x: 75, y: 25),
            modifierFlags: [], timestamp: 0, windowNumber: window.windowNumber, context: nil,
            eventNumber: 1, clickCount: 1, pressure: 1))
        for name in [NSAppearance.Name.aqua, .darkAqua, .accessibilityHighContrastAqua, .accessibilityHighContrastDarkAqua] {
            window.appearance = try XCTUnwrap(NSAppearance(named: name))
            host.layoutSubtreeIfNeeded()
            let menu = try XCTUnwrap(host.menu(for: event))
            menu.update()
            XCTAssertEqual(menu.items.map(\.isEnabled), [true, true, false])
            for item in menu.items {
                let image = try XCTUnwrap(item.image)
                XCTAssertTrue(image.isTemplate, "\(name): \(item.title)")
                XCTAssertNil(item.attributedTitle)
            }
        }
    }
}
#endif
