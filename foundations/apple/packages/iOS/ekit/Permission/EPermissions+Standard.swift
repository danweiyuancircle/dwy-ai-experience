#if os(iOS)
import ESharedKit
import PermissionsKit
import Contacts
import CoreMotion
import CameraPermission
import PhotoLibraryPermission
import MicrophonePermission
import SpeechRecognizerPermission
import MediaLibraryPermission
import BluetoothPermission
import TrackingPermission
import SiriPermission
import ContactsPermission
import MotionPermission

public extension EPermissions {
    private static func state(_ permission: Permission) -> PermissionState {
        switch permission.status {
        case .authorized: .authorized
        case .denied: .denied
        case .notDetermined: .notDetermined
        case .notSupported: .unsupported
        case .restricted: .restricted
        case .limited: .limited
        case .unknown: .unknown
        }
    }

    private static func client(_ permission: Permission, id: String, usage: String) -> EPermissionClient {
        EPermissionClient(id: id, status: { state(permission) },
                          validate: { try validateUsageDescriptions([usage]) },
                          requestCompletion: { permission.request(completion: $0) })
    }

    /// 相机权限，申请前检查宿主用途声明。
    static var camera: EPermissionClient {
        client(.camera, id: "ios.camera", usage: "NSCameraUsageDescription")
    }

    /// 相册读写权限，申请前检查宿主用途声明。
    static var photoLibrary: EPermissionClient {
        client(.photoLibrary, id: "ios.photoLibrary", usage: "NSPhotoLibraryUsageDescription")
    }

    /// 麦克风权限，申请前检查宿主用途声明。
    static var microphone: EPermissionClient {
        client(.microphone, id: "ios.microphone", usage: "NSMicrophoneUsageDescription")
    }

    /// 语音识别权限，申请前检查宿主用途声明。
    static var speech: EPermissionClient {
        client(.speech, id: "ios.speech", usage: "NSSpeechRecognitionUsageDescription")
    }

    /// 媒体资料库权限，申请前检查宿主用途声明。
    static var mediaLibrary: EPermissionClient {
        client(.mediaLibrary, id: "ios.mediaLibrary", usage: "NSAppleMusicUsageDescription")
    }

    /// 蓝牙权限，申请前检查宿主用途声明。
    static var bluetooth: EPermissionClient {
        client(.bluetooth, id: "ios.bluetooth", usage: "NSBluetoothAlwaysUsageDescription")
    }

    /// 跨应用跟踪权限，申请前检查宿主用途声明。
    static var tracking: EPermissionClient {
        client(.tracking, id: "ios.tracking", usage: "NSUserTrackingUsageDescription")
    }

    /// Siri权限，申请前检查宿主用途声明。
    static var siri: EPermissionClient {
        client(.siri, id: "ios.siri", usage: "NSSiriUsageDescription")
    }

    /// 通讯录权限，申请前检查宿主用途声明。
    static var contacts: EPermissionClient {
        let permission = Permission.contacts
        return EPermissionClient(id: "ios.contacts", status: {
            return state(permission)
        }, request: {
            try EPermissions.validateUsageDescriptions(["NSContactsUsageDescription"])
            _ = try await CNContactStore().requestAccess(for: .contacts)
        })
    }

    /// 运动与健身权限，申请前检查宿主用途声明。
    static var motion: EPermissionClient {
        let permission = Permission.motion
        return EPermissionClient(id: "ios.motion", status: {
            guard CMMotionActivityManager.isActivityAvailable() else { return .unsupported }
            return state(permission)
        }, request: {
            try EPermissions.validateUsageDescriptions(["NSMotionUsageDescription"])
            let manager = CMMotionActivityManager()
            let now = Date()
            try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
                manager.queryActivityStarting(from: now, to: now, to: .main) { [manager] _, error in
                    // CoreMotion 查询结束前持有 manager，避免授权等待中提前释放。
                    _ = manager
                    if let error { continuation.resume(throwing: error) }
                    else { continuation.resume() }
                }
            }
        })
    }
}
#endif
