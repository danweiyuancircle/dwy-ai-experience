#if os(macOS)
import SwiftUI

/// 应用提供的 FAQ 或文档入口。ID 在同一帮助中心中须唯一。
public struct EHelpTopic: Identifiable {
    public let id: String
    let title: Text
    let summary: Text?
    let documentURL: URL?

    /// HTTP 或 HTTPS 文档由系统打开，FAQ 正文在应用内直接显示。
    public init(id: String, title: Text, summary: Text? = nil, documentURL: URL? = nil) {
        self.id = id
        self.title = title
        self.summary = summary
        self.documentURL = documentURL
    }
}

/// 应用内帮助与反馈，可以放在设置分类或原生 sheet 中。
public struct EHelpCenter: View {
    @Environment(\.eControlTheme) private var theme
    private let title: Text
    private let topics: [EHelpTopic]
    private let contacts: [EFeedbackContact]
    private let onClose: (() -> Void)?

    /// 在独立 sheet 中传入宿主关闭动作，即可显示关闭按钮并支持 Escape。
    public init(
        title: Text,
        topics: [EHelpTopic] = [],
        contacts: [EFeedbackContact] = [],
        onClose: (() -> Void)? = nil
    ) {
        self.title = title
        self.topics = topics
        self.contacts = contacts
        self.onClose = onClose
    }

    public var body: some View {
        VStack(spacing: 0) {
            if let onClose {
                EBusinessSheetHeader(title: title, onClose: onClose)
                Divider().overlay(theme.colors.separator)
            }
            content
        }
        .background(theme.colors.background)
    }

    private var content: some View {
        ESettingsPage(maxContentWidth: 680) {
            if onClose == nil { EPageHeader(title: title) }
            if !topics.isEmpty {
                supportText("Help and documents").font(theme.typography.sectionTitle)
                ECard {
                    VStack(alignment: .leading, spacing: theme.spacing.group) {
                        ForEach(topics) { topic in
                            if let url = topic.documentURL, SupportLink.canOpenDocument(url) {
                                ELink(destination: url) {
                                    ELabel { topic.title } icon: { EImage(systemName: "file-text") }
                                }
                                if let summary = topic.summary {
                                    summary.font(theme.typography.secondary).foregroundStyle(theme.colors.secondaryText)
                                }
                            } else if let summary = topic.summary {
                                EDisclosureGroup { summary.padding(.top, theme.spacing.inline) } label: { topic.title }
                            } else {
                                topic.title
                            }
                        }
                    }
                }
            }
            EFeedbackCenter(contacts: contacts)
        }
    }
}

enum SupportLink {
    static func canOpenDocument(_ url: URL) -> Bool {
        guard let scheme = url.scheme?.lowercased(), ["https", "http"].contains(scheme) else { return false }
        return url.host?.isEmpty == false
    }
}

func supportText(_ key: LocalizedStringKey) -> Text {
    Text(key, tableName: "Support", bundle: .module)
}
#endif
