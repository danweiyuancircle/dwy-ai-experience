#if os(macOS)
import AppKit
import SwiftUI
import XCTest
@testable import EMacKit

@MainActor
final class MacSegmentedPickerTests: XCTestCase {
    func testSelectionFillsWidthAndReadsActionHeight() {
        _ = NSApplication.shared
        let control = ESegmented("Mode", selection: .constant(1)) {
            Text("IP").tag(0)
            Text("Wireless pairing").tag(1)
        }
        for height: CGFloat in [36, 52] {
            var theme = EControlTheme.standard
            theme.actionHeight = height
            let host = NSHostingView(rootView: control.eControlTheme(theme).frame(width: 360))
            XCTAssertEqual(host.fittingSize.height, height, accuracy: 0.5)
        }
    }

    func testDynamicChoicesHaveEqualHitAreasAndSkipDisabledChoice() async throws {
        _ = NSApplication.shared
        var selection = 1
        let choices = ["First", "A much longer choice", "Last"]
        let control = ESegmented(Text("Mode"), selection: Binding(get: { selection }, set: { selection = $0 })) {
            ForEach(choices.indices, id: \.self) { index in
                Text(choices[index]).tag(index).eSegmentDisabled(index == 1)
            }
        }.frame(width: 360)
        let host = NSHostingView(rootView: control)
        let window = NSWindow(contentRect: CGRect(origin: .zero, size: host.fittingSize),
                              styleMask: [.titled], backing: .buffered, defer: false)
        window.contentView = host
        window.setFrameOrigin(NSPoint(x: -10000, y: -10000))
        window.makeKeyAndOrderFront(nil)
        defer { window.orderOut(nil) }
        host.layoutSubtreeIfNeeded()
        await Task.yield()
        for (x, expected) in [(116, 0), (124, 0), (236, 0), (244, 2)] {
            let point = host.convert(CGPoint(x: CGFloat(x), y: host.bounds.midY), to: nil)
            for type: NSEvent.EventType in [.leftMouseDown, .leftMouseUp] {
                let event = try XCTUnwrap(NSEvent.mouseEvent(with: type, location: point, modifierFlags: [],
                    timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                    context: nil, eventNumber: 0, clickCount: 1, pressure: 1))
                window.sendEvent(event)
                await Task.yield()
            }
            XCTAssertEqual(selection, expected)
        }
    }
}
#endif
