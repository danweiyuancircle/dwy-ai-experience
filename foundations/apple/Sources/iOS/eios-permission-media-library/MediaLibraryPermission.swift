#if os(iOS)
import ESharedCore
import EIOSCore
import PermissionsKit
import MediaLibraryPermission

public extension EIOSPermissions {
    /// 请求MediaLibrary权限；宿主须提供系统要求的用途声明，拒绝或受限后不重复申请。
    static var mediaLibrary: EPermissionClient {
        let permission = Permission.mediaLibrary
        return EPermissionClient(id: "ios.mediaLibrary", status: {
            switch permission.status {
            case .authorized: return .authorized
            case .denied: return .denied
            case .notDetermined: return .notDetermined
            case .notSupported: return .unsupported
            case .restricted: return .restricted
            case .limited: return .limited
            case .unknown: return .unknown
            }
        }, validate: { try EIOSPermissions.validateUsageDescriptions(["NSAppleMusicUsageDescription"]) },
        requestCompletion: { completion in permission.request(completion: completion) })
    }
}
#endif
