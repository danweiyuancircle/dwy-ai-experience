import XCTest
@testable import ESharedCore

@MainActor
final class ActionTaskTests: XCTestCase {
    func testRepeatedTriggerWhileRunningExecutesOnceAndResets() async {
        let gate = EActionTask()
        let release = AsyncStream<Void>.makeStream()
        var runs = 0
        let operation: @MainActor () async -> Void = {
            runs += 1
            for await _ in release.stream { break }
        }

        XCTAssertTrue(gate.run(operation))
        XCTAssertFalse(gate.run(operation))
        XCTAssertTrue(gate.isRunning)
        await Task.yield()
        XCTAssertEqual(runs, 1)

        release.continuation.yield()
        await waitUntil { !gate.isRunning }
        XCTAssertTrue(gate.run {}, "完成后必须能再次触发")
    }

    func testCancelSignalsOperationAndStaysBusyUntilItReturns() async {
        let gate = EActionTask()
        var observedCancellation = false
        gate.run {
            while !Task.isCancelled { await Task.yield() }
            observedCancellation = true
        }
        gate.cancel()
        XCTAssertTrue(gate.isRunning, "操作返回前不能提前复位")
        await waitUntil { !gate.isRunning }
        XCTAssertTrue(observedCancellation)
    }

    private func waitUntil(_ condition: () -> Bool) async {
        for _ in 0..<1_000 where !condition() { await Task.yield() }
        XCTAssertTrue(condition())
    }
}
