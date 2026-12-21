#if os(iOS)
import ESharedCore
import EIOSCore
import PermissionsKit
import PhotoLibraryPermission

public extension EIOSPermissions {
    /// 请求PhotoLibrary权限；宿主须提供系统要求的用途声明，拒绝或受限后不重复申请。
    static var photoLibrary: EPermissionClient {
        let permission = Permission.photoLibrary
        return EPermissionClient(id: "ios.photoLibrary", status: {
            switch permission.status {
            case .authorized: return .authorized
            case .denied: return .denied
            case .notDetermined: return .notDetermined
            case .notSupported: return .unsupported
            case .restricted: return .restricted
            case .limited: return .limited
            case .unknown: return .unknown
            }
        }, validate: { try EIOSPermissions.validateUsageDescriptions(["NSPhotoLibraryUsageDescription"]) },
        requestCompletion: { completion in permission.request(completion: completion) })
    }
}
#endif
