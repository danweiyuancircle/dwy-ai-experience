#if os(macOS)
import SwiftUI

/// 设置页可以只显示关闭入口，把当前分类标题留在滚动正文。
public struct EBusinessSheetHeader: View {
    @Environment(\.eControlTheme) private var theme
    private let title: Text?
    private let onClose: (() -> Void)?

    /// 设置页可省略标题。底部已有取消操作时传 nil，避免重复关闭入口。
    public init(title: Text? = nil, onClose: (() -> Void)?) {
        self.title = title
        self.onClose = onClose
    }

    public var body: some View {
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
        .eControlPlacement(.toolbar)
        .padding(.horizontal, theme.spacing.pageInset)
        .padding(.vertical, theme.spacing.controlGroup)
    }
}
#endif
