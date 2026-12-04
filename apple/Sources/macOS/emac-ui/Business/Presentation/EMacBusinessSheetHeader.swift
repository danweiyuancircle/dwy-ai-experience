#if os(macOS)
import SwiftUI

/// 业务弹框的统一标题和关闭入口。原生宿主负责呈现与窗口归属。
public struct EMacBusinessSheetHeader: View {
    private let title: Text?
    private let onClose: () -> Void

    /// 设置右栏可以省略标题，页面标题随分类内容显示。
    public init(title: Text? = nil, onClose: @escaping () -> Void) {
        self.title = title
        self.onClose = onClose
    }

    public var body: some View {
        ESheetTitleBar(title: title, onClose: onClose)
    }
}
#endif
