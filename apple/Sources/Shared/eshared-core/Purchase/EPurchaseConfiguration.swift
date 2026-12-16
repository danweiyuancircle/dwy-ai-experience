import Foundation
import StoreKit

/// 单一专业版的商品目录。未提供的周期不查价、不展示，商品 ID 必须互不相同。
public struct EPurchaseConfiguration: Sendable {
    public let lifetime: String
    public let monthly: String?
    public let annual: String?

    public init(lifetime: String, monthly: String? = nil, annual: String? = nil) {
        self.lifetime = lifetime
        self.monthly = monthly
        self.annual = annual
    }

    var productTypes: [String: Product.ProductType] {
        var types: [String: Product.ProductType] = [lifetime: .nonConsumable]
        for id in [monthly, annual].compactMap({ $0 }) where id != lifetime {
            types[id] = .autoRenewable
        }
        return types
    }
}

/// 主应用与扩展可使用同一时刻的权益。试用日期和已验签购买记录由宿主分别提供。
public struct EPurchaseAccess: Sendable {
    /// 只能用于真实付费判断，不包含试用或调试开关。
    public let hasPaidAccess: Bool
    public let isLifetimePurchased: Bool
    public let hasActiveSubscription: Bool
    public let isTrialActive: Bool
    public var isPro: Bool { isLifetimePurchased || hasActiveSubscription || isTrialActive }

    public init(lifetime: Bool, subscriptionExpiration: Date?, trialExpiration: Date?,
                debugUnlocked: Bool, now: Date) {
        let subscribed = subscriptionExpiration.map { $0 > now } == true
        let unlocked = PurchaseAccess.isPurchased(storeKit: false, debugUnlock: debugUnlocked)
        hasPaidAccess = lifetime || subscribed
        isLifetimePurchased = lifetime || unlocked
        hasActiveSubscription = subscribed && !unlocked
        isTrialActive = trialExpiration.map { $0 > now } == true && !unlocked
    }
}
