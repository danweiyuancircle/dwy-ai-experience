#if os(macOS)
import SwiftUI

/// 仅控制正文，标题、工具栏和底部操作不随正文滚动。
public enum ESheetLayout: Sendable {
    /// 表单自动添加边距和滚动区。
    case scroll
    /// 状态内容居中，高度不足时允许滚动。
    case center
    /// 预览或自带滚动的内容使用全部可用空间。
    case fill
}

/// 宿主提供稳定的窗口尺寸，状态切换只替换正文。
public struct ESheet<Content: View, Toolbar: View, Footer: View>: View {
    @Environment(\.eControlTheme) private var theme
    private let title: Text
    private let onClose: (() -> Void)?
    private let layout: ESheetLayout
    private let toolbar: Toolbar?
    private let task: ESheetTask?
    private let content: Content?
    private let footer: Footer?

    /// 有取消按钮时可省略 onClose。需提供右上角关闭入口时，onClose 负责执行关闭策略。
    /// task 非空时替换正文和操作区，取消或失败关闭由宿主回写状态。
    public init(
        title: Text,
        layout: ESheetLayout = .scroll,
        onClose: (() -> Void)? = nil,
        task: ESheetTask? = nil,
        @ViewBuilder content: () -> Content,
        @ViewBuilder toolbar: () -> Toolbar = { EmptyView() },
        @ViewBuilder footer: () -> Footer = { EmptyView() }
    ) {
        self.title = title
        self.layout = layout
        self.toolbar = task == nil ? toolbar() : nil
        self.onClose = onClose
        self.task = task
        self.content = task == nil ? content() : nil
        self.footer = task == nil ? footer() : nil
    }

    public var body: some View {
        VStack(spacing: 0) {
            EBusinessSheetHeader(title: title, onClose: task == nil ? onClose : nil) { toolbar }
                .fixedSize(horizontal: false, vertical: true)
            bodyContent
                .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity)
                .clipped()
            if let footer, Footer.self != EmptyView.self {
                footer
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, theme.spacing.pageInset)
                    .padding(.vertical, theme.spacing.group)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .background(theme.colors.background)
    }

    @ViewBuilder private var bodyContent: some View {
        if let task {
            ViewThatFits(in: .vertical) {
                taskContent(task).fixedSize(horizontal: false, vertical: true)
                ScrollView { taskContent(task) }
            }
            .padding(theme.spacing.pageInset)
            .interactiveDismissDisabled()
        } else if let content {
            businessContent(content)
        }
    }

    @ViewBuilder private func taskContent(_ task: ESheetTask) -> some View {
        switch task {
        case let .running(title, progress, cancel):
            if let progress {
                EProgress(title, progress: progress, onCancel: cancel)
            } else {
                VStack(spacing: theme.spacing.group) {
                    EProgress().accessibilityHidden(true)
                    title.foregroundStyle(theme.colors.text)
                    if let cancel {
                        EButton(emphasis: .secondary, role: .cancel, action: cancel) {
                            Text("common.cancel", tableName: "Workflow", bundle: .module)
                        }
                        .keyboardShortcut(.cancelAction)
                    }
                }
            }
        case let .failed(title, detail, close, retry):
            VStack(spacing: theme.spacing.group) {
                title.font(theme.typography.sectionTitle).foregroundStyle(theme.colors.text)
                detail?.foregroundStyle(theme.colors.secondaryText)
                HStack {
                    EButton(emphasis: .secondary, role: .cancel, action: close.action) { close.title }
                        .keyboardShortcut(.cancelAction)
                    if let retry {
                        EButton(emphasis: .primary, action: retry.action) { retry.title }
                    }
                }
            }
            .multilineTextAlignment(.center)
        }
    }

    @ViewBuilder private func businessContent(_ content: Content) -> some View {
        switch layout {
        case .scroll:
            ESettingsPage { content }
        case .center:
            ViewThatFits(in: .vertical) {
                content.fixedSize(horizontal: false, vertical: true)
                ScrollView { content.frame(maxWidth: .infinity) }
            }
            .padding(.horizontal, theme.spacing.pageInset)
        case .fill:
            content
        }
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
            .environment(\.eIsSheetHeader, false)
            .environment(\.locale, locale)
            .environment(\.colorScheme, colorScheme)
            .presentationSizing(.fitted)
    }
}
#endif
