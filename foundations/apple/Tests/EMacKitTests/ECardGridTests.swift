#if os(macOS)
import AppKit
import SwiftUI
import XCTest
@testable import EMacKit

@MainActor
final class ECardGridTests: XCTestCase {
    func testSecondaryActionDoesNotTriggerCard() async throws {
        _ = NSApplication.shared
        var opens = 0
        var edits = 0
        let card = ECardItem(action: { opens += 1 }) {
            EIcon("folder")
        } label: {
            Text("Project")
            Text("Active")
        } actions: {
            EButton("Edit", systemImage: "pencil", iconOnly: true) { edits += 1 }
        }.eActionSelected(true).frame(width: 380)
        let host = NSHostingView(rootView: card)
        final class PointerWindow: NSWindow {
            // 离屏窗口依赖实时指针坐标，发送移动事件时同步更新，不移动用户鼠标。
            var pointer = NSPoint(x: 100, y: 30)
            override var mouseLocationOutsideOfEventStream: NSPoint { pointer }
        }
        let window = PointerWindow(contentRect: CGRect(origin: .zero, size: host.fittingSize),
                              styleMask: [.titled], backing: .buffered, defer: false)
        window.contentView = host
        window.acceptsMouseMovedEvents = true
        window.setFrameOrigin(NSPoint(x: -10000, y: -10000))
        window.makeKeyAndOrderFront(nil)
        defer { window.orderOut(nil) }
        host.layoutSubtreeIfNeeded()
        await Task.yield()
        func send(_ type: NSEvent.EventType, x: CGFloat) async throws {
            let point = host.convert(CGPoint(x: x, y: host.bounds.midY), to: nil)
            let event = try XCTUnwrap(NSEvent.mouseEvent(with: type, location: point, modifierFlags: [],
                timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                context: nil, eventNumber: 0, clickCount: 1, pressure: 1))
            window.pointer = point
            window.sendEvent(event)
            await Task.yield()
        }
        try await send(.mouseMoved, x: 100)
        try await send(.mouseMoved, x: 358)
        host.layoutSubtreeIfNeeded()
        try await Task.sleep(for: .milliseconds(150))
        try await send(.leftMouseDown, x: 358)
        try await send(.leftMouseUp, x: 358)
        XCTAssertEqual(edits, 1)
        XCTAssertEqual(opens, 0)
        try await send(.leftMouseDown, x: 100)
        try await send(.leftMouseUp, x: 100)
        XCTAssertEqual(opens, 1)
    }

    func testDestructiveIconUsesDangerColor() throws {
        var theme = EControlTheme.standard
        theme.colors.danger = .red
        let control = EButton(Text("Delete"), iconOnly: true, role: .destructive, action: {}) {
            Rectangle()
        }.eControlTheme(theme)
        let image = try XCTUnwrap(ImageRenderer(content: control).cgImage)
        let bitmap = NSBitmapImageRep(cgImage: image)
        let pixel = try XCTUnwrap(bitmap.colorAt(x: image.width / 2, y: image.height / 2)?.usingColorSpace(.sRGB))
        XCTAssertGreaterThan(pixel.redComponent - pixel.greenComponent, 0.6)
    }

    func testActionsFollowPointerFocusAndVoiceOver() {
        for pointer in [false, true] {
            for focused in [false, true] {
                for voiceOver in [false, true] {
                    XCTAssertEqual(ECardItem<EIcon, EmptyView, EmptyView>.showsActions(
                        pointer: pointer, focused: focused, voiceOver: voiceOver
                    ), pointer || focused || voiceOver)
                }
            }
        }
    }

    func testWideGridUsesMoreColumnsAndCompactTilesFitMoreItems() {
        _ = NSApplication.shared
        func height(_ layout: ECardGridLayout, _ width: CGFloat, _ count: Int, minimum: CGFloat? = nil) -> CGFloat {
            let grid = ECardGrid(layout, minimumColumnWidth: minimum) {
                ForEach(0..<count, id: \.self) { _ in
                    Color.clear.frame(height: 60)
                }
            }.frame(width: width)
            return NSHostingView(rootView: grid).fittingSize.height
        }
        XCTAssertEqual(height(.summary, 460, 2), 120 + EControlTheme.standard.spacing.group, accuracy: 1)
        XCTAssertEqual(height(.summary, 820, 2), 60, accuracy: 1)
        XCTAssertEqual(height(.tile, 460, 3), 60, accuracy: 1)
        let pairWidth = 2 * 220 + EControlTheme.standard.spacing.group
        XCTAssertEqual(height(.summary, pairWidth, 2, minimum: 220), 60, accuracy: 1)
        XCTAssertEqual(height(.tile, pairWidth - 1, 2, minimum: 220),
                       120 + EControlTheme.standard.spacing.group, accuracy: 1)
    }

    func testCustomLabelReplacesStandardText() {
        _ = NSApplication.shared
        let standard = ECardItem(title: Text("Project"), action: {}) { EIcon("folder") }
        let custom = ECardItem(action: {}) { EIcon("folder") } label: {
            Text("Project").frame(height: 120)
        }
        let height = NSHostingView(rootView: custom).fittingSize.height
        XCTAssertEqual(height, 120 + 2 * EControlTheme.standard.spacing.cardInset, accuracy: 1)
        XCTAssertLessThan(NSHostingView(rootView: standard).fittingSize.height, height)
    }

    func testOriginalIconPreservesItsSizeInTile() {
        _ = NSApplication.shared
        let tile = ECardGrid(.tile) {
            ECardItem(action: {}, iconStyle: .original) {
                Color.blue.frame(width: 42, height: 42)
            } label: {
                Text("App").lineLimit(1).frame(height: 20)
            }
        }.frame(width: 180)
        let spacing = EControlTheme.standard.spacing
        XCTAssertEqual(NSHostingView(rootView: tile).fittingSize.height,
                       42 + spacing.controlGroup + 20 + 2 * spacing.cardInset, accuracy: 1)
    }
}
#endif
