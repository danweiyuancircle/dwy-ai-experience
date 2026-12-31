#if os(macOS)
import Foundation
import Observation

/// 宿主持有的单个浏览器控制器。调用只作用于已挂载场景，不会启动设备连接。
@MainActor @Observable public final class EFileBrowserControl {
    private(set) var revision = UUID()
    private(set) var reset = UUID()
    private(set) var prompt = UUID()

    public init() {}
    /// 重新读取当前路径，适合宿主收到新快照或页面重新激活后调用。
    public func reload() { revision = UUID() }
    /// 使已提交的选择失效，不修改当前目录。
    public func clearSelection() { reset = UUID() }
    /// 请求显示路径输入框，宿主自行判断当前窗口及快捷键上下文。
    public func goToFolder() { prompt = UUID() }
}

/// 用户选择跳过当前项目，例如保留同名文件。继续批次但不计入成功。
public struct EFileTransferSkipped: Error, Sendable {
    public init() {}
}

/// 当前目录的一项。名称是单个路径段，同一目录中必须唯一。未知元数据传 nil。
public struct EFileItem: Identifiable, Equatable, Sendable {
    public var id: String { name }
    public let name: String
    public let isDirectory: Bool
    public let size: Int64?
    public let modified: Date?
    /// 设备提供的无时区原文，仅用于展示，排序仍使用 modified。
    public let modifiedText: String?

    /// size 单位为字节。名称原样保留空格，不能包含分隔符或控制字符。
    public init(name: String, isDirectory: Bool, size: Int64? = nil, modified: Date? = nil, modifiedText: String? = nil) {
        self.name = name
        self.isDirectory = isDirectory
        self.size = size
        self.modified = modified
        self.modifiedText = modifiedText
    }
}

/// 传输过程中在主线程报告当前项目的完成比例，范围 0...1，返回前完成所有写入。
public typealias EFileTransferProgress = @MainActor @Sendable (Double) -> Void

/// 支持由宿主动态授权的标准操作。上传、创建作用于当前目录，其他操作作用于所选项。
public enum EFileOperation: CaseIterable, Sendable {
    case upload, createFile, createFolder, preview, download, rename, copy, move, delete
}

/// 已实现操作的当前可用性。解锁只启动宿主流程，成功后由用户重新发起操作。
public enum EFileAvailability {
    case enabled
    case hidden
    case disabled(String)
    case locked(String, @MainActor () -> Void)
    /// 宿主确认前台会话仍有效后可调用一次续办。只重开操作界面或预览，不自动恢复拖放或写入。
    case requiresAuthorization(String, @MainActor (@escaping @MainActor () -> Void) -> Void)
}

/// 仅填入已支持的操作。所有路径均为绝对路径（包括目标名称），闭包不阻塞主线程。
/// 宿主执行前须重新核实会话、访问权限与冲突策略，遵守任务取消，不得静默覆盖同名项。
@MainActor
public struct EFileCapabilities {
    public var createFile: (@MainActor (String) async throws -> Void)?
    public var createFolder: (@MainActor (String) async throws -> Void)?
    public var preview: (@MainActor (String) async throws -> Void)?
    public var delete: (@MainActor (String) async throws -> Void)?
    public var rename: (@MainActor (String, String) async throws -> Void)?
    public var copy: (@MainActor (String, String) async throws -> Void)?
    public var move: (@MainActor (String, String) async throws -> Void)?
    public var upload: (@MainActor (URL, String, EFileTransferProgress) async throws -> Void)?
    public var download: (@MainActor (String, URL, EFileTransferProgress) async throws -> Void)?
    /// Finder 拖出有不同的落盘策略时提供。未提供时沿用 download。
    public var promiseDownload: (@MainActor (String, URL, EFileTransferProgress) async throws -> Void)?
    public var uploadFolders = false
    public var downloadFolders = false

    /// 默认为只读。子目录导航与复制路径不需要额外操作。
    public init() {}

    func supports(_ operation: EFileOperation) -> Bool {
        switch operation {
        case .upload: upload != nil
        case .createFile: createFile != nil
        case .createFolder: createFolder != nil
        case .preview: preview != nil
        case .download: download != nil
        case .rename: rename != nil
        case .copy: copy != nil
        case .move: move != nil
        case .delete: delete != nil
        }
    }
}

/// 每个设备会话提供一个稳定实例。切换设备时替换实例，勿把旧操作重定向到新设备。
@MainActor
public protocol EFileBrowserProvider: AnyObject {
    /// 非阻塞读取指定绝对目录，失败抛错，不能用空列表表示失败。
    func list(_ directory: String) async throws -> [EFileItem]
    /// 返回当前会话的操作实现。只读浏览无需实现。
    var capabilities: EFileCapabilities { get }
    /// 动态权限或产品限制。菜单显示和真正执行时均检查，不能在查询时弹窗。
    func availability(_ operation: EFileOperation, in directory: String, selection: [EFileItem]) -> EFileAvailability
    /// 浏览器内的操作按批次回调一次。remaining 是取消或撤权等原因未完成的数量。
    func didFinish(_ operation: EFileOperation, completed: Int, skipped: Int, failed: Int, remaining: Int)
}

public extension EFileBrowserProvider {
    func didFinish(_ operation: EFileOperation, completed: Int, skipped: Int, failed: Int, remaining: Int) {}

    var capabilities: EFileCapabilities { EFileCapabilities() }

    func availability(_ operation: EFileOperation, in directory: String, selection: [EFileItem]) -> EFileAvailability {
        .enabled
    }
}
#endif
