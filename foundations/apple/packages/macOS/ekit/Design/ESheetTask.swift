#if os(macOS)
import SwiftUI

/// 弹框的临时正文。宿主持有实际任务，成功后传 nil 展示业务内容或直接关闭。
public enum ESheetTask {
    /// 比例按 EProgress 的 0...1 规则显示。取消回调需立即退出等待并忽略迟到结果。
    case running(Text, progress: Double? = nil, onCancel: (() -> Void)? = nil)
    /// 操作标题由宿主本地化。关闭可返回上次结果，只有允许重试时才提供 retry。
    case failed(Text, detail: Text? = nil, close: (title: Text, action: () -> Void),
                retry: (title: Text, action: () -> Void)? = nil)
}
#endif
