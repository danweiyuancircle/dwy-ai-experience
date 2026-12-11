#if os(macOS)
import SwiftUI

/// 窗口独占任务的进度内容。通过 `eLoadingSheet` 挂在任务所属窗口，任务结束由宿主关闭。
public struct ELoadingSheet: View {
    @Environment(\.eControlTheme) private var theme
    private let title: Text
    private let fraction: EProgressFraction?
    private let onCancel: (() -> Void)?

    /// `fraction` 为空时显示不定进度。取消回调只请求终止，异步清理期间可移除该回调。
    public init(title: Text, fraction: EProgressFraction? = nil, onCancel: (() -> Void)? = nil) {
        self.title = title
        self.fraction = fraction
        self.onCancel = onCancel
    }

    public var body: some View {
        ETaskProgress(title, fraction: fraction) {
            if let onCancel {
                EButton(role: .cancel, action: onCancel) {
                    Text("common.cancel", tableName: "Workflow", bundle: .module)
                }
                .keyboardShortcut(.cancelAction)
            }
        }
        .padding(theme.spacing.pageInset)
        .frame(width: 320)
        .interactiveDismissDisabled()
    }
}

public extension View {
    /// 在所属窗口显示原生模态进度，阻止操作底层窗口。宿主应在成功、失败或取消清理后复位绑定。
    func eLoadingSheet(isPresented: Binding<Bool>, title: Text, fraction: EProgressFraction? = nil,
                       onCancel: (() -> Void)? = nil) -> some View {
        eSheet(isPresented: isPresented) {
            ELoadingSheet(title: title, fraction: fraction, onCancel: onCancel)
        }
    }
}
#endif
