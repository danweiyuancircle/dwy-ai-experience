#if os(macOS)
/// 应用的相对字号偏好。标准档保留宿主字号，按平台应用到主题或动态字体。
public enum EBusinessTextSize: String, CaseIterable, Identifiable, Sendable {
    case small, standard, large
    public var id: String { rawValue }
}

/// 输入语义决定原生编辑器。密码不能通过普通文本框或多行输入展示。
public enum ETextFieldType: Sendable { case text, password, search }

/// 调用方明确提供的内容状态，不能根据数据集合推断。
public enum EContentState: Hashable, Sendable {
    case idle, loading, empty, failure, success

    package var symbol: String {
        switch self {
        case .idle: "circle.dashed"
        case .loading: "hourglass"
        case .empty: "tray"
        case .failure: "exclamationmark.triangle"
        case .success: "checkmark.circle"
        }
    }
}

/// 取消请求由任务所有者响应，不能将请求当成任务完成。
public enum ETaskPhase: Sendable {
    case running, cancelling, cancelled, succeeded, failed

    package var isActive: Bool { self == .running || self == .cancelling }
}

/// 外部进度的校验边界。拒绝无穷、NaN 和越界比例，不截断或虚构 100%。
public struct EProgressValue: Equatable, Sendable {
    public let fraction: Double

    public init?(_ fraction: Double) {
        guard fraction.isFinite, (0...1).contains(fraction) else { return nil }
        self.fraction = fraction
    }
}

/// 同一任务清理完成前只发一次取消请求。任务是否已经结束由宿主回写。
package struct ETaskCancellation {
    package private(set) var requested = false

    package init() {}

    package mutating func request(_ cancel: () -> Void) {
        guard !requested else { return }
        requested = true
        cancel()
    }
}
#endif
