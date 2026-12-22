// swift-tools-version: 6.0
import PackageDescription

/// 平台 Kit 转导出纯逻辑 ESharedKit。敏感权限单独链接，避免无关宿主引入用途声明。
let iosPermissions: [(String, String?)] = [
    ("Camera", "CameraPermission"),
    ("PhotoLibrary", "PhotoLibraryPermission"),
    ("Microphone", "MicrophonePermission"),
    ("Contacts", "ContactsPermission"),
    ("Speech", "SpeechRecognizerPermission"),
    ("Motion", "MotionPermission"),
    ("MediaLibrary", "MediaLibraryPermission"),
    ("Bluetooth", "BluetoothPermission"),
    ("Tracking", "TrackingPermission"),
    ("Siri", "SiriPermission"),
    ("Calendar", nil),
    ("Reminders", nil),
    ("Health", nil),
    ("FaceID", nil),
    ("Location", nil),
]
let package = Package(
    name: "AppleAppKit",
    defaultLocalization: "en",
    platforms: [
        .iOS("26.0"),
        .macOS("26.0"),
    ],
    products: [
        .library(name: "ESharedKit", targets: ["ESharedKit"]),
        .library(name: "EMacKit", targets: ["EMacKit"]),
        .library(name: "EIosKit", targets: ["EIosKit"]),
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
            name: "ESharedKit",
            dependencies: [.product(name: "Puppy", package: "Puppy")],
            path: "foundations/apple/Sources/Shared/eshared-kit",
            resources: [.copy("Permission/Resources/ThirdPartyNotices.txt")]
        ),
        .target(
            name: "EMacKit",
            dependencies: [
                "ESharedKit", "PermissionFlow", "PermissionFlowExtendedStatus", "SystemSettingsKit",
                .product(name: "KeyboardShortcuts", package: "KeyboardShortcuts", condition: .when(platforms: [.macOS])),
            ],
            path: "foundations/apple/Sources/macOS/ekit",
            resources: [.process("Design/Resources"), .process("UI/Business/Resources")]
        ),
        .target(
            name: "EIosKit",
            dependencies: ["ESharedKit"],
            path: "foundations/apple/Sources/iOS/ekit",
            exclude: iosPermissions.map { "Permission/\($0.0)" },
            resources: [.process("Design/Resources"), .process("UI/Auth/Resources"), .process("UI/Settings/Resources")]
        ),

        // MARK: 可选

        .target(
            name: "ESync",
            dependencies: ["ESharedKit", .product(name: "GRDB", package: "GRDB.swift")],
            path: "foundations/apple/Sources/Shared/esync"
        ),
        .target(
            name: "ESocialSignInGoogle",
            dependencies: [
                "ESharedKit",
                .product(name: "GoogleSignIn", package: "GoogleSignIn-iOS", condition: .when(platforms: [.iOS, .macOS])),
            ],
            path: "foundations/apple/Sources/Integrations/esocial-signin-google"
        ),

        // MARK: 开发工具

        .target(
            name: "EIOSPlayground",
            dependencies: ["EIosKit"],
            path: "foundations/apple/Sources/iOS/eplayground",
            exclude: ["Scripts", "README.md"],
            resources: [.copy("Resources/Examples"), .copy("Resources/Guides")]
        ),
        .target(
            name: "EMacPlayground",
            dependencies: ["EMacKit"],
            path: "foundations/apple/Sources/macOS/eplayground",
            exclude: ["Scripts", "README.md"],
            resources: [.process("Resources/en.lproj"), .process("Resources/zh-Hans.lproj"), .copy("Resources/Documentation"), .copy("Resources/Examples"), .copy("Resources/Index.md"), .copy("Resources/Guides")]
        ),

        // MARK: Tests

        .testTarget(
            name: "ESharedKitTests",
            dependencies: ["ESharedKit"],
            path: "foundations/apple/Tests/ESharedKitTests",
            exclude: ["TEST_CASES.md"]
        ),
        .testTarget(name: "EMacSystemTests", dependencies: ["EMacKit", "PermissionFlow"], path: "foundations/apple/Tests/EMacSystemTests"),
        .testTarget(name: "EMacKitTests", dependencies: ["EMacKit", "ESync"], path: "foundations/apple/Tests/EMacKitTests"),
        .testTarget(name: "EIosKitTests", dependencies: ["EIosKit"], path: "foundations/apple/Tests/EIosKitTests"),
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
        .target(name: "EMacKit", condition: .when(platforms: [.macOS])),
        .target(name: "EIosKit", condition: .when(platforms: [.iOS])),
    ],
    path: "foundations/apple/Examples/Motion",
    exclude: ["project.yml", "README.md", "MotionGallery.xcodeproj"]
))
// 示例只作为开发工具构建，应用仍只链接 EMacKit。
package.products.append(.executable(name: "MacControlsGallery", targets: ["MacControlsGallery"]))
package.targets.append(.executableTarget(
    name: "MacControlsGallery",
    dependencies: ["EMacPlayground", "EMacKit"],
    path: "foundations/apple/Examples/MacControls/Sources/MacControlsGallery",
    resources: [.process("Resources")]
))
package.products.append(.executable(name: "MacBusinessGallery", targets: ["MacBusinessGallery"]))
package.targets.append(.executableTarget(
    name: "MacBusinessGallery",
    dependencies: ["EMacKit", "ESync"],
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
for (name, upstream) in iosPermissions {
    var dependencies: [Target.Dependency] = ["EIosKit"]
    if let upstream {
        package.targets.append(.target(name: upstream, dependencies: ["PermissionsKit"],
                                       path: "foundations/apple/ThirdParty/PermissionsKit/Sources/\(upstream)"))
        dependencies += [.target(name: upstream), "PermissionsKit"]
    }
    package.targets.append(.target(name: "EIOSPermission\(name)", dependencies: dependencies,
                                   path: "foundations/apple/Sources/iOS/ekit/Permission/\(name)"))
    package.products.append(.library(name: "EIOSPermission\(name)", targets: ["EIOSPermission\(name)"]))
}
package.targets.append(.testTarget(
    name: "EIosPermissionTests",
    dependencies: ["EIosKit"] + iosPermissions.map { .target(name: "EIOSPermission\($0.0)") },
    path: "foundations/apple/Tests/EIosPermissionTests"
))
