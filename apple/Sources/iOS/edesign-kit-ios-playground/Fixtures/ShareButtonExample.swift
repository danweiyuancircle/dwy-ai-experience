#if os(iOS)
import SwiftUI
import DesignKitIOS

/// 系统分享面板：链接直接分享，文件在用户选择目标后才生成。
struct ShareButtonExample: View {
    var body: some View {
        EActionGroup {
            EShareButton("Share link", url: URL(string: "https://www.apple.com")!)
            EShareButton("Share log", file: ESharedFile(fileName: "playground-log.txt") {
                Data("Generated when a share target is chosen.\n".utf8)
            }, emphasis: .primary)
        }
    }
}
#endif
