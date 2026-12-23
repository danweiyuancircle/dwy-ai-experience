#if os(iOS)
import EventKit
import ESharedKit

/// 日历读取与仅写入使用不同申请范围。
public enum ECalendarPermissionAccess: String, Sendable { case full, writeOnly }

public extension EPermissions {
    /// 保留 writeOnly 状态；需要读取时可以从仅写入升级到完整授权。
    static func calendar(access: ECalendarPermissionAccess) -> EPermissionClient {
        EPermissionClient(id: "ios.calendar.\(access.rawValue)",
                         requestableStates: access == .full ? [.notDetermined, .writeOnly] : [.notDetermined],
                         status: {
            switch EKEventStore.authorizationStatus(for: .event) {
            case .notDetermined: .notDetermined
            case .fullAccess, .authorized: .authorized
            case .writeOnly: .writeOnly
            case .denied: .denied
            case .restricted: .restricted
            @unknown default: .unknown
            }
        }, request: {
            try validateUsageDescriptions([access == .full ? "NSCalendarsFullAccessUsageDescription" : "NSCalendarsWriteOnlyAccessUsageDescription"])
            let store = EKEventStore()
            if access == .full { _ = try await store.requestFullAccessToEvents() }
            else { _ = try await store.requestWriteOnlyAccessToEvents() }
        })
    }

    /// 提醒事项仅申请完整访问；系统错误直接传给宿主。
    static var reminders: EPermissionClient {
        EPermissionClient(id: "ios.reminders", status: {
            switch EKEventStore.authorizationStatus(for: .reminder) {
            case .notDetermined: .notDetermined
            case .fullAccess, .authorized: .authorized
            case .denied: .denied
            case .restricted: .restricted
            case .writeOnly: .writeOnly
            @unknown default: .unknown
            }
        }, request: {
            try validateUsageDescriptions(["NSRemindersFullAccessUsageDescription"])
            _ = try await EKEventStore().requestFullAccessToReminders()
        })
    }
}
#endif
