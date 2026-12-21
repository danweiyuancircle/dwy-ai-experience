import XCTest
import StoreKit
@testable import ESharedCore

final class ProAccessTests: XCTestCase {
    func testLateSubscriptionCannotUndoRefundButNewPaymentWorks() {
        var invalidated = InvalidatedTransactions()
        XCTAssertFalse(invalidated.contains(1, revoked: false))
        XCTAssertTrue(invalidated.contains(1, revoked: true))
        XCTAssertTrue(invalidated.contains(1, revoked: false))
        XCTAssertFalse(invalidated.contains(2, revoked: false))
    }

    func testDisablingUnlockRestoresPaidTrialOrFreeWithoutChangingPaidRecord() {
        let now = Date()
        for lifetime in [false, true] {
            for subscribed in [false, true] {
                for trial in [false, true] {
                    for unlock in [true, false] {
                        let access = EPurchaseAccess(lifetime: lifetime,
                            subscriptionExpiration: subscribed ? now.addingTimeInterval(1) : now,
                            trialExpiration: trial ? now.addingTimeInterval(1) : now,
                            debugUnlocked: unlock, now: now)
                        #if DEBUG
                        let forced = unlock
                        #else
                        let forced = false
                        #endif
                        XCTAssertEqual(access.hasPaidAccess, lifetime || subscribed)
                        XCTAssertEqual(access.isLifetimePurchased, lifetime || forced)
                        XCTAssertEqual(access.hasActiveSubscription, subscribed && !forced)
                        XCTAssertEqual(access.isTrialActive, trial && !forced)
                        XCTAssertEqual(access.isPro, forced || lifetime || subscribed || trial)
                    }
                }
            }
        }
    }

    func testPlansWithoutSubscriptionOnlyRegisterLifetime() {
        XCTAssertEqual(EPurchaseConfiguration(lifetime: "pro").productTypes, ["pro": .nonConsumable])
        let plans = EPurchaseConfiguration(lifetime: "pro", monthly: "m", annual: "y")
        XCTAssertEqual(plans.productTypes, ["pro": .nonConsumable, "m": .autoRenewable, "y": .autoRenewable])
    }

    #if DEBUG
    @MainActor
    func testUnlockDoesNotPublishFakeTransactionsOrStartPayment() async throws {
        let key = UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: key))
        defer { defaults.removePersistentDomain(forName: key) }
        let store = EStoreKitPurchaseStore(configuration: .init(lifetime: "test.pro"), defaults: defaults)
        store.debugUnlockAll = true
        XCTAssertTrue(store.isLifetimePurchased)
        XCTAssertFalse(store.canManageSubscription)
        XCTAssertTrue(store.entitlementsLoaded)
        XCTAssertFalse(store.storeKitPurchased)
        XCTAssertTrue(store.purchasedProductIDs.isEmpty)
        XCTAssertEqual(EPurchaseStore(storeKitStore: store).snapshot().purchasedProductIDs, ["test.pro"])
        do {
            _ = try await store.purchase("test.pro")
            XCTFail("Should not start an actual payment")
        } catch StoreError.developerMode {}
        do {
            try await store.restore()
            XCTFail("Should not sync the account")
        } catch StoreError.developerMode {}
        store.debugUnlockAll = false
        XCTAssertFalse(store.isPurchased)
        XCTAssertFalse(defaults.bool(forKey: PurchaseAccess.debugUnlockKey))
    }
    #endif
}
