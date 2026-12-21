#if os(iOS)
import SwiftUI
import EDesignCore
import EIOSCore

/// 数据驱动的联系入口。按注入顺序展示，空列表或只有空账号时隐藏。
public struct EFeedbackCenter<Label: View>: View {
    @Environment(\.eControlTheme) private var theme
    @Environment(\.locale) private var locale
    @Environment(\.colorScheme) private var scheme
    @Environment(\.colorSchemeContrast) private var contrast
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
                    EFeedbackPanel(contacts: contacts, accent: theme.accentPair(scheme: scheme, contrast: contrast).accent,
                                   secondary: theme.colors.secondary) { value in
                        EPasteboard.copy(value)
                        toast.show(EFeedbackContact.copiedTitle, tone: .success)
                        return true
                    }
                    .frame(idealWidth: 360, idealHeight: panelHeight)
                    .environment(\.locale, locale)
                    .presentationBackground(theme.colors.surface)
                    .presentationCompactAdaptation(.sheet)
                    .presentationDetents([.height(panelHeight), .large])
                    .presentationDragIndicator(.visible)
                }
                .overlay { EToast(toast).fixedSize().allowsHitTesting(false) }
        }
    }

    private var panelHeight: CGFloat { min(540, 66 + CGFloat(contacts.count) * 62) }
}
#endif
