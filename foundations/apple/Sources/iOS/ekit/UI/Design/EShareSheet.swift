#if os(iOS)
import SwiftUI
import UIKit

/// 在调用方的呈现位置打开系统文件分享面板。临时文件的有效期由调用方管理。
public struct EShareSheet: UIViewControllerRepresentable {
    private let url: URL

    public init(url: URL) {
        self.url = url
    }

    public func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: [url], applicationActivities: nil)
    }

    public func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}
#endif
