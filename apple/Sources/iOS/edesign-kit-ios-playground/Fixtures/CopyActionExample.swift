#if os(iOS)
import SwiftUI
import DesignKitIOS

/// 复制后原位显示对勾、触发成功触感，并向 VoiceOver 播报确认文案。
struct CopyActionExample: View {
    var body: some View {
        HStack(spacing: 8) {
            Text(verbatim: "192.168.1.2").textSelection(.enabled)
            ECopyAction("192.168.1.2", title: "Copy IP address", confirmation: "Copied")
        }
    }
}
#endif
