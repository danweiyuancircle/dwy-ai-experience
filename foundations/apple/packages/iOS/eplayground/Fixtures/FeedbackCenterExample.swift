#if os(iOS)
import SwiftUI
import EIosKit

/// 示例地址和账号仅用于预览，接入时替换为产品的支持渠道。
struct FeedbackCenterExample: View {
    var body: some View {
        EFeedbackCenter(contacts: [
            .email("help@example.com"),
            .discord(URL(string: "https://discord.com")!),
            .qqGroup("123456789"),
            .wechat("AppSupport")
        ])
    }
}
#endif
