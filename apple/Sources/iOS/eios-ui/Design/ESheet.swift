#if os(iOS)
import SwiftUI

/// 原生 Sheet 的导航外壳。放在 `.sheet` 内容闭包内，由发起页持有呈现状态和关闭后的任务。
public struct ESheet<Content: View, Actions: View>: View {
    @Environment(\.dismiss) private var dismiss

    private let title: Text
    private let dismissTitle: Text
    private let detents: Set<PresentationDetent>
    private let isDismissDisabled: Bool
    private let actions: Actions
    private let content: Content

    /// 默认展示全高，浏览类面板可传 `[.medium, .large]`。保存期间可同时禁用关闭按钮与下拉关闭。
    /// 内容可直接使用 `EForm` 或 `List`，各自保留原生滚动和安全区处理。
    public init(
        title: Text,
        dismissTitle: Text,
        detents: Set<PresentationDetent> = [.large],
        isDismissDisabled: Bool = false,
        @ViewBuilder actions: () -> Actions = { EmptyView() },
        @ViewBuilder content: () -> Content
    ) {
        self.title = title
        self.dismissTitle = dismissTitle
        self.detents = detents
        self.isDismissDisabled = isDismissDisabled
        self.actions = actions()
        self.content = content()
    }

    public var body: some View {
        NavigationStack {
            content
                .navigationTitle(title)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(role: .cancel) { dismiss() } label: {
                            Label { dismissTitle } icon: { Image(systemName: "xmark") }
                                .labelStyle(.iconOnly)
                        }
                        .disabled(isDismissDisabled)
                    }
                    ToolbarItemGroup(placement: .primaryAction) { actions }
                }
        }
        .presentationDetents(detents)
        .presentationDragIndicator(.visible)
        .interactiveDismissDisabled(isDismissDisabled)
    }
}
#endif
