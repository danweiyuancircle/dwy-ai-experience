#if os(iOS)
import SwiftUI
import EIosKit

/// 分段选择器使用与绑定值类型一致的 tag。
struct ChoicePickerExample: View {
    @State private var segment = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            EChoicePicker("Segment", selection: $segment, presentation: .segmented) {
                Text("First").tag(0)
                Text("Second").tag(1)
            }
            Text("Selected segment: \(segment)")
        }
    }
}
#endif
