import Foundation
import StoreKit

/// 支付服务此刻的真实价格和有效权益，Mac 与 iOS 付费页共用。价格为空的商品不会触发购买。
public struct EPurchaseSnapshot {
    public let prices: [String: String]
    public let purchasedProductIDs: Set<String>
    public let loadError: String?
    private let purchasableProductIDs: Set<String>?
    public let isLoadingProducts: Bool

    public init(prices: [String: String], purchasedProductIDs: Set<String> = [], loadError: String? = nil,
                purchasableProductIDs: Set<String>? = nil, isLoadingProducts: Bool = false) {
        self.prices = prices.filter { !$0.value.isEmpty }
        self.purchasedProductIDs = purchasedProductIDs
        self.loadError = loadError
        self.purchasableProductIDs = purchasableProductIDs
        self.isLoadingProducts = isLoadingProducts
    }

    /// 商品必须有真实价格、尚未拥有且通过宿主实时购买条件。
    public func canPurchase(_ id: String) -> Bool {
        prices[id] != nil && !purchasedProductIDs.contains(id) && (purchasableProductIDs?.contains(id) ?? true)
    }
}

/// 主线程支付接点，Mac 与 iOS 付费页共用。自有服务应在购买或恢复返回前更新可观察快照。
@MainActor
public struct EPurchaseStore {
    package let snapshot: @MainActor () -> EPurchaseSnapshot
    package let load: @MainActor () async throws -> Void
    package let purchase: @MainActor (String) async throws -> StoreKitPurchaseOutcome
    package let restore: @MainActor () async throws -> Void

    /// 保留应用现有支付服务。购后只依据 snapshot 的有效权益关闭弹框。
    public init(
        snapshot: @escaping @MainActor () -> EPurchaseSnapshot,
        load: @escaping @MainActor () async throws -> Void,
        purchase: @escaping @MainActor (String) async throws -> StoreKitPurchaseOutcome,
        restore: @escaping @MainActor () async throws -> Void
    ) {
        self.snapshot = snapshot
        self.load = load
        self.purchase = purchase
        self.restore = restore
    }

    /// 接入现有的单商品买断服务，可继续使用应用持有的实例。
    public init(lifetimeStore store: ELifetimeStore) {
        self.init(
            snapshot: {
                EPurchaseSnapshot(
                    prices: store.priceText.map { [store.productID: $0] } ?? [:],
                    purchasedProductIDs: store.isPurchased ? [store.productID] : [],
                    loadError: store.productLoadError
                )
            },
            load: { await store.reloadProduct() },
            purchase: { id in
                guard id == store.productID else { throw StoreError.productUnavailable }
                do { return try await store.purchase() ? .purchased : .cancelled }
                catch StoreError.pending { return .pending }
            },
            restore: { try await store.restore() }
        )
    }

    /// 直接对接支持买断与订阅的 StoreKit 服务。
    public init(storeKitStore store: EStoreKitPurchaseStore) {
        self.init(
            snapshot: {
                EPurchaseSnapshot(
                    prices: Dictionary(uniqueKeysWithValues: store.products.map { ($0.id, $0.displayPrice) }),
                    purchasedProductIDs: store.displayedIDs,
                    loadError: store.productLoadError ?? store.entitlementError,
                    purchasableProductIDs: store.purchasableIDs,
                    isLoadingProducts: store.isLoadingProducts
                )
            },
            load: { await store.reloadProducts() },
            purchase: { id in try await store.purchase(id) },
            restore: { try await store.restore() }
        )
    }
}
