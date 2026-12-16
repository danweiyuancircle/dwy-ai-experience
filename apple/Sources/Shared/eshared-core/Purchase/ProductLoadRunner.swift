import Foundation

/// 商品拉取结果。首次安装 StoreKit 目录未就绪时，空列表不是永久失败。
enum ProductLoadOutcome<Product> {
    /// 已拉到可展示商品。
    case loaded(Product)
    /// 用尽重试仍为空列表（协议未签 / 商品未挂版本等真失败）。
    case unavailable
    /// 用尽重试仍抛错（网络 / StoreKit 瞬时错误耗尽）。
    case failed(any Error)
}

extension ProductLoadOutcome: Sendable where Product: Sendable {}

extension ProductLoadOutcome: Equatable where Product: Equatable {
    /// 只比较业务形态：loaded 比值，failed 只比错误类型。
    /// 约束：测试与 UI 只关心「拿到 / 空 / 哪类错」，不比 Error 实例身份。
    /// StoreKit.Product 本身不 Equatable，Store 用 switch 而非 ==。
    static func == (lhs: Self, rhs: Self) -> Bool {
        switch (lhs, rhs) {
        case let (.loaded(a), .loaded(b)):
            return a == b
        case (.unavailable, .unavailable):
            return true
        case let (.failed(a), .failed(b)):
            return type(of: a) == type(of: b)
        default:
            return false
        }
    }
}

/// 首次下载拉 IAP 商品的重试编排。
///
/// App Store 刚装完时 `Product.products` 常返回空数组且不抛错，一次失败会被当成永久不可用。
/// 空结果与瞬时错误一律重试，次数有上限；成功立即停。
enum ProductLoadRunner {
    /// 最多拉取次数，含首次。
    static let maxAttempts = 3

    /// 第 i 次失败后的等待（纳秒）。长度 = maxAttempts - 1。
    static let delayNanoseconds: [UInt64] = [400_000_000, 1_200_000_000]

    /// 拉取商品：空结果或抛错则重试，直到拿到商品或用尽次数。
    ///
    /// - Parameters:
    ///   - maxAttempts: 最多拉取次数，含首次。
    ///   - delayNanoseconds: 第 i 次失败后的等待；不足则不再等。
    ///   - sleep: 可注入，测试只记账不真实等待。
    ///   - fetch: 返回商品；nil = 空列表；throw = 可重试错误。
    /// - Returns: loaded / unavailable / failed。
    static func load<Product: Sendable>(
        maxAttempts: Int = ProductLoadRunner.maxAttempts,
        delayNanoseconds: [UInt64] = ProductLoadRunner.delayNanoseconds,
        sleep: @Sendable (UInt64) async -> Void = { try? await Task.sleep(nanoseconds: $0) },
        fetch: @Sendable () async throws -> Product?
    ) async -> ProductLoadOutcome<Product> {
        var lastError: (any Error)?
        for attempt in 1...maxAttempts {
            if Task.isCancelled { return .failed(CancellationError()) }
            do {
                if let product = try await fetch() {
                    return .loaded(product)
                }
                lastError = nil
            } catch {
                lastError = error
            }
            if attempt < maxAttempts {
                let delayIndex = attempt - 1
                if delayIndex < delayNanoseconds.count {
                    await sleep(delayNanoseconds[delayIndex])
                }
            }
        }
        if let lastError {
            return .failed(lastError)
        }
        return .unavailable
    }
}
