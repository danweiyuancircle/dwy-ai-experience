#if os(iOS)
import CoreLocation
import ESharedKit

/// 系统定位范围与精度分别返回，精度降低不等同于拒绝定位。
public struct ELocationPermissionSnapshot: Sendable {
    public let state: PermissionState
    public let isPrecise: Bool
}

public extension EPermissions {
    /// 共享定位请求和精度快照。页面离开时取消等待任务。
    static let location = Location(manager: CLLocationManager(), validateUsageDescriptions: { try validateUsageDescriptions($0) })

    /// 定位 delegate 必须随请求保活；由门面保活，调用方可取消等待。
    @MainActor
    final class Location: NSObject, CLLocationManagerDelegate {
        private let manager: CLLocationManager
        private let validateUsageDescriptions: @MainActor ([String]) throws -> Void
        private var pending: CheckedContinuation<PermissionState, Error>?
        private var requesting = false

        init(manager: CLLocationManager, validateUsageDescriptions: @escaping @MainActor ([String]) throws -> Void) {
            self.manager = manager
            self.validateUsageDescriptions = validateUsageDescriptions
            super.init()
            manager.delegate = self
        }

        public var snapshot: ELocationPermissionSnapshot {
            ELocationPermissionSnapshot(state: Self.state(manager.authorizationStatus),
                                       isPrecise: manager.accuracyAuthorization == .fullAccuracy)
        }

        /// 首次请求等待状态确定；always 升级只发起申请并返回当前状态，宿主随后刷新 snapshot。
        /// 系统保持 whenInUse 时不保证发出 delegate 回调，不能把升级包装成必定完成的等待。
        public func request(always: Bool = false) async throws -> PermissionState {
            try Task.checkCancellation()
            guard !requesting else { throw ELocationPermissionError.requestInProgress }
            try validateUsageDescriptions(always
                ? ["NSLocationWhenInUseUsageDescription", "NSLocationAlwaysAndWhenInUseUsageDescription"]
                : ["NSLocationWhenInUseUsageDescription"])
            let current = snapshot.state
            guard current == .notDetermined || (always && current == .whenInUse) else { return current }
            if current == .whenInUse {
                manager.requestAlwaysAuthorization()
                return snapshot.state
            }
            requesting = true
            defer { requesting = false }
            return try await withTaskCancellationHandler {
                try await withCheckedThrowingContinuation { continuation in
                    pending = continuation
                    if always { manager.requestAlwaysAuthorization() }
                    else { manager.requestWhenInUseAuthorization() }
                }
            } onCancel: {
                Task { @MainActor [weak self] in self?.finish(.failure(CancellationError())) }
            }
        }

        /// delegate 回调由 CoreLocation 在创建 manager 的主线程派发。
        nonisolated public func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
            Task { @MainActor [weak self] in
                guard let self else { return }
                let state = self.snapshot.state
                guard state != .notDetermined else { return }
                self.finish(.success(state))
            }
        }

        private func finish(_ result: Result<PermissionState, Error>) {
            let continuation = pending
            pending = nil
            continuation?.resume(with: result)
        }

        private static func state(_ status: CLAuthorizationStatus) -> PermissionState {
            switch status {
            case .notDetermined: .notDetermined
            case .restricted: .restricted
            case .denied: .denied
            case .authorizedWhenInUse: .whenInUse
            case .authorizedAlways: .always
            @unknown default: .unknown
            }
        }
    }
}

/// 调用方应等待当前定位授权完成再触发升级。
public enum ELocationPermissionError: Error { case requestInProgress }
#endif
