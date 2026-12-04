#if os(macOS)
import Foundation
import ESharedCore

/// 弹框的商品展示文案。ID 必须对应真实商品，价格由购买服务提供。
public struct EMacPaywallPlan: Identifiable {
    /// 控制续订说明和本地化计费周期；未指定时保持宿主原有的自定义方案展示。
    public enum Billing { case monthly, annual, lifetime }

    public let id: String
    public let title: String
    public let detail: String?
    public let isRecommended: Bool
    public let purchaseTitle: String?
    public let priceSuffix: String?
    public let billing: Billing?

    /// priceSuffix 可附加在 StoreKit 本地化价格后，说明计费周期和续订条款。
    public init(
        id: String,
        title: String,
        detail: String? = nil,
        isRecommended: Bool = false,
        purchaseTitle: String? = nil,
        priceSuffix: String? = nil,
        billing: Billing? = nil
    ) {
        self.id = id
        self.title = title
        self.detail = detail
        self.isRecommended = isRecommended
        self.purchaseTitle = purchaseTitle
        self.priceSuffix = priceSuffix
        self.billing = billing
    }
}

/// 一条权益对比。缺省列表示该档未提供此权益。
public struct EMacPaywallFeature {
    public let title: String
    public let free: String?
    public let paid: String?

    public init(title: String, free: String? = nil, paid: String? = nil) {
        self.title = title
        self.free = free
        self.paid = paid
    }
}

/// 每个弹框独立的展示配置。调用方传入当前语言的文本和协议链接。
public struct EMacPaywallConfiguration {
    public let title: String
    public let subtitle: String?
    public let plans: [EMacPaywallPlan]
    public let features: [EMacPaywallFeature]
    public let termsURL: URL?
    public let privacyURL: URL?
    public let restoreProductIDs: Set<String>
    public let freeTierTitle: String?
    public let paidTierTitle: String?
    public let planNotice: String?
    public let subscriptionDetails: String?
    public let manageSubscriptionURL: URL?

    public init(
        title: String,
        subtitle: String? = nil,
        plans: [EMacPaywallPlan],
        features: [EMacPaywallFeature] = [],
        termsURL: URL? = nil,
        privacyURL: URL? = nil,
        restoreProductIDs: Set<String>? = nil,
        freeTierTitle: String? = nil,
        paidTierTitle: String? = nil,
        planNotice: String? = nil,
        subscriptionDetails: String? = nil,
        manageSubscriptionURL: URL? = nil
    ) {
        self.title = title
        self.subtitle = subtitle
        var seen = Set<String>()
        self.plans = plans.filter { !$0.id.isEmpty && seen.insert($0.id).inserted }
        self.features = features
        self.termsURL = termsURL
        self.privacyURL = privacyURL
        self.freeTierTitle = freeTierTitle
        self.paidTierTitle = paidTierTitle
        self.planNotice = planNotice
        self.subscriptionDetails = subscriptionDetails
        self.manageSubscriptionURL = manageSubscriptionURL
        // 宿主可隐藏已持有的订阅方案，但恢复时仍检查这些商品。
        self.restoreProductIDs = restoreProductIDs ?? Set(self.plans.map(\.id))
    }
}

extension EMacPaywallConfiguration {
    /// 缺少推荐商品价格时优先展示可购方案；全未加载时仍可展示预选方案和重试状态。
    func selectedPlan(id: String?, snapshot: EPurchaseSnapshot) -> EMacPaywallPlan? {
        let available = plans.filter { snapshot.canPurchase($0.id) }
        return available.first { $0.id == id } ?? available.first(where: \.isRecommended) ?? available.first
            ?? plans.first { snapshot.purchasedProductIDs.contains($0.id) } ?? plans.first(where: \.isRecommended) ?? plans.first
    }
}

#endif
