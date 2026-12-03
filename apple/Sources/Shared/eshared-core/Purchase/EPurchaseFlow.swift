import Foundation
import Observation
import StoreKit

/// 一次付费页展示的购买状态机：防重入、迟到结果隔离、延迟交易确认。界面由各平台自行实现。
@MainActor
@Observable
package final class EPurchaseFlow {
    package init() {}
    package enum Operation { case idle, loading, buying, restoring }
    package enum Notice { case pending, noPurchases, unconfirmed, failed(String) }

    package private(set) var operation = Operation.idle
    package private(set) var notice: Notice?
    package private(set) var pendingProductID: String?
    @ObservationIgnored private var session = 0
    @ObservationIgnored private var isPresented = false
    @ObservationIgnored private var unlocked = Set<String>()

    @discardableResult
    package func begin() -> Int {
        session &+= 1
        isPresented = true
        operation = .idle
        notice = nil
        pendingProductID = nil
        unlocked = []
        return session
    }

    package func dismissed() -> Set<String> {
        deactivate(session)
        return takeUnlocked()
    }

    package func takeUnlocked() -> Set<String> {
        defer { unlocked = [] }
        return unlocked
    }

    package func isCurrent(_ session: Int?) -> Bool {
        isPresented && self.session == session
    }

    package func deactivate(_ presentation: Int?) {
        guard isCurrent(presentation) else { return }
        session &+= 1
        isPresented = false
    }

    package func load(store: EPurchaseStore) async {
        guard isPresented, operation == .idle else { return }
        let session = self.session
        operation = .loading
        defer { if self.session == session { operation = .idle } }
        if pendingProductID == nil { notice = nil }
        do { try await store.load() }
        catch {
            guard self.session == session, !Task.isCancelled else { return }
            notice = .failed(error.localizedDescription)
        }
    }

    package func buy(_ id: String, store: EPurchaseStore) async -> Bool {
        guard isPresented, operation == .idle, pendingProductID == nil, unlocked.isEmpty else { return false }
        let snapshot = store.snapshot()
        guard snapshot.canPurchase(id) else { return false }
        let session = self.session
        operation = .buying
        notice = nil
        defer { if self.session == session { operation = .idle } }
        do {
            let result = try await store.purchase(id)
            guard self.session == session else { return false }
            switch result {
            case .purchased:
                if store.snapshot().purchasedProductIDs.contains(id) { return unlock([id]) }
                notice = .unconfirmed
            case .pending:
                if store.snapshot().purchasedProductIDs.contains(id) { return unlock([id]) }
                pendingProductID = id
                notice = .pending
            case .cancelled:
                break
            }
        } catch {
            guard self.session == session, !Task.isCancelled else { return false }
            notice = .failed(error.localizedDescription)
        }
        return false
    }

    package func restore(configured: Set<String>, store: EPurchaseStore) async -> Bool {
        guard isPresented, operation == .idle, unlocked.isEmpty else { return false }
        let session = self.session
        operation = .restoring
        defer { if self.session == session { operation = .idle } }
        do {
            try await store.restore()
            guard self.session == session else { return false }
            let restored = store.snapshot().purchasedProductIDs.intersection(configured)
            if !restored.isEmpty { return unlock(restored) }
            notice = pendingProductID == nil ? .noPurchases : .pending
        } catch StoreKitError.userCancelled {
            return false
        } catch {
            guard self.session == session, !Task.isCancelled else { return false }
            notice = .failed(error.localizedDescription)
        }
        return false
    }

    package func confirmPending(_ purchased: Set<String>) -> Bool {
        guard isPresented, operation == .idle, let pendingProductID, purchased.contains(pendingProductID) else { return false }
        return unlock([pendingProductID])
    }

    private func unlock(_ ids: Set<String>) -> Bool {
        guard unlocked.isEmpty else { return false }
        pendingProductID = nil
        unlocked = ids
        return true
    }
}
