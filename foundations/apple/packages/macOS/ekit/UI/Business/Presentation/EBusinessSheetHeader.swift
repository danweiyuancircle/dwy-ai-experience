#if os(macOS)
import SwiftUI

/// 设置页可以只显示关闭入口，把当前分类标题留在滚动正文。
public struct EBusinessSheetHeader<Toolbar: View>: View {
    @Environment(\.eControlTheme) private var theme
    private let title: Text?
    private let onClose: (() -> Void)?

    private let toolbar: Toolbar

    /// toolbar 放在标题与关闭按钮之间，操作直接继承紧凑内容样式。底部已有取消操作时 onClose 传 nil。
    public init(title: Text? = nil, onClose: (() -> Void)?,
                @ViewBuilder toolbar: () -> Toolbar = { EmptyView() }) {
        self.title = title
        self.onClose = onClose
        self.toolbar = toolbar()
    }

    public var body: some View {
        HStack(spacing: theme.spacing.group) {
            if let title {
                title
                    .font(theme.typography.sectionTitle)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .foregroundStyle(theme.colors.text)
                    .accessibilityAddTraits(.isHeader)
            }
            Spacer(minLength: theme.spacing.group)
            toolbar
            if let onClose {
                ESheetCloseButton(Text("Close", tableName: "Settings", bundle: .module), action: onClose)
            }
        }
        .environment(\.eIsSheetHeader, true)
        .eControlTheme(theme.sheetHeaderTheme)
        .padding(.horizontal, theme.spacing.pageInset)
        .padding(.vertical, theme.spacing.controlGroup)
    }
}
#endif
