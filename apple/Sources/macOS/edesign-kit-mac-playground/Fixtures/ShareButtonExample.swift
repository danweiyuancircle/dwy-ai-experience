#if os(macOS)
import SwiftUI
import DesignKitMac

/// 系统分享菜单：链接直接分享，文件在用户选择目标后才生成。
struct ShareButtonExample: View {
    var bundle: Bundle = .main

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            EShareButton(resource("Share link"), url: URL(string: "https://www.apple.com")!)
            EShareButton(resource("Share log"), file: ESharedFile(fileName: "playground-log.txt") {
                Data("Generated when a share target is chosen.\n".utf8)
            }, emphasis: .primary)
        }
    }

    private func resource(_ value: String.LocalizationValue) -> LocalizedStringResource {
        LocalizedStringResource(value, bundle: .atURL(bundle.bundleURL))
    }
}
#endif
