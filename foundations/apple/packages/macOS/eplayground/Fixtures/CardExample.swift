#if os(macOS)
import SwiftUI
import EMacKit

/// 独立可复制示例；默认使用应用 bundle，Playground 显式注入其资源 bundle。
struct CardExample: View {
    private let bundle: Bundle
    @State private var count = 0

    init(bundle: Bundle = .main) {
        self.bundle = bundle
    }

    var body: some View {
        VStack(spacing: 12) {
            ECard {
                Text("Cards do not own navigation or glass effects", bundle: bundle)
            }
            ECard(action: { count += 1 }) {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Run action", bundle: bundle).font(.headline)
                    Text("Action count: \(count)", bundle: bundle)
                }
            }
        }
    }
}
#endif
