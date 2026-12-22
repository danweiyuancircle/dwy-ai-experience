#if os(macOS)
import SwiftUI
import EMacKit

/// 独立可复制示例；默认使用应用 bundle，Playground 显式注入其资源 bundle。
struct ButtonExample: View {
    private let bundle: Bundle
    private let isBusy: Bool
    @State private var count = 0
    @State private var isFavorite = false
    @State private var refreshes = 0

    init(bundle: Bundle = .main, isBusy: Bool = false) {
        self.bundle = bundle
        self.isBusy = isBusy
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            EButton(resource("Primary action"), emphasis: .primary, isBusy: isBusy) { count += 1 }
                .accessibilityIdentifier("playground.designkit.mac.button.primary")
            EButton(resource("Secondary action"), emphasis: .secondary) { count += 1 }
            EButton(resource("Destructive action"), role: .destructive) { count += 1 }
            EButton(resource("Disabled action"), action: {}).disabled(true)
            EActionGroup {
                EButton(resource("Add item"), systemImage: "plus", iconOnly: true, isBusy: isBusy) { count += 1 }
                    .accessibilityIdentifier("playground.designkit.mac.button.icon")
                EMenu(resource("Actions"), systemImage: "ellipsis") {
                    Button(resource("Add item")) { count += 1 }
                }
                EButton(resource("Add item"), systemImage: "plus") { count += 1 }
            }
            Toggle(isOn: $isFavorite) {
                Label { Text(resource("Favorite")) } icon: { Image(systemName: "star") }
            }
            .toggleStyle(.button)
            .labelStyle(.iconOnly)
            .help(Text(resource("Favorite")))
            .accessibilityIdentifier("playground.designkit.mac.button.favorite")
            // 异步动作：按钮自己转圈、忽略连点，结束后恢复。把自己的刷新方法放在闭包里。
            EButton(resource("Refresh"), systemImage: "arrow.clockwise", isBusy: isBusy) {
                try? await Task.sleep(for: .seconds(1))
                refreshes += 1
            }
            .accessibilityIdentifier("playground.designkit.mac.button.refresh")
            Text("Refresh count: \(refreshes)", bundle: bundle)
                .accessibilityIdentifier("playground.designkit.mac.button.refreshResult")
            Text("Action count: \(count)", bundle: bundle).accessibilityIdentifier("playground.designkit.mac.button.result")
        }
    }

    private func resource(_ value: String.LocalizationValue) -> LocalizedStringResource {
        LocalizedStringResource(value, bundle: .atURL(bundle.bundleURL))
    }
}
#endif
