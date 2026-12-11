#if os(macOS)
import AppKit
import EMacUI
import SwiftUI
import XCTest

@MainActor
final class LoadingSheetTests: XCTestCase {
    func testLoadingContentFitsProgressAndAnOptionalCancelButton() {
        _ = NSApplication.shared
        let progressOnly = NSHostingView(rootView: ELoadingSheet(title: Text("Preparing")))
        let cancellable = NSHostingView(rootView: ELoadingSheet(title: Text("Preparing"),
                                                                 fraction: EProgressFraction(0.5),
                                                                 onCancel: {}))
        XCTAssertGreaterThan(progressOnly.fittingSize.width, 0)
        XCTAssertGreaterThan(progressOnly.fittingSize.height, 0)
        XCTAssertGreaterThan(cancellable.fittingSize.height, 0)
        XCTAssertEqual(cancellable.fittingSize.width, progressOnly.fittingSize.width)
    }

    func testLoadingSheetAttachesToItsOwnerAndClearsWhenWorkEnds() async throws {
        _ = NSApplication.shared
        let state = LoadingState()
        let anchor = Text("Workspace").frame(width: 600, height: 360)
            .eLoadingSheet(isPresented: Binding(get: { state.running }, set: { state.running = $0 }),
                           title: Text("Preparing"))
        let owner = NSWindow(contentViewController: NSHostingController(rootView: anchor))
        owner.orderFront(nil)
        defer { owner.orderOut(nil) }
        state.running = true
        let clock = ContinuousClock()
        let openDeadline = clock.now.advanced(by: .seconds(3))
        while owner.attachedSheet == nil, clock.now < openDeadline {
            try await Task.sleep(for: .milliseconds(20))
        }
        let sheet = try XCTUnwrap(owner.attachedSheet)
        XCTAssertTrue(sheet.sheetParent === owner)

        state.running = false
        let closeDeadline = clock.now.advanced(by: .seconds(3))
        while owner.attachedSheet != nil, clock.now < closeDeadline {
            try await Task.sleep(for: .milliseconds(20))
        }
        XCTAssertNil(owner.attachedSheet)
    }
}

@Observable @MainActor
private final class LoadingState {
    var running = false
}
#endif
