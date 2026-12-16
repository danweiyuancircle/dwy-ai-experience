import XCTest
@testable import ESharedCore

/// 首次安装 StoreKit 目录未就绪：空列表 / 瞬时错误必须重试，不能当永久失败。
final class ProductLoadRunnerTests: XCTestCase {

    /// 测试用瞬时错误，模拟 StoreKit 首拉抛错。
    private struct TransientError: Error, Equatable {}

    /// 首次空结果、第二次拿到商品：应返回商品，且只睡了一次。
    func test_emptyThenProduct_returnsLoadedAndRetriesOnce() async {
        let script = FetchScript(results: [.empty, .value("¥9.90")])
        let sleeper = DelayRecorder()

        let outcome = await ProductLoadRunner.load(
            sleep: sleeper.sleep,
            fetch: script.fetch
        )

        XCTAssertEqual(outcome, .loaded("¥9.90"))
        XCTAssertEqual(script.callCount, 2)
        XCTAssertEqual(sleeper.delays, [ProductLoadRunner.delayNanoseconds[0]])
    }

    /// 首次抛错、第二次拿到商品：瞬时错误同样重试。
    func test_errorThenProduct_returnsLoaded() async {
        let script = FetchScript(results: [.failure(TransientError()), .value("¥9.90")])
        let sleeper = DelayRecorder()

        let outcome = await ProductLoadRunner.load(
            sleep: sleeper.sleep,
            fetch: script.fetch
        )

        XCTAssertEqual(outcome, .loaded("¥9.90"))
        XCTAssertEqual(script.callCount, 2)
        XCTAssertEqual(sleeper.delays.count, 1)
    }

    /// 三次都空：判定不可用，不再无限重试。
    func test_allEmpty_returnsUnavailableAfterMaxAttempts() async {
        let script = FetchScript<String>(results: [.empty, .empty, .empty])
        let sleeper = DelayRecorder()

        let outcome = await ProductLoadRunner.load(
            sleep: sleeper.sleep,
            fetch: script.fetch
        )

        XCTAssertEqual(outcome, .unavailable)
        XCTAssertEqual(script.callCount, ProductLoadRunner.maxAttempts)
        XCTAssertEqual(sleeper.delays.count, ProductLoadRunner.maxAttempts - 1)
    }

    /// 三次都抛错：返回最后一次错误。
    func test_allErrors_returnsLastFailure() async {
        let script = FetchScript<String>(results: [
            .failure(TransientError()),
            .failure(TransientError()),
            .failure(TransientError()),
        ])

        let outcome = await ProductLoadRunner.load(
            sleep: { _ in },
            fetch: script.fetch
        )

        XCTAssertEqual(outcome, .failed(TransientError()))
        XCTAssertEqual(script.callCount, ProductLoadRunner.maxAttempts)
    }

    /// 首次即拿到商品：不重试、不睡。
    func test_firstSuccess_doesNotRetry() async {
        let script = FetchScript(results: [.value("$1.99")])
        let sleeper = DelayRecorder()

        let outcome = await ProductLoadRunner.load(
            sleep: sleeper.sleep,
            fetch: script.fetch
        )

        XCTAssertEqual(outcome, .loaded("$1.99"))
        XCTAssertEqual(script.callCount, 1)
        XCTAssertTrue(sleeper.delays.isEmpty)
    }
}

/// 按预定序列返回空 / 值 / 错误，记录调用次数。
private final class FetchScript<Value: Equatable>: @unchecked Sendable {
    /// 单次 fetch 的预定结果。
    enum Result {
        case empty
        case value(Value)
        case failure(any Error)
    }

    /// 已执行的 fetch 次数。
    private(set) var callCount = 0
    private let results: [Result]

    /// - Parameter results: 按调用顺序消耗；超出则视为空。
    init(results: [Result]) {
        self.results = results
    }

    /// 消耗下一条预定结果。
    func fetch() async throws -> Value? {
        let index = callCount
        callCount += 1
        guard index < results.count else { return nil }
        switch results[index] {
        case .empty:
            return nil
        case let .value(value):
            return value
        case let .failure(error):
            throw error
        }
    }
}

/// 记录重试间隔，测试不真实等待。
private final class DelayRecorder: @unchecked Sendable {
    /// 各次 sleep 收到的纳秒。
    private(set) var delays: [UInt64] = []

    /// 只记账，立即返回。
    func sleep(_ nanoseconds: UInt64) async {
        delays.append(nanoseconds)
    }
}
