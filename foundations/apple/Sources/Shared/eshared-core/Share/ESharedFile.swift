import CoreTransferable
import Foundation
import UniformTypeIdentifiers

/// 用户选择分享目标后才生成内容的文件，供系统 ShareLink 使用。
///
/// 日志导出、截图、打包等内容生成成本高，只有用户真的选了目标才调用 `load`。
/// 内容写入独立临时目录后交给系统复制；临时目录由系统按常规策略清理，
/// 不在分享结束时立即删除，因为系统不通知接收方何时读完。
/// `load` 抛错时本次分享由系统终止；需要给用户反馈的错误由调用方在 `load` 里自行处理。
public struct ESharedFile: Transferable, Sendable {
    public let fileName: String
    private let load: @Sendable () async throws -> Data

    /// fileName 带扩展名，接收方据此识别类型；不含路径分隔符。
    public init(fileName: String, load: @escaping @Sendable () async throws -> Data) {
        self.fileName = fileName
        self.load = load
    }

    public static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: .data) { file in
            SentTransferredFile(try await file.write(), allowAccessingOriginalFile: false)
        }
        .suggestedFileName { $0.fileName }
    }

    func write() async throws -> URL {
        let data = try await load()
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("ESharedFile-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = directory.appendingPathComponent((fileName as NSString).lastPathComponent)
        try data.write(to: url)
        return url
    }
}
