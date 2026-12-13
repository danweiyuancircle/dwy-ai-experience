#if os(macOS)
import AppKit
import EMacUI
import SwiftUI
import XCTest

@MainActor
final class LoadingTests: XCTestCase {
    func testInlineAndLocalLoadingPreserveLayout() {
        _ = NSApplication.shared
        let spinner = NSHostingView(rootView: ELoading())
        let labeled = NSHostingView(rootView: ELoading(Text("Loading")))
        XCTAssertGreaterThan(labeled.fittingSize.width, spinner.fittingSize.width)
        for loading in [false, true] {
            let view = Color.clear.frame(width: 250, height: 92)
                .eLoading(loading, title: Text("Reading files"), progress: 0.42, onCancel: {})
            XCTAssertEqual(NSHostingView(rootView: view).fittingSize, CGSize(width: 250, height: 92))
        }
    }

    func testWindowLoadingAttachesToItsOwnerAndClearsWhenWorkEnds() async throws {
        try await verifyWindowLoading(progress: nil, onCancel: nil)
        try await verifyWindowLoading(progress: 0.5, onCancel: {})
    }

    private func verifyWindowLoading(progress: Double?, onCancel: (() -> Void)?) async throws {
        _ = NSApplication.shared
        let state = LoadingState()
        let anchor = LoadingHost(state: state, progress: progress, onCancel: onCancel)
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
        XCTAssertGreaterThan(sheet.frame.height, 0)

        state.running = false
        let closeDeadline = clock.now.advanced(by: .seconds(3))
        while owner.attachedSheet != nil, clock.now < closeDeadline {
            try await Task.sleep(for: .milliseconds(20))
        }
        XCTAssertNil(owner.attachedSheet)
    }
}

private struct LoadingHost: View {
    let state: LoadingState
    let progress: Double?
    let onCancel: (() -> Void)?

    var body: some View {
        Text("Workspace").frame(width: 600, height: 360)
            .eLoading(state.running, title: Text("Preparing"), scope: .window, progress: progress, onCancel: onCancel)
    }
}

@Observable @MainActor
private final class LoadingState {
    var running = false
}
#endif
