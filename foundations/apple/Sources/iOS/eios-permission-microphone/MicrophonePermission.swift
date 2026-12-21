#if os(iOS)
import ESharedCore
import EIOSCore
import PermissionsKit
import MicrophonePermission

public extension EIOSPermissions {
    /// 请求Microphone权限；宿主须提供系统要求的用途声明，拒绝或受限后不重复申请。
    static var microphone: EPermissionClient {
        let permission = Permission.microphone
        return EPermissionClient(id: "ios.microphone", status: {
            switch permission.status {
            case .authorized: return .authorized
            case .denied: return .denied
            case .notDetermined: return .notDetermined
            case .notSupported: return .unsupported
            case .restricted: return .restricted
            case .limited: return .limited
            case .unknown: return .unknown
            }
        }, validate: { try EIOSPermissions.validateUsageDescriptions(["NSMicrophoneUsageDescription"]) },
        requestCompletion: { completion in permission.request(completion: completion) })
    }
}
#endif
