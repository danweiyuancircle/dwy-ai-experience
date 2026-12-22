import SwiftUI
import EMacKit
import BizFoundation

// MARK: - ① App 层
// 打包入口、启动顺序、全局 environment。功能页见 Features/。

@main
struct __APP_NAME__App: App {
    @State private var store = ELifetimeStore(productID: AppConfig.unlockProductID)
    @State private var preferences = EBusinessPreferences()

    init() {
        // 本地日志：单文件上限 + 归档份数 = 循环写，不无限涨盘。
        EAppLog.bootstrap(
            config: LogConfig(
                subsystem: "__BUNDLE_ID__",
                fileName: "__APP_NAME__.log",
                maxFileSizeBytes: 2 * 1024 * 1024,
                maxArchivedFilesCount: 5
            )
        )
        EAppLog.info("app launch")
        ELocalizationManager.shared.configure(supported: [.system, .zhHans, .en])
    }

    var body: some Scene {
        Window("__APP_NAME__", id: "main") {
            RootView()
                .environment(store)
                .environment(preferences)
                .eBusinessPreferences(preferences)
        }
        .defaultSize(width: 420, height: 560)
    }
}
