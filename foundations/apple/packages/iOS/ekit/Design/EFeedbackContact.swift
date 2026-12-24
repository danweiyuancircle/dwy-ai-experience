#if os(iOS)
import SwiftUI

/// 一个反馈渠道对应一个操作。ID 在同一列表中须唯一，重复使用同类预设时显式指定 id。
public struct EFeedbackContact: Identifiable {
    package static var copiedTitle: LocalizedStringResource {
        LocalizedStringResource("Copied", table: "Feedback", bundle: .atURL(Bundle.module.bundleURL))
    }
    /// 普通链接仅支持网页和邮件。动态链接仅在用户点击时生成，取消后不会打开。
    public enum Action {
        case email(String)
        case open(URL)
        case openOnDemand(@MainActor () async -> URL?)
        case copy(String)
    }

    public let id: String
    public var title: Text
    public var detail: Text?
    public var action: Action
    public var image: Image?
    public var accessibilityLabel: Text?
    public var accessibilityHint: Text?
    private var brandColor: Color?

    // 仅保留第三方渠道识别色。通用渠道在显示时解析主题，以响应外观切换。
    func iconColors(using pair: (accent: Color, foreground: Color)) -> (background: Color, foreground: Color) {
        if let brandColor { return (brandColor, .white) }
        return (pair.accent, pair.foreground)
    }

    /// 自定义渠道。由调用方本地化标题与说明，原始账号请使用 Text(verbatim:)。
    public init(id: String, title: Text, detail: Text? = nil, action: Action, image: Image? = nil,
                accessibilityLabel: Text? = nil, accessibilityHint: Text? = nil) {
        self.id = id
        self.title = title
        self.detail = detail
        self.action = action
        self.image = image
        self.accessibilityLabel = accessibilityLabel
        self.accessibilityHint = accessibilityHint
    }

    /// 仅打开含应用名称及版本的邮件草稿，不发送邮件或附带日志。
    public static func email(_ address: String, id: String = "feedback.email") -> Self {
        Self(id: id, title: feedbackText("Email"), detail: Text(verbatim: address), action: .email(address),
             image: Image(lucide: "mail"))
    }

    /// 打开 Discord 邀请链接。
    public static func discord(_ url: URL, id: String = "feedback.discord") -> Self {
        Self(id: id, title: Text(verbatim: "Discord"), detail: feedbackText("Community"), action: .open(url),
             image: Image("FeedbackDiscord", bundle: .module)).tinted(Color(red: 0.35, green: 0.40, blue: 0.95))
    }

    /// 复制 QQ 群号，不尝试拉起 QQ。
    public static func qqGroup(_ number: String, id: String = "feedback.qqGroup") -> Self {
        Self(id: id, title: feedbackText("QQ group"), detail: Text(verbatim: number), action: .copy(number),
             image: Image("FeedbackQQ", bundle: .module)).tinted(.black)
    }

    /// 复制 QQ 联系人的号码。
    public static func qq(_ number: String, id: String = "feedback.qq") -> Self {
        var contact = qqGroup(number, id: id)
        contact.title = Text(verbatim: "QQ")
        return contact
    }

    /// 复制微信号。
    public static func wechat(_ account: String, id: String = "feedback.wechat") -> Self {
        Self(id: id, title: feedbackText("WeChat"), detail: Text(verbatim: account), action: .copy(account),
             image: Image(lucide: "messages-square")).tinted(.green)
    }

    /// 打开 Telegram 网页链接。
    public static func telegram(_ url: URL, id: String = "feedback.telegram") -> Self {
        Self(id: id, title: Text(verbatim: "Telegram"), action: .open(url), image: Image(lucide: "send")).tinted(.blue)
    }

    /// 打开应用提供的 GitHub 反馈页面。
    public static func github(_ url: URL, id: String = "feedback.github") -> Self {
        Self(id: id, title: Text(verbatim: "GitHub"), action: .open(url), image: Image(lucide: "code-xml")).tinted(.black)
    }

    private func tinted(_ color: Color) -> Self {
        var value = self
        value.brandColor = color
        return value
    }

    package var isConfigured: Bool {
        switch action {
        case .email(let value), .copy(let value): !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        case .open, .openOnDemand: true
        }
    }

    static func mailURL(_ address: String, subject: String, body: String) -> URL? {
        let parts = address.split(separator: "@", omittingEmptySubsequences: false)
        guard parts.count == 2, parts.allSatisfy({ !$0.isEmpty }),
              address.rangeOfCharacter(from: .whitespacesAndNewlines.union(.controlCharacters).union(CharacterSet(charactersIn: "?#,;:/"))) == nil
        else { return nil }
        var components = URLComponents()
        components.scheme = "mailto"
        components.path = address
        components.queryItems = [URLQueryItem(name: "subject", value: subject), URLQueryItem(name: "body", value: body)]
        return components.url
    }

    static func canOpen(_ url: URL) -> Bool {
        switch url.scheme?.lowercased() {
        case "https", "http":
            return url.host?.isEmpty == false && url.user == nil && url.password == nil
        case "mailto":
            guard let parts = URLComponents(url: url, resolvingAgainstBaseURL: false),
                  parts.host == nil, parts.fragment == nil, mailURL(parts.path, subject: "", body: "") != nil else { return false }
            // 延迟生成的链接同样只能预填主题和正文，不允许注入额外收件人。
            return (parts.queryItems ?? []).allSatisfy {
                $0.name == "body" || ($0.name == "subject" && $0.value?.rangeOfCharacter(from: .controlCharacters) == nil)
            }
        default: return false
        }
    }

    static func copyValue(for url: URL) -> String {
        url.scheme?.lowercased() == "mailto" ? url.path(percentEncoded: false) : url.absoluteString
    }
}

package func feedbackText(_ key: LocalizedStringKey) -> Text {
    Text(key, tableName: "Feedback", bundle: .module)
}
#endif
