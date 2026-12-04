#if os(macOS)
import SwiftUI

/// 原生 sheet 的通用内容布局。标题和底部操作留在滚动区外，宿主管理提交与关闭。
public struct ESheet<Content: View, Footer: View>: View {
    @Environment(\.eControlTheme) private var theme
    private let title: Text
    private let onClose: (() -> Void)?
    private let content: Content
    private let footer: Footer

    /// 有取消按钮时可省略 onClose。需提供右上角关闭入口时，onClose 负责执行关闭策略。
    public init(
        title: Text,
        onClose: (() -> Void)? = nil,
        @ViewBuilder content: () -> Content,
        @ViewBuilder footer: () -> Footer
    ) {
        self.title = title
        self.onClose = onClose
        self.content = content()
        self.footer = footer()
    }

    public var body: some View {
        VStack(spacing: 0) {
            ESheetTitleBar(title: title, onClose: onClose)
            ESettingsPage { content }
            footer
                .frame(maxWidth: .infinity)
                .padding(.horizontal, theme.spacing.pageInset)
                .padding(.vertical, theme.spacing.group)
        }
        .background(theme.colors.background)
    }
}

/// 设置页可以只显示关闭入口，把当前分类标题留在滚动正文。
struct ESheetTitleBar: View {
    @Environment(\.eControlTheme) private var theme
    let title: Text?
    let onClose: (() -> Void)?

    var body: some View {
        HStack(spacing: theme.spacing.group) {
            if let title {
                title
                    .font(theme.typography.sectionTitle)
                    .foregroundStyle(theme.colors.text)
                    .accessibilityAddTraits(.isHeader)
            }
            Spacer(minLength: theme.spacing.group)
            if let onClose {
                ESheetCloseButton(Text("Close", tableName: "Settings", bundle: .module), action: onClose)
            }
        }
        .padding(.horizontal, theme.spacing.pageInset)
        .padding(.vertical, theme.spacing.controlGroup)
    }
}

public extension View {
    /// 从当前窗口呈现原生 sheet。沿用宿主主题和语言，绑定与关闭规则由宿主管理。
    func eSheet<Content: View>(
        isPresented: Binding<Bool>,
        onDismiss: (() -> Void)? = nil,
        @ViewBuilder content: @escaping () -> Content
    ) -> some View {
        ESheetPresenter(anchor: self) { anchor, style in
            anchor.sheet(isPresented: isPresented, onDismiss: onDismiss) {
                content().modifier(style)
            }
        }
    }

    /// 用被编辑对象的身份驱动原生 sheet，正文按内容尺寸适配。
    func eSheet<Item: Identifiable, Content: View>(
        item: Binding<Item?>,
        onDismiss: (() -> Void)? = nil,
        @ViewBuilder content: @escaping (Item) -> Content
    ) -> some View {
        ESheetPresenter(anchor: self) { anchor, style in
            anchor.sheet(item: item, onDismiss: onDismiss) { item in
                content(item).modifier(style)
            }
        }
    }
}

private struct ESheetPresenter<Anchor: View, Presentation: View>: View {
    @Environment(\.eControlTheme) private var theme
    @Environment(\.locale) private var locale
    @Environment(\.colorScheme) private var colorScheme
    let anchor: Anchor
    let present: (Anchor, ESheetContentStyle) -> Presentation

    var body: some View {
        // 独立宿主中的原生 sheet 可能跨过局部环境，例如 Playground 的预览语言。
        present(anchor, ESheetContentStyle(theme: theme, locale: locale, colorScheme: colorScheme))
    }
}

private struct ESheetContentStyle: ViewModifier {
    let theme: EControlTheme
    let locale: Locale
    let colorScheme: ColorScheme

    func body(content: Content) -> some View {
        content
            .eControlTheme(theme)
            .environment(\.locale, locale)
            .environment(\.colorScheme, colorScheme)
            .presentationSizing(.fitted)
    }
}
#endif
