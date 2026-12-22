#if os(macOS)
import Foundation

/// 让原生呈现跟随一次文件分享请求，保留调用方管理的临时文件和生命周期。
public struct ESharePayload: Identifiable {
    public let id = UUID()
    public let url: URL

    public init(url: URL) {
        self.url = url
    }
}
#endif
