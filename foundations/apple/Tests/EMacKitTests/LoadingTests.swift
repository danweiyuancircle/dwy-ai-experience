#if os(macOS)
import AppKit
import EMacKit
import SwiftUI
import XCTest

@MainActor
final class LoadingTests: XCTestCase {
    func testSheetTaskReplacesBusinessContentUntilCleared() {
        var built = 0
        func content() -> Text {
            built += 1
            return Text("Preview")
        }
        for task: ESheetTask? in [.running(Text("Capture"), onCancel: {}),
                                 .failed(Text("Offline"), close: (Text("Close"), {}), retry: (Text("Retry"), {})), nil] {
            let sheet = ESheet(title: Text("Screenshot"), task: task) { content() }
            _ = NSApplication.shared
            let size = NSHostingView(rootView: sheet.frame(width: 400, height: 320)).fittingSize
            XCTAssertGreaterThan(size.width, 0)
            XCTAssertEqual(built, task == nil ? 1 : 0)
        }
    }

    func testCancellationOnlyRequestsOnceUntilTheTaskIsReplaced() {
        var cancellation = ETaskCancellation()
        var requests = 0
        cancellation.request { requests += 1 }
        cancellation.request { requests += 1 }
        XCTAssertEqual(requests, 1)
        XCTAssertTrue(cancellation.requested)
        cancellation = ETaskCancellation()
        cancellation.request { requests += 1 }
        XCTAssertEqual(requests, 2)
    }

    func testLocalProgressUsesThemeAccentForBothRingModes() throws {
        _ = NSApplication.shared
        func render(_ accent: Color, progress: Double?) throws -> Data {
            var theme = EControlTheme()
            theme.accent = accent
            let view = Color.clear.frame(width: 260, height: 88)
                .eProgressView(true, title: Text("Preparing"), progress: progress)
                .eControlTheme(theme)
            let image = try XCTUnwrap(ImageRenderer(content: view).cgImage)
            return try XCTUnwrap(NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]))
        }
        for fraction: Double? in [nil, 0.5] {
            XCTAssertNotEqual(try render(.red, progress: fraction), try render(.blue, progress: fraction))
        }
    }

    func testInlineAndLocalLoadingPreserveLayout() {
        _ = NSApplication.shared
        let task = NSHostingView(rootView: EProgress("Copy", progress: 0.5, hint: Text("1 of 2")))
        XCTAssertGreaterThan(task.fittingSize.height, NSHostingView(rootView: EProgress("Copy")).fittingSize.height)
        let spinner = NSHostingView(rootView: EProgress())
        let labeled = NSHostingView(rootView: EProgress(Text("Loading")))
        XCTAssertGreaterThan(labeled.fittingSize.width, spinner.fittingSize.width)
        for loading in [false, true] {
            let host = Color.clear.frame(width: 250, height: 92)
            let waiting = host.eProgressView(loading, title: Text("Reading files"))
            XCTAssertEqual(NSHostingView(rootView: waiting).fittingSize, CGSize(width: 250, height: 92))
            let view = host
                .eProgressView(loading, title: Text("Reading files"), progress: 0.42, onCancel: {})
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
        let host = Text("Workspace").frame(width: 600, height: 360)
        host.eProgressView(state.running, title: Text("Preparing"), scope: .window, progress: progress, onCancel: onCancel)
    }
}

@Observable @MainActor
private final class LoadingState {
    var running = false
}
#endif
