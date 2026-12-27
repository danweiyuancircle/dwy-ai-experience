#if os(macOS)
import AppKit
import SwiftUI
import EMacKit

/// 使用宿主应用的真实图像演示按比例缩放。
struct ImageExample: View {
    var body: some View {
        EImage(nsImage: NSApplication.shared.applicationIconImage)
            .native.resizable().scaledToFit().frame(width: 48, height: 48)
            .accessibilityHidden(true)
    }
}
#endif
