#if os(iOS)
import ESharedCore
import EIOSCore
import PermissionsKit
import ContactsPermission
import Contacts

public extension EIOSPermissions {
    /// 请求Contacts权限；宿主须提供系统要求的用途声明，拒绝或受限后不重复申请。
    static var contacts: EPermissionClient {
        let permission = Permission.contacts
        return EPermissionClient(id: "ios.contacts", status: {
            switch permission.status {
            case .authorized: return .authorized
            case .denied: return .denied
            case .notDetermined: return .notDetermined
            case .notSupported: return .unsupported
            case .restricted: return .restricted
            case .limited: return .limited
            case .unknown: return .unknown
            }
        }, request: {
            try EIOSPermissions.validateUsageDescriptions(["NSContactsUsageDescription"])
            _ = try await CNContactStore().requestAccess(for: .contacts)
        })
    }
}
#endif
