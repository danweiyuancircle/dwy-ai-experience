import Foundation
import Observation
import StoreKit

/// StoreKit 的购买结果。待批准和取消都不授予权益。
public enum StoreKitPurchaseOutcome: Sendable, Equatable {
    case purchased
    case cancelled
    case pending
}

/// 管理非消耗型商品和自动续订商品。应用持有一个实例，并按实际权益决定功能访问。
@MainActor
@Observable
public final class EStoreKitPurchaseStore {
    /// 已加载且类型受支持的商品，价格使用 StoreKit 的本地化值。
    public private(set) var products: [Product] = []
    public private(set) var productLoadError: String?
    /// 权益扫描失败时保留已确认快照，并将错误提供给宿主。
    public private(set) var entitlementError: String?
    public private(set) var purchasingProductID: String?
    public var isPurchasing: Bool { purchasingProductID != nil }
    public private(set) var entitlementRefreshError: (any Error)?
    private var configuration: EPurchaseConfiguration?
    private var subscriptionStatuses: @MainActor (String) async throws -> [Product.SubscriptionInfo.Status] = {
        try await Product.SubscriptionInfo.status(for: $0)
    }

    #if DEBUG
    @ObservationIgnored private var defaults: UserDefaults?
    /// 只改变使用权限，不能把调试值写入已验签商品集合或跨进程购买记录。
    public var debugUnlockAll = false {
        didSet { defaults?.set(debugUnlockAll, forKey: PurchaseAccess.debugUnlockKey) }
    }
    private var unlocked: Bool { debugUnlockAll }
    #else
    private var unlocked: Bool { false }
    #endif
    public private(set) var isRestoring = false
    public private(set) var hasLoadedEntitlements = false
    public var isLoadingProducts: Bool { productLoad != nil }

    /// 当前有效商品。首轮读取完成前可通过 hasLoadedEntitlements 区分未知与未购。
    public var purchasedProductIDs: Set<String> {
        let now = Date()
        return Set(entitlements.compactMap { id, entry in entry.access.isActive(at: now) ? id : nil })
    }

    /// 付费墙使用当前显示权益，真实商品集合保留给持久化与扩展同步。
    var displayedIDs: Set<String> {
        if unlocked, let configuration { return [configuration.lifetime] }
        return purchasedProductIDs
    }

    public var entitlementsLoaded: Bool { unlocked || hasLoadedEntitlements }
    public var storeKitPurchased: Bool { !purchasedProductIDs.isEmpty }
    public var isPurchased: Bool { unlocked || storeKitPurchased }
    public var isLifetimePurchased: Bool {
        unlocked || entitlements.values.contains { $0.transaction.productType == .nonConsumable }
    }

    private var subscription: Entry? {
        let now = Date()
        return entitlements.values.compactMap { entry -> (Entry, Date)? in
            guard let end = entry.access.expirationDate, end > now else { return nil }
            return (entry, end)
        }.max { $0.1 < $1.1 }?.0
    }

    public var hasActiveSubscription: Bool { !unlocked && subscription != nil }
    public var subscriptionProductID: String? { subscription?.transaction.productID }
    public var subscriptionEnvironment: AppStore.Environment? { subscription?.transaction.environment }
    /// 只有生产订阅可跳转到当前账号的正式订阅管理页。
    public var canManageSubscription: Bool { hasActiveSubscription && subscriptionEnvironment == .production }
    public var subscriptionWillAutoRenew: Bool? { subscription?.willAutoRenew }
    public var subscriptionRenewalDate: Date? { subscription?.renewalDate }

    /// 当前已确认的最长有效订阅期限，含 StoreKit 已验签的宽限期。
    public var subscriptionExpirationDate: Date? {
        subscription?.access.expirationDate
    }

    private let productIDs: Set<String>
    private let supportedTypes: Set<Product.ProductType>
    private let expectedTypes: [String: Product.ProductType]
    private var entitlements: [String: Entry] = [:]
    private var productLoad: Task<Void, Never>?
    @ObservationIgnored private var entitlementLoad: Task<Void, any Error>?
    @ObservationIgnored private var updates: Task<Void, Never>?
    @ObservationIgnored private var subscriptionUpdates: Task<Void, Never>?
    @ObservationIgnored private var expiration: Task<Void, Never>?
    @ObservationIgnored private var entitlementGeneration = 0
    @ObservationIgnored private var recentTransactions: [String: Transaction] = [:]
    @ObservationIgnored private var invalidatedIDs = InvalidatedTransactions()
    @ObservationIgnored var onEntitlementChange: (@MainActor (EStoreKitPurchaseStore) -> Void)?

    private struct Entry {
        let transaction: Transaction
        let access: StoreKitPurchaseEntitlement
        var willAutoRenew: Bool?
        var renewalDate: Date?
    }

    /// 应用根持有一个实例。defaults 用于调试开关，扩展应用可传入 App Group。
    public convenience init(
        configuration: EPurchaseConfiguration, defaults: UserDefaults = .standard,
        subscriptionStatuses: @escaping @MainActor (String) async throws -> [Product.SubscriptionInfo.Status] = {
            try await Product.SubscriptionInfo.status(for: $0)
        },
        onEntitlementChange: (@MainActor (EStoreKitPurchaseStore) -> Void)? = nil
    ) {
        self.init(productTypes: configuration.productTypes, onEntitlementChange: onEntitlementChange)
        self.configuration = configuration
        self.subscriptionStatuses = subscriptionStatuses
        #if DEBUG
        self.defaults = defaults
        debugUnlockAll = defaults.bool(forKey: PurchaseAccess.debugUnlockKey)
        #endif
        startIfNeeded()
    }

    public var product: Product? { products.first { $0.id == configuration?.lifetime } }
    public var monthlyProduct: Product? { products.first { $0.id == configuration?.monthly } }
    public var annualProduct: Product? { products.first { $0.id == configuration?.annual } }
    public var canPurchase: Bool { product != nil && !isLifetimePurchased && idle }
    public var canPurchaseMonthly: Bool { monthlyProduct != nil && !isPurchased && idle }
    public var canPurchaseAnnual: Bool { annualProduct != nil && !isPurchased && idle }
    private var idle: Bool { entitlementsLoaded && !isPurchasing && !isRestoring }

    var purchasableIDs: Set<String>? {
        guard let configuration else { return nil }
        return Set([canPurchase ? configuration.lifetime : nil,
                    canPurchaseMonthly ? configuration.monthly : nil,
                    canPurchaseAnnual ? configuration.annual : nil].compactMap { $0 })
    }

    /// 首次功能检查等待已验签结果。查询失败时通过 entitlementError 区分未知和未购。
    public func waitEntitlementsLoaded() async -> Bool {
        if !entitlementsLoaded { try? await refreshEntitlements() }
        return entitlementsLoaded
    }

    /// 使用 App Store Connect 或 StoreKit 测试配置中的商品 ID。月付、年付和买断可一起配置。
    public convenience init(productIDs: [String]) {
        self.init(productIDs: productIDs, supportedTypes: [.nonConsumable, .autoRenewable])
    }

    /// 约束每个 ID 的商品类型。可将成功应用的权益快照同步给宿主的其他进程。
    public convenience init(
        productTypes: [String: Product.ProductType],
        onEntitlementChange: (@MainActor (EStoreKitPurchaseStore) -> Void)? = nil
    ) {
        self.init(
            productIDs: Array(productTypes.keys),
            supportedTypes: Set(productTypes.values).intersection([.nonConsumable, .autoRenewable]),
            expectedTypes: productTypes
        )
        self.onEntitlementChange = onEntitlementChange
    }

    init(productIDs: [String], supportedTypes: Set<Product.ProductType>, expectedTypes: [String: Product.ProductType] = [:]) {
        self.productIDs = Set(productIDs)
        self.supportedTypes = supportedTypes
        self.expectedTypes = expectedTypes
    }

    deinit {
        updates?.cancel()
        subscriptionUpdates?.cancel()
        expiration?.cancel()
    }

    /// 应用启动调用。幂等地监听后续交易，同时加载商品和当前权益。
    public func startIfNeeded() {
        guard updates == nil else { return }
        startListening()
        Task { [weak self] in await self?.reloadProducts() }
    }

    /// 更新商品价格和权益。商品读取失败写入 productLoadError 供界面展示。
    public func reloadProducts() async {
        startListening()
        async let load: Void = loadProducts()
        // 权益失败由 entitlementError 保留，仍完成商品价格读取。
        try? await refreshEntitlements()
        await load
    }

    /// 刷新当前权益，适用于 App 回到前台或需要再次确认功能授权时。
    public func refreshEntitlements() async throws {
        startListening()
        if let entitlementLoad {
            try await entitlementLoad.value
            return
        }
        let task = Task<Void, any Error> { [weak self] in try await self?.scanEntitlements() }
        entitlementLoad = task
        try await task.value
    }

    /// 购买配置中的商品。已持有对应权益时直接返回购买成功，避免重复触发系统付款。
    public func purchase(_ productID: String) async throws -> StoreKitPurchaseOutcome {
        guard !unlocked else { throw StoreError.developerMode }
        guard productIDs.contains(productID) else { throw StoreError.productUnavailable }
        guard !isPurchasing, !isRestoring else { throw OperationError.inProgress }
        purchasingProductID = productID
        defer { purchasingProductID = nil }
        try await refreshEntitlements()
        if purchasedProductIDs.contains(productID) { return .purchased }
        if !products.contains(where: { $0.id == productID }) { await loadProducts() }
        guard let product = products.first(where: { $0.id == productID }) else { throw StoreError.productUnavailable }

        guard !unlocked else { throw StoreError.developerMode }
        if purchasedProductIDs.contains(productID) { return .purchased }
        if let configuration, productID != configuration.lifetime, storeKitPurchased {
            throw StoreError.productUnavailable
        }
        switch try await product.purchase() {
        case let .success(.verified(transaction)):
            guard transaction.productID == productID, supports(transaction),
                  let entry = entry(for: transaction)
            else { throw OperationError.inactiveEntitlement }
            record(transaction, entry: entry)
            await transaction.finish()
            if transaction.productType == .autoRenewable { try? await refreshEntitlements() }
            guard purchasedProductIDs.contains(productID) else { throw OperationError.inactiveEntitlement }
            return .purchased
        case .success(.unverified):
            throw StoreError.unverified
        case .userCancelled:
            return .cancelled
        case .pending:
            return .pending
        @unknown default:
            throw StoreError.unverified
        }
    }

    /// 用户明确发起恢复时同步 App Store，随后刷新已验证权益。
    public func restore() async throws {
        guard !unlocked else { throw StoreError.developerMode }
        guard !isPurchasing, !isRestoring else { throw OperationError.inProgress }
        isRestoring = true
        defer { isRestoring = false }
        startListening()
        try await AppStore.sync()
        entitlementGeneration &+= 1
        try await refreshEntitlements()
        if !storeKitPurchased, let entitlementRefreshError { throw entitlementRefreshError }
    }

    private func startListening() {
        guard updates == nil else { return }
        updates = Task { [weak self] in
            for await result in Transaction.updates {
                guard let self else { return }
                switch result {
                case let .verified(transaction) where self.supports(transaction):
                    self.record(transaction, entry: self.entry(for: transaction))
                    try? await self.refreshEntitlements()
                    await transaction.finish()
                case let .unverified(transaction, _) where self.productIDs.contains(transaction.productID):
                    self.entitlementError = StoreError.unverified.localizedDescription
                default:
                    break
                }
            }
        }
        guard supportedTypes.contains(.autoRenewable) else { return }
        subscriptionUpdates = Task { [weak self] in
            for await _ in Product.SubscriptionInfo.Status.updates {
                guard let self else { return }
                // 宽限期变化可能没有新交易，旧快照必须重新读取。
                self.entitlementGeneration &+= 1
                try? await self.refreshEntitlements()
            }
        }
    }

    func loadProducts() async {
        if let productLoad {
            await productLoad.value
            return
        }
        let task = Task<Void, Never> { [weak self] in
            guard let self else { return }
            defer { self.productLoad = nil }
            let ids = self.productIDs
            var loaded = [Product]()
            var failure: (any Error)?
            // 单个未上架商品不能阻止其他方案加载。
            await withTaskGroup(of: ProductLoadOutcome<Product>.self) { group in
                for id in ids {
                    group.addTask {
                        await ProductLoadRunner.load {
                            try await Product.products(for: [id]).first { $0.id == id && !$0.displayPrice.isEmpty }
                        }
                    }
                }
                for await outcome in group {
                    switch outcome {
                    case .loaded(let product):
                        if self.supports(productID: product.id, type: product.type) { loaded.append(product) }
                    case .failed(let error): failure = error
                    case .unavailable: break
                    }
                }
            }
            self.products = loaded.sorted { $0.id < $1.id }
            self.productLoadError = loaded.count == ids.count ? nil :
                (failure ?? StoreError.productUnavailable).localizedDescription
        }
        productLoad = task
        await task.value
    }

    private func supports(_ transaction: Transaction) -> Bool {
        supports(productID: transaction.productID, type: transaction.productType)
    }

    private func supports(productID: String, type: Product.ProductType) -> Bool {
        productIDs.contains(productID) && supportedTypes.contains(type) &&
            (expectedTypes[productID].map { $0 == type } ?? true)
    }

    // 不同 StoreKit 序列的投影可能短暂不一致。只排除已撤销的交易，允许同一商品重新购买。
    private func invalidated(_ transaction: Transaction, revoked: Bool = false) -> Bool {
        invalidatedIDs.contains(transaction.id, revoked: revoked || transaction.revocationDate != nil || transaction.isUpgraded)
    }

    private func record(_ transaction: Transaction, entry: Entry?) {
        let revoked = invalidated(transaction)
        let id = transaction.productID
        let newest = recentTransactions[id] ?? entitlements[id]?.transaction
        if let newest, newest.purchaseDate > transaction.purchaseDate { return }
        entitlementGeneration &+= 1
        // StoreKit 的当前权益序列可能稍晚才收录刚在本机交付的交易。
        recentTransactions[id] = transaction
        if revoked {
            recentTransactions[id] = nil
            entitlements.removeValue(forKey: id)
        } else if let entry {
            entitlements[id] = entry
        }
        publishEntitlements()
    }

    private func scanEntitlements() async throws {
        defer { entitlementLoad = nil }
        repeat {
            let generation = entitlementGeneration
            do {
                let (next, confirmed, statusError) = try await readEntitlements(pending: recentTransactions)
                // 扫描挂起期间若有购买或恢复，重读以防旧快照覆盖新交易。
                guard generation == entitlementGeneration else { continue }
                for id in confirmed { recentTransactions.removeValue(forKey: id) }
                entitlements = next
                hasLoadedEntitlements = true
                entitlementRefreshError = statusError
                entitlementError = statusError?.localizedDescription
                publishEntitlements()
                return
            } catch {
                guard generation == entitlementGeneration else { continue }
                entitlementRefreshError = error
                entitlementError = error.localizedDescription
                throw error
            }
        } while !Task.isCancelled
    }

    private func readEntitlements(pending: [String: Transaction]) async throws -> ([String: Entry], Set<String>, (any Error)?) {
        var groups = Set(products.compactMap { $0.subscription?.subscriptionGroupID })
        var next: [String: Entry] = [:]
        var confirmed = Set<String>()
        var statusError: (any Error)?
        for await result in Transaction.currentEntitlements {
            guard let transaction = verifiedTransaction(result, error: &statusError) else { continue }
            let id = transaction.productID
            if let recent = pending[id] {
                guard transaction.id == recent.id || transaction.purchaseDate > recent.purchaseDate else { continue }
                confirmed.insert(id)
            }
            guard !invalidated(transaction) else { continue }
            if let group = transaction.subscriptionGroupID { groups.insert(group) }
            next[id] = entry(for: transaction)
        }
        for (id, transaction) in pending where !confirmed.contains(id) {
            if let group = transaction.subscriptionGroupID { groups.insert(group) }
            if case let .verified(latest)? = await Transaction.latest(for: id),
               latest.purchaseDate > transaction.purchaseDate ||
               (latest.id == transaction.id && (latest.revocationDate != nil || latest.isUpgraded)) {
                confirmed.insert(id)
                if !invalidated(latest), supports(latest) { next[id] = entry(for: latest) }
            } else if !invalidated(transaction), let entry = entry(for: transaction) {
                next[id] = entry
            }
        }
        for group in groups {
            do {
                for status in try await subscriptionStatuses(group) {
                    guard let transaction = verifiedTransaction(status.transaction, error: &statusError),
                          transaction.subscriptionGroupID == group else { continue }
                    let id = transaction.productID
                    // 不让上一期状态或迟到的续订回调恢复已退款的交易。
                    if let recent = pending[id], recent.purchaseDate > transaction.purchaseDate { continue }
                    if let existing = next[id], existing.transaction.purchaseDate > transaction.purchaseDate { continue }
                    guard !invalidated(transaction, revoked: status.state == .revoked),
                          status.state == .subscribed || status.state == .inGracePeriod else {
                        confirmed.insert(id)
                        if next[id]?.transaction.id == transaction.id { next[id] = nil }
                        continue
                    }
                    guard case let .verified(renewal) = status.renewalInfo else {
                        statusError = StoreError.unverified
                        continue
                    }
                    let grace = status.state == .inGracePeriod ? renewal.gracePeriodExpirationDate : nil
                    var current = entry(for: transaction, grace: grace)
                    current?.willAutoRenew = renewal.willAutoRenew
                    if status.state == .subscribed, renewal.willAutoRenew,
                       let date = renewal.renewalDate, date > Date() {
                        current?.renewalDate = date
                    }
                    next[id] = current
                }
            } catch {
                // 状态服务失败不能否定 currentEntitlements 已验签的有效付款期。
                statusError = error
            }
        }
        return (next, confirmed, statusError)
    }

    private func verifiedTransaction(_ result: VerificationResult<Transaction>, error: inout (any Error)?) -> Transaction? {
        switch result {
        case let .verified(transaction):
            return supports(transaction) ? transaction : nil
        case let .unverified(transaction, _):
            if productIDs.contains(transaction.productID) { error = StoreError.unverified }
            return nil
        }
    }

    private func entry(for transaction: Transaction, grace: Date? = nil) -> Entry? {
        StoreKitPurchaseEntitlement.resolve(
            productType: transaction.productType,
            expirationDate: transaction.expirationDate,
            revocationDate: transaction.revocationDate,
            isUpgraded: transaction.isUpgraded,
            gracePeriodExpirationDate: grace,
            now: Date()
        ).map { Entry(transaction: transaction, access: $0) }
    }

    private func publishEntitlements() {
        expiration?.cancel()
        if let deadline = entitlements.values.compactMap({ $0.access.expirationDate }).min() {
            let delay = max(0, deadline.timeIntervalSinceNow)
            expiration = Task { [weak self] in
                do { try await Task.sleep(for: .seconds(delay)) }
                catch { return }
                try? await self?.refreshEntitlements()
            }
        }
        onEntitlementChange?(self)
    }

    /// 交易互斥或验签后缺少可交付权益。
    public enum OperationError: LocalizedError {
        case inProgress
        case inactiveEntitlement

        public var errorDescription: String? {
            switch self {
            case .inProgress: String(localized: "A purchase or restore is already in progress.")
            case .inactiveEntitlement: String(localized: "The App Store hasn’t confirmed access to this purchase.")
            }
        }
    }
}

struct InvalidatedTransactions {
    private var ids = Set<UInt64>()

    mutating func contains(_ id: UInt64, revoked: Bool) -> Bool {
        if revoked { ids.insert(id) }
        return ids.contains(id)
    }
}

enum StoreKitPurchaseEntitlement: Equatable {
    case lifetime
    case subscription(until: Date)

    var expirationDate: Date? {
        if case let .subscription(until) = self { return until }
        return nil
    }

    func isActive(at date: Date) -> Bool { expirationDate.map { $0 > date } ?? true }

    /// 宽限期只接收已验签且处于宽限期的续订状态。
    static func resolve(
        productType: Product.ProductType,
        expirationDate: Date?,
        revocationDate: Date?,
        isUpgraded: Bool,
        gracePeriodExpirationDate: Date?,
        now: Date
    ) -> Self? {
        guard revocationDate == nil, !isUpgraded else { return nil }
        if productType == .nonConsumable { return .lifetime }
        guard productType == .autoRenewable, let expirationDate else { return nil }
        let end = max(expirationDate, gracePeriodExpirationDate ?? expirationDate)
        return end > now ? .subscription(until: end) : nil
    }
}
