#if os(iOS)
import SwiftUI

/// 原生 Sheet 的导航外壳。放在 `.sheet` 内容闭包内，由发起页持有呈现状态和关闭后的任务。
public struct ESheet<Content: View, Actions: View>: View {
    @Environment(\.dismiss) private var dismiss

    @Environment(\.eControlTheme) private var theme
    private let title: Text
    private let dismissTitle: Text
    private let dismissIdentifier: String?
    private let detents: Set<PresentationDetent>
    private let isDismissDisabled: Bool
    private let actions: Actions?
    private let task: ESheetTask?
    private let content: Content?

    /// 默认展示全高，浏览类面板可传 `[.medium, .large]`。保存期间可同时禁用关闭按钮与下拉关闭。
    /// 内容可直接使用 `EForm` 或 `List`，各自保留原生滚动和安全区处理。
    /// dismissIdentifier 沿用应用已有的关闭按钮辅助功能标识。
    /// task 非空时替换正文和操作区，取消或失败关闭由宿主回写状态。
    public init(
        title: Text,
        dismissTitle: Text,
        dismissIdentifier: String? = nil,
        detents: Set<PresentationDetent> = [.large],
        isDismissDisabled: Bool = false,
        task: ESheetTask? = nil,
        @ViewBuilder actions: () -> Actions = { EmptyView() },
        @ViewBuilder content: () -> Content
    ) {
        self.title = title
        self.dismissTitle = dismissTitle
        self.dismissIdentifier = dismissIdentifier
        self.detents = detents
        self.isDismissDisabled = isDismissDisabled
        self.actions = task == nil ? actions() : nil
        self.task = task
        self.content = task == nil ? content() : nil
    }

    public var body: some View {
        NavigationStack {
            Group {
                if let task {
                    ViewThatFits(in: .vertical) {
                        taskContent(task).fixedSize(horizontal: false, vertical: true)
                        ScrollView { taskContent(task) }
                    }
                    .padding(theme.spacing.group)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    content
                }
            }
                .navigationTitle(title)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    if task == nil {
                        EToolbarIconItem.close(dismissTitle, isEnabled: !isDismissDisabled,
                                               accessibilityIdentifier: dismissIdentifier) { dismiss() }
                        ToolbarItemGroup(placement: .primaryAction) { actions }
                    }
                }
        }
        .presentationDetents(detents)
        .presentationDragIndicator(task == nil ? .visible : .hidden)
        .interactiveDismissDisabled(task != nil || isDismissDisabled)
    }

    @ViewBuilder private func taskContent(_ task: ESheetTask) -> some View {
        switch task {
        case let .running(title, progress, cancel):
            if let progress {
                EProgress(title, progress: progress, onCancel: cancel)
            } else {
                VStack(spacing: theme.spacing.group) {
                    ELoading().accessibilityHidden(true)
                    title.foregroundStyle(theme.colors.primary)
                    if let cancel {
                        EButton(emphasis: .secondary, role: .cancel, action: cancel) {
                            Text("cancel", bundle: .module)
                        }
                    }
                }
            }
        case let .failed(title, detail, close, retry):
            VStack(spacing: theme.spacing.group) {
                title.font(theme.typography.sectionTitle).foregroundStyle(theme.colors.primary)
                detail?.font(theme.typography.body).foregroundStyle(theme.colors.secondary)
                HStack(spacing: theme.spacing.controlGroup) {
                    EButton(emphasis: .secondary, role: .cancel, action: close.action) { close.title }
                    if let retry {
                        EButton(emphasis: .primary, action: retry.action) { retry.title }
                    }
                }
            }
            .multilineTextAlignment(.center)
        }
    }
}
#endif
