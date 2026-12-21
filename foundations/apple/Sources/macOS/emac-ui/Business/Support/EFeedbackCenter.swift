#if os(macOS)
import SwiftUI
import EDesignCore
import EMacCore

/// 数据驱动的联系入口。按注入顺序展示，空列表或只有空账号时隐藏。
public struct EFeedbackCenter<Label: View>: View {
    @Environment(\.eControlTheme) private var theme
    @Environment(\.locale) private var locale
    @State private var presented = false
    @State private var toast = EToastCenter()
    private let contacts: [EFeedbackContact]
    private let label: Label

    /// 使用本地化的“联系我们”标题。
    public init(contacts: [EFeedbackContact]) where Label == Text {
        self.init(contacts: contacts) { feedbackText("Contact us") }
    }

    /// 传入入口外观即可，标签内不要嵌套按钮或链接。
    public init(contacts: [EFeedbackContact], @ViewBuilder label: () -> Label) {
        self.contacts = contacts.filter(\.isConfigured)
        self.label = label()
    }

    public var body: some View {
        if !contacts.isEmpty {
            Button { presented = true } label: { label }
                .eSystemPopover(isPresented: $presented) {
                    EFeedbackPanel(contacts: contacts, accent: theme.accent,
                                   secondary: theme.colors.secondaryText) { value in
                        guard EPasteboard.copy(value) else { return false }
                        toast.show(EFeedbackContact.copiedTitle, tone: .success)
                        return true
                    }
                    .frame(width: 354, height: min(470, 62 + CGFloat(contacts.count) * 62))
                    .environment(\.locale, locale)
                    .presentationBackground(theme.colors.surface)
                }
                .overlay { EToast(toast).fixedSize().allowsHitTesting(false) }
        }
    }
}
#endif
