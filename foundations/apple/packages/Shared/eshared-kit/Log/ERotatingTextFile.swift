import Foundation
import Puppy

/// 独立的原文日志文件，不经过应用日志的格式化与全局配置。同一 URL 由调用方串行访问。
public struct ERotatingTextFile {
    private let logger: FileRotationLogger

    /// 须使用已创建的专用目录，文件名加任意扩展名都会被当作归档轮转或删除。
    /// 文件超出字节上限后按 .1、.2 顺序轮转，.1 为最新归档。
    public init(url: URL, maxFileBytes: UInt64, maxArchivedFiles: UInt8) throws {
        let rotation = RotationConfig(suffixExtension: .numbering, maxFileSize: maxFileBytes,
                                      maxArchivedFilesCount: maxArchivedFiles)
        logger = try FileRotationLogger("ERotatingTextFile", fileURL: url, filePermission: "600",
                                        rotationConfig: rotation, writeMode: .print)
    }

    /// 同步追加原文并补 CRLF。写入失败由底层报告，不中断实时数据源。
    public func append(_ line: String) {
        logger.log(.info, string: line)
    }
}
