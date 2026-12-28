#if os(macOS)
import SwiftUI
import EMacKit

/// 独立可复制示例；默认使用应用 bundle，Playground 显式注入其资源 bundle。
struct UnderlineTabsExample: View {
    private let bundle: Bundle
    @State private var segment = 0

    init(bundle: Bundle = .main) {
        self.bundle = bundle
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            EUnderlineTabs(Text("Segment", bundle: bundle), selection: $segment) {
                Text("First", bundle: bundle).tag(0)
                Text("Second", bundle: bundle).tag(1)
                Text("Disabled", bundle: bundle).tag(2).eSegmentDisabled()
            }.accessibilityIdentifier("playground.designkit.mac.underlineTabs.control")
            Text("Selected segment: \(segment)", bundle: bundle).accessibilityIdentifier("playground.designkit.mac.underlineTabs.result")
        }
    }
}
#endif
