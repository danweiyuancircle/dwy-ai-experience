// swift-tools-version: 6.0
import PackageDescription

/// 苹果应用基础库。应用只依赖主入口之一：Mac 用 EMacUI，iOS 用 EIOSUI；无界面目标用 EMacCore / EIOSCore。
///
/// - ESharedCore：两端行为完全一致的纯逻辑（日志、缓存、本地化、内购、登录、权限模型、Apple 登录）。不写平台判断。
/// - EMacCore / EIOSCore：平台独有或交互不同的能力，各自维护，并转导出 ESharedCore。
/// - EMacUI / EIOSUI：平台组件与业务组件，并转导出对应 Core。
/// - 可选：ESync（依赖 GRDB）、ESocialSignIn*（第三方登录 SDK，每家一个）、EIOSPermission*（链接即需 Info.plist 用途说明）。
///
/// 部署底线：iOS 26.0+，macOS 26.0+（Apple Silicon）。
/// SwiftPM 远程依赖要求保留仓库根入口；所有实现、模板和测试统一位于 foundations/apple/。
let package = Package(
    name: "AppleAppKit",
    defaultLocalization: "en",
    platforms: [
        .iOS("26.0"),
        .macOS("26.0"),
    ],
    products: [
        .library(name: "ESharedCore", targets: ["ESharedCore"]),
        .library(name: "EMacCore", targets: ["EMacCore"]),
        .library(name: "EIOSCore", targets: ["EIOSCore"]),
        .library(name: "EMacUI", targets: ["EMacUI"]),
        .library(name: "EIOSUI", targets: ["EIOSUI"]),
        .library(name: "ESync", targets: ["ESync"]),
        .library(name: "ESocialSignInGoogle", targets: ["ESocialSignInGoogle"]),
        .library(name: "EMacPlayground", targets: ["EMacPlayground"]),
        .library(name: "EIOSPlayground", targets: ["EIOSPlayground"]),
    ],
    dependencies: [
        .package(url: "https://github.com/groue/GRDB.swift.git", exact: "7.11.1"),
        .package(url: "https://github.com/sushichop/Puppy.git", from: "0.9.0"),
        .package(url: "https://github.com/google/GoogleSignIn-iOS.git", exact: "9.1.0"),
        .package(url: "https://github.com/sindresorhus/KeyboardShortcuts", exact: "3.1.0"),
        // 8.1.5 在 2026-10-14 发布，选型时未满 7 天；限制传递依赖使用已稳定版本。
        .package(url: "https://github.com/google/GoogleUtilities.git", exact: "8.1.4"),
    ],
    targets: [
        // MARK: 主入口

        .target(
            name: "ESharedCore",
            dependencies: [.product(name: "Puppy", package: "Puppy")],
            path: "foundations/apple/Sources/Shared/eshared-core",
            resources: [.copy("Permission/Resources/ThirdPartyNotices.txt")]
        ),
        // 两个 UI 包共用的设计令牌与动效；不对外单独发布，由 EMacUI / EIOSUI 转导出。
        .target(
            name: "EDesignCore",
            dependencies: ["ESharedCore"],
            path: "foundations/apple/Sources/Shared/edesign-core",
            resources: [.process("Resources")]
        ),
        .target(
            name: "EMacCore",
            dependencies: [
                "ESharedCore", "PermissionFlow", "PermissionFlowExtendedStatus", "SystemSettingsKit",
                .product(name: "KeyboardShortcuts", package: "KeyboardShortcuts", condition: .when(platforms: [.macOS])),
            ],
            path: "foundations/apple/Sources/macOS/emac-core"
        ),
        .target(
            name: "EIOSCore",
            dependencies: ["ESharedCore"],
            path: "foundations/apple/Sources/iOS/eios-core"
        ),
        .target(
            name: "EMacUI",
            dependencies: ["EMacCore", "EDesignCore"],
            path: "foundations/apple/Sources/macOS/emac-ui",
            resources: [.process("Business/Resources")]
        ),
        .target(
            name: "EIOSUI",
            dependencies: ["EIOSCore", "EDesignCore"],
            path: "foundations/apple/Sources/iOS/eios-ui",
            resources: [.process("Auth/Resources"), .process("Settings/Resources")]
        ),

        // MARK: 可选

        .target(
            name: "ESync",
            dependencies: ["ESharedCore", .product(name: "GRDB", package: "GRDB.swift")],
            path: "foundations/apple/Sources/Shared/esync"
        ),
        .target(
            name: "ESocialSignInGoogle",
            dependencies: [
                "ESharedCore",
                .product(name: "GoogleSignIn", package: "GoogleSignIn-iOS", condition: .when(platforms: [.iOS, .macOS])),
            ],
            path: "foundations/apple/Sources/Shared/esocial-signin-google"
        ),

        // MARK: 开发工具

        .target(
            name: "EIOSPlayground",
            dependencies: ["EIOSUI"],
            path: "foundations/apple/Sources/iOS/eios-playground",
            exclude: ["Scripts", "README.md"],
            resources: [.copy("Resources/Examples"), .copy("Resources/Guides")]
        ),
        .target(
            name: "EMacPlayground",
            dependencies: ["EMacUI"],
            path: "foundations/apple/Sources/macOS/emac-playground",
            exclude: ["Scripts", "README.md"],
            resources: [.process("Resources/en.lproj"), .process("Resources/zh-Hans.lproj"), .copy("Resources/Documentation"), .copy("Resources/Examples"), .copy("Resources/Index.md"), .copy("Resources/Guides")]
        ),

        // MARK: Tests

        .testTarget(
            name: "ESharedCoreTests",
            dependencies: ["ESharedCore"],
            path: "foundations/apple/Tests/ESharedCoreTests",
            exclude: ["TEST_CASES.md"]
        ),
        .testTarget(name: "EMacCoreTests", dependencies: ["EMacCore", "PermissionFlow"], path: "foundations/apple/Tests/EMacCoreTests"),
        .testTarget(name: "EMacUITests", dependencies: ["EMacUI", "ESync"], path: "foundations/apple/Tests/EMacUITests"),
        .testTarget(name: "EIOSUITests", dependencies: ["EIOSUI"], path: "foundations/apple/Tests/EIOSUITests"),
        .testTarget(
            name: "ESyncTests",
            dependencies: ["ESync"],
            path: "foundations/apple/Tests/ESyncTests",
            exclude: ["TEST_CASES.md"]
        ),
        .testTarget(name: "ESocialSignInGoogleTests", dependencies: ["ESocialSignInGoogle"], path: "foundations/apple/Tests/ESocialSignInGoogleTests"),
        .testTarget(name: "EIOSPlaygroundTests", dependencies: ["EIOSPlayground"], path: "foundations/apple/Tests/EIOSPlaygroundTests"),
        .testTarget(name: "EMacPlaygroundTests", dependencies: ["EMacPlayground"], path: "foundations/apple/Tests/EMacPlaygroundTests"),
    ]
)

#if os(macOS)
package.products.append(.executable(name: "MotionGallery", targets: ["MotionGallery"]))
package.targets.append(.executableTarget(
    name: "MotionGallery",
    // 示例两端共用：Xcode 的同名 scheme 在 iOS 上也会选中这个 target。
    dependencies: [
        .target(name: "EMacUI", condition: .when(platforms: [.macOS])),
        .target(name: "EIOSUI", condition: .when(platforms: [.iOS])),
    ],
    path: "foundations/apple/Examples/Motion",
    exclude: ["project.yml", "README.md", "MotionGallery.xcodeproj"]
))
// 示例只作为开发工具构建，应用仍只链接 EMacUI。
package.products.append(.executable(name: "MacControlsGallery", targets: ["MacControlsGallery"]))
package.targets.append(.executableTarget(
    name: "MacControlsGallery",
    dependencies: ["EMacPlayground", "EMacUI"],
    path: "foundations/apple/Examples/MacControls/Sources/MacControlsGallery",
    resources: [.process("Resources")]
))
package.products.append(.executable(name: "MacBusinessGallery", targets: ["MacBusinessGallery"]))
package.targets.append(.executableTarget(
    name: "MacBusinessGallery",
    dependencies: ["EMacUI", "ESync"],
    path: "foundations/apple/Examples/MacBusiness/Sources/MacBusinessGallery"
))
#endif

// MARK: 内置第三方源码。内部 target 保留上游名称以便同步上游，不对外发布。
package.targets += [
    .target(name: "PermissionsKit", path: "foundations/apple/ThirdParty/PermissionsKit/Sources/PermissionsKit",
            resources: [.process("Resources")]),
    .target(name: "SystemSettingsKit", path: "foundations/apple/ThirdParty/PermissionFlow/Sources/SystemSettingsKit"),
    .target(name: "PermissionFlow", dependencies: ["SystemSettingsKit"],
            path: "foundations/apple/ThirdParty/PermissionFlow/Sources/PermissionFlow", resources: [.process("Resources")]),
]
for status in ["Bluetooth", "Camera", "InputMonitoring", "Media", "ScreenRecording"] {
    package.targets.append(.target(name: "PermissionFlow\(status)Status", dependencies: ["PermissionFlow"],
                                   path: "foundations/apple/ThirdParty/PermissionFlow/Sources/PermissionFlow\(status)Status"))
}
package.targets.append(.target(
    name: "PermissionFlowExtendedStatus",
    dependencies: ["PermissionFlowBluetoothStatus", "PermissionFlowCameraStatus", "PermissionFlowInputMonitoringStatus",
                   "PermissionFlowMediaStatus", "PermissionFlowScreenRecordingStatus"],
    path: "foundations/apple/ThirdParty/PermissionFlow/Sources/PermissionFlowExtendedStatus"
))

// MARK: iOS 隐私权限。链接即带来 Info.plist 用途说明和审核要求，所以每种权限单独成包，按需引入。
/// (产品名后缀, 源码目录, 上游 PermissionsKit 子模块；nil 表示直接使用系统框架)
let iosPermissions: [(String, String, String?)] = [
    ("Camera", "camera", "CameraPermission"),
    ("PhotoLibrary", "photo-library", "PhotoLibraryPermission"),
    ("Microphone", "microphone", "MicrophonePermission"),
    ("Contacts", "contacts", "ContactsPermission"),
    ("Speech", "speech", "SpeechRecognizerPermission"),
    ("Motion", "motion", "MotionPermission"),
    ("MediaLibrary", "media-library", "MediaLibraryPermission"),
    ("Bluetooth", "bluetooth", "BluetoothPermission"),
    ("Tracking", "tracking", "TrackingPermission"),
    ("Siri", "siri", "SiriPermission"),
    ("Calendar", "calendar", nil),
    ("Reminders", "reminders", nil),
    ("Health", "health", nil),
    ("FaceID", "face-id", nil),
    ("Location", "location", nil),
]
for (name, directory, upstream) in iosPermissions {
    var dependencies: [Target.Dependency] = ["EIOSCore"]
    if let upstream {
        package.targets.append(.target(name: upstream, dependencies: ["PermissionsKit"],
                                       path: "foundations/apple/ThirdParty/PermissionsKit/Sources/\(upstream)"))
        dependencies += [.target(name: upstream), "PermissionsKit"]
    }
    package.targets.append(.target(name: "EIOSPermission\(name)", dependencies: dependencies,
                                   path: "foundations/apple/Sources/iOS/eios-permission-\(directory)"))
    package.products.append(.library(name: "EIOSPermission\(name)", targets: ["EIOSPermission\(name)"]))
}
package.targets.append(.testTarget(
    name: "EIOSCoreTests",
    dependencies: ["EIOSCore"] + iosPermissions.map { .target(name: "EIOSPermission\($0.0)") },
    path: "foundations/apple/Tests/EIOSCoreTests"
))
