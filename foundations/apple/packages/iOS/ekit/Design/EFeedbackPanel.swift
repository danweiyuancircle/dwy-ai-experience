#if os(iOS)
import SwiftUI

/// 两端共用操作与错误状态，弹出方式、剪贴板和主题由平台入口提供。
package struct EFeedbackPanel: View {
    @Environment(\.eControlTheme) private var theme
    @Environment(\.openURL) private var openURL
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @State private var pending: EFeedbackContact?
    @State private var failure: Failure?
    private let contacts: [EFeedbackContact]
    @Environment(\.colorScheme) private var scheme
    @Environment(\.colorSchemeContrast) private var contrast
    private let copy: (String) -> Bool

    private struct Failure {
        let id: String
        let value: String?
        let manual: Bool
    }

    package init(contacts: [EFeedbackContact], copy: @escaping (String) -> Bool) {
        self.contacts = contacts
        self.copy = copy
    }

    package var body: some View {
        VStack(spacing: 8) {
            HStack {
                feedbackText("Contact us").font(.headline).foregroundStyle(theme.colors.primary).accessibilityAddTraits(.isHeader)
                Spacer()
                Button { pending = nil; dismiss() } label: {
                    Image(lucide: "circle-x").font(.title2).foregroundStyle(theme.colors.secondary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(feedbackText("Close"))
            }
            .padding(.horizontal, 8)
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(spacing: 0) {
                        ForEach(contacts) { contact in
                            if contact.id != contacts.first?.id { Divider().overlay(theme.colors.separator).padding(.leading, 54) }
                            row(contact)
                            if let failure, failure.id == contact.id {
                                recovery(failure).id("feedback.recovery")
                            }
                        }
                    }
                }
                .scrollBounceBehavior(.basedOnSize)
                .onChange(of: failure?.manual) {
                    if failure != nil { proxy.scrollTo("feedback.recovery", anchor: .bottom) }
                }
            }
        }
        .padding(12)
        .task(id: pending?.id) {
            guard let contact = pending else { return }
            await perform(contact)
            if !Task.isCancelled { pending = nil }
        }
        .onChange(of: contacts.map(\.id)) {
            pending = nil
            failure = nil
        }
        .onDisappear { pending = nil }
    }

    private func row(_ contact: EFeedbackContact) -> some View {
        let pair = theme.accentPair(scheme: scheme, contrast: contrast)
        let icon = contact.iconColors(using: pair)
        let isCopy = if case .copy = contact.action { true } else { false }
        let action: LocalizedStringKey = switch contact.action {
        case .email: "Write email"
        case .open(let url) where url.scheme?.lowercased() == "mailto": "Write email"
        case .copy: "Copy"
        default: "Open"
        }
        return Button {
            guard pending == nil else { return }
            failure = nil
            pending = contact
        } label: {
            HStack(spacing: 10) {
                (contact.image ?? Image(lucide: "message-circle"))
                    .resizable().scaledToFit().frame(width: 20, height: 20)
                    .foregroundStyle(icon.foreground)
                    .frame(width: 34, height: 34)
                    .background(icon.background, in: RoundedRectangle(cornerRadius: theme.radius.badge))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    contact.title.font(.body.weight(.medium)).foregroundStyle(theme.colors.primary)
                    contact.detail?.font(.subheadline).foregroundStyle(theme.colors.secondary)
                }
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                if pending?.id == contact.id {
                    ProgressView().controlSize(.small)
                } else {
                    HStack(spacing: 4) {
                        feedbackText(action)
                        Image(lucide: isCopy ? "copy" : "arrow-up-right").accessibilityHidden(true)
                    }
                    .font(.callout.weight(.medium)).foregroundStyle(pair.accent)
                    .layoutPriority(1)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 10)
            .frame(minHeight: 60)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(pending != nil)
        .accessibilityIdentifier(contact.id)
        .accessibilityLabel(contact.accessibilityLabel ?? Text(""), isEnabled: contact.accessibilityLabel != nil)
        .accessibilityHint(contact.accessibilityHint ?? Text(""), isEnabled: contact.accessibilityHint != nil)
    }

    private func recovery(_ error: Failure) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            if error.manual {
                feedbackText("Unable to copy. Copy this value manually.").foregroundStyle(theme.colors.danger)
                if let value = error.value { Text(verbatim: value).foregroundStyle(theme.colors.primary).textSelection(.enabled) }
            } else if let value = error.value {
                feedbackText("Unable to open. Try again or copy the contact.").foregroundStyle(theme.colors.danger)
                Button { copyValue(value, id: error.id) } label: {
                    Label { feedbackText("Copy") } icon: { Image(lucide: "copy") }
                }
            } else {
                feedbackText("Unable to open. Try again.").foregroundStyle(theme.colors.danger)
            }
        }
        .font(.callout)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(8)
        .accessibilityAddTraits(.updatesFrequently)
    }

    private func copyValue(_ value: String, id: String) {
        if copy(value) { dismiss() }
        else { failure = Failure(id: id, value: value, manual: true) }
    }

    private func perform(_ contact: EFeedbackContact) async {
        guard !Task.isCancelled, pending?.id == contact.id else { return }
        let url: URL?
        var fallback: String?
        switch contact.action {
        case .copy(let value):
            copyValue(value, id: contact.id)
            return
        case .email(let address):
            fallback = address
            let bundle = Bundle.main
            let name = bundle.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String
                ?? bundle.object(forInfoDictionaryKey: "CFBundleName") as? String ?? ProcessInfo.processInfo.processName
            let version = bundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
            let subject = String(localized: "Feedback", table: "Feedback", bundle: .module, locale: locale)
            let label = String(localized: "Version", table: "Feedback", bundle: .module, locale: locale)
            let body = "\n\n\(name)" + (version.map { " · \(label) \($0)" } ?? "")
            url = EFeedbackContact.mailURL(address, subject: "\(name) · \(subject)", body: body)
        case .open(let target):
            url = target
        case .openOnDemand(let resolve):
            url = await resolve()
        }
        guard !Task.isCancelled, pending?.id == contact.id else { return }
        guard let url, EFeedbackContact.canOpen(url) else {
            failure = Failure(id: contact.id, value: fallback, manual: false)
            return
        }
        let accepted = await withCheckedContinuation { continuation in
            openURL(url) { continuation.resume(returning: $0) }
        }
        guard !Task.isCancelled, pending?.id == contact.id else { return }
        if accepted { dismiss() }
        else { failure = Failure(id: contact.id, value: EFeedbackContact.copyValue(for: url), manual: false) }
    }
}
#endif
