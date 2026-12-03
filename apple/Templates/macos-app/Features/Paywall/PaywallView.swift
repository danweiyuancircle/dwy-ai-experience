import BusinessKitMac
import BizFoundation
import L10nKit
import SwiftUI

/// 模板的 StoreKit 目录只配置了买断；增加订阅时传入对应的真实商品和计费周期。
enum PaywallConfiguration {
    @MainActor
    static func make(locale: Locale) -> MacPaywallConfiguration {
        MacPaywallConfiguration(
            title: loc("paywall_title"),
            subtitle: loc("paywall_body"),
            plans: [MacPaywallPlan(id: AppConfig.unlockProductID, title: loc("paywall_once"), billing: .lifetime)],
            privacyURL: AppConfig.privacyURL(localeIdentifier: locale.identifier)
        )
    }
}
