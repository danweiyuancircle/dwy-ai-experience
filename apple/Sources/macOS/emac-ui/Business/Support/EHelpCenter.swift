#if os(macOS)
import AppKit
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

/// 应用指定的反馈渠道。ID 在同一帮助中心中须唯一。
public struct EFeedbackContact: Identifiable {
    /// 用户可以打开网页或邮件客户端，也可以复制群号等联系信息。
    public enum Action {
        case open(URL)
        /// 点击时生成带当前上下文的链接。返回 nil 表示生成失败，取消后不会打开。
        case openOnDemand(@MainActor () async -> URL?)
        case copy(String)
    }

    public let id: String
    let title: Text
    let detail: Text?
    let action: Action
    let image: Image?
    let accessibilityLabel: Text?
    let accessibilityHint: Text?

    /// `id` 同时用于辅助功能自动化标识。图标和辅助功能描述可由宿主传入。
    public init(
        id: String,
        title: Text,
        detail: Text? = nil,
        action: Action,
        image: Image? = nil,
        accessibilityLabel: Text? = nil,
        accessibilityHint: Text? = nil
    ) {
        self.id = id
        self.title = title
        self.detail = detail
        self.action = action
        self.image = image
        self.accessibilityLabel = accessibilityLabel
        self.accessibilityHint = accessibilityHint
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
                Divider()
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
                                    ELabel { topic.title } icon: { EImage(systemName: "doc.text") }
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
            if !contacts.isEmpty {
                supportText("Contact and feedback").font(theme.typography.sectionTitle)
                ECard { EFeedbackContacts(contacts: contacts) }
            }
        }
    }
}

/// 仅呈现联系项，适用于现有帮助、设置分类和原生 popover。
public struct EFeedbackContacts: View {
    @Environment(\.eControlTheme) private var theme
    @Environment(\.openURL) private var openURL
    @State private var pending: EFeedbackContact?
    @State private var copiedContact: String?
    @State private var copyFailedContact: String?
    @State private var openFailed = false
    private let contacts: [EFeedbackContact]
    private let onCopy: (() -> Void)?
    private let onOpen: (() -> Void)?

    /// `onOpen` 在系统接受链接后调用，`onCopy` 仅在系统剪贴板写入成功时调用。
    public init(onCopy: (() -> Void)? = nil, contacts: [EFeedbackContact], onOpen: (() -> Void)? = nil) {
        self.contacts = contacts
        self.onCopy = onCopy
        self.onOpen = onOpen
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: theme.spacing.group) {
            ForEach(contacts) { contact in
                EButton(isBusy: pending?.id == contact.id, action: { perform(contact) }) {
                    HStack(spacing: theme.spacing.group) {
                        if let image = contact.image {
                            image.resizable().scaledToFit()
                                .frame(width: theme.iconGlyph, height: theme.iconGlyph)
                                .accessibilityHidden(true)
                        }
                        VStack(alignment: .leading, spacing: theme.spacing.inline) {
                            contact.title
                            if let detail = contact.detail {
                                detail.font(theme.typography.secondary).foregroundStyle(theme.colors.secondaryText)
                            }
                        }
                        Spacer()
                        if copiedContact == contact.id {
                            supportText("Copied").foregroundStyle(theme.colors.success)
                                .accessibilityHidden(true)
                        } else {
                            Image(systemName: contactIcon(contact.action)).accessibilityHidden(true)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .accessibilityLabel(contact.accessibilityLabel ?? Text(""), isEnabled: contact.accessibilityLabel != nil)
                .accessibilityHint(contact.accessibilityHint ?? Text(""), isEnabled: contact.accessibilityHint != nil)
                .accessibilityValue(supportText("Copied"), isEnabled: copiedContact == contact.id)
                .accessibilityIdentifier(contact.id)
                if copyFailedContact == contact.id, case .copy(let value) = contact.action {
                    VStack(alignment: .leading, spacing: theme.spacing.inline) {
                        supportText("Unable to copy. Copy this value manually:")
                        Text(verbatim: value).textSelection(.enabled)
                    }
                    .font(theme.typography.secondary)
                    .accessibilityAddTraits(.updatesFrequently)
                }
            }
        }
        .disabled(pending != nil)
        .task(id: pending?.id) {
            guard let pending, case .openOnDemand(let resolve) = pending.action else { return }
            let url = await resolve()
            guard !Task.isCancelled else { return }
            self.pending = nil
            open(url)
        }
        .onDisappear { pending = nil }
        .eAlert(supportText("Unable to use this contact"), isPresented: $openFailed) {
            Button(action: {}) { supportText("OK") }
        }
    }

    private func perform(_ contact: EFeedbackContact) {
        copiedContact = nil
        copyFailedContact = nil
        switch contact.action {
        case .open(let url):
            open(url)
        case .openOnDemand:
            pending = contact
        case .copy(let value):
            if EPasteboard.copy(value) {
                copiedContact = contact.id
                onCopy?()
            } else {
                copyFailedContact = contact.id
            }
        }
    }

    private func open(_ url: URL?) {
        guard let url, SupportLink.canOpen(url) else {
            openFailed = true
            return
        }
        openURL(url) { accepted in
            if accepted { onOpen?() }
            else { openFailed = true }
        }
    }

    private func contactIcon(_ action: EFeedbackContact.Action) -> String {
        switch action {
        case .open, .openOnDemand: "arrow.up.right.square"
        case .copy: "document.on.document"
        }
    }
}

enum SupportLink {
    static func canOpenDocument(_ url: URL) -> Bool {
        guard let scheme = url.scheme?.lowercased(), ["https", "http"].contains(scheme) else { return false }
        return url.host?.isEmpty == false
    }

    static func canOpen(_ url: URL) -> Bool {
        canOpenDocument(url) || (url.scheme?.lowercased() == "mailto" && !url.path.isEmpty)
    }
}

func supportText(_ key: LocalizedStringKey) -> Text {
    Text(key, tableName: "Support", bundle: .module)
}
#endif
