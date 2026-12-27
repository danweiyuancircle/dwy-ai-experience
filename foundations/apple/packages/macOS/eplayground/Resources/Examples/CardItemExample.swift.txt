#if os(macOS)
import SwiftUI
import EMacKit

/// 主操作累加次数，独立按钮仅修改本地示例状态。
struct CardItemExample: View {
    private let bundle: Bundle
    @State private var online = true
    @State private var count = 0

    init(bundle: Bundle = .main) {
        self.bundle = bundle
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ECardItem(
                title: Text(verbatim: "Mi TV"),
                detail: online ? Text("Online", bundle: bundle) : Text("Offline", bundle: bundle),
                action: { count += 1 }
            ) {
                EIcon("tv")
            } actions: {
                EButton(online ? resource("Mark offline") : resource("Mark online"),
                        systemImage: online ? "wifi-off" : "wifi", iconOnly: true) {
                    online.toggle()
                }
            }
            ECardItem(action: { count += 1 }, iconStyle: .original) {
                EIcon("smartphone").frame(width: 42, height: 42)
            } label: {
                Text(verbatim: "Pixel 9").font(.headline)
                Text(verbatim: "192.168.1.12").font(.body.monospaced())
            }
            Text("Action count: \(count)", bundle: bundle)
        }
    }

    private func resource(_ value: String.LocalizationValue) -> LocalizedStringResource {
        LocalizedStringResource(value, bundle: .atURL(bundle.bundleURL))
    }
}
#endif
