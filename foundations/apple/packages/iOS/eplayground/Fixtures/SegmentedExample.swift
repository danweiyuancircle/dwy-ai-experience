#if os(iOS)
import SwiftUI
import EIosKit

/// 分段选择器使用与绑定值类型一致的 tag。
struct SegmentedExample: View {
    @State private var segment = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ESegmented("Segment", selection: $segment) {
                Text("First").tag(0)
                Text("Second").tag(1)
                Text("Disabled").tag(2).eSegmentDisabled()
            }
            Text("Selected segment: \(segment)")
        }
    }
}
#endif
