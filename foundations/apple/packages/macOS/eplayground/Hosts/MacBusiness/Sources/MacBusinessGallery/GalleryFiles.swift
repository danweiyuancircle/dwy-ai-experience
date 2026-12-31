import Darwin
import EMacKit
import QuickLook
import SwiftUI

struct GalleryFileWindow: View {
    @Bindable var provider: GalleryFiles

    var body: some View {
        EFileBrowser(provider: provider, initialPath: "/Download")
            .frame(minWidth: 600, minHeight: 400)
            .quickLookPreview($provider.previewURL)
    }
}

/// 由 Gallery 的应用代理持有，关闭窗口后仍保留本次运行的示例文件。
@MainActor
@Observable
final class GalleryFiles: EFileBrowserProvider {
    var previewURL: URL?
    private var storage: GalleryFileStorage?

    private var files: GalleryFileStorage {
        get throws {
            if let storage { return storage }
            let new = try GalleryFileStorage()
            storage = new
            return new
        }
    }

    func list(_ directory: String) async throws -> [EFileItem] {
        let items = try await files.list(directory)
        EAppLog.info("File browser gallery loaded \(items.count) items.")
        return items
    }

    var capabilities: EFileCapabilities {
        var actions = EFileCapabilities()
        actions.createFile = { try await self.files.create($0, folder: false) }
        actions.createFolder = { try await self.files.create($0, folder: true) }
        actions.rename = { try await self.files.relocate($0, to: $1, copy: false) }
        actions.move = actions.rename
        actions.copy = { try await self.files.relocate($0, to: $1, copy: true) }
        actions.delete = { try await self.files.delete($0) }
        actions.preview = { self.previewURL = try await self.files.file($0) }
        actions.upload = { try await self.files.transfer($1, local: $0, upload: true, progress: $2) }
        actions.download = { try await self.files.transfer($0, local: $1, upload: false, progress: $2) }
        return actions
    }

    /// 仅在应用即将退出时同步清理，不能依赖进程结束时执行 deinit。
    func cleanUp() {
        guard let storage else { return }
        do {
            try FileManager.default.removeItem(at: storage.root)
        } catch {
            EAppLog.warn("Gallery temporary directory cleanup failed: \(error.localizedDescription)")
        }
    }
}

private actor GalleryFileStorage {
    let root: URL
    private let manager = FileManager.default

    init() throws {
        // macOS 的 /var 是系统链接。仅展开系统临时根，样例路径仍逐段拒绝链接。
        guard let temporary = realpath(manager.temporaryDirectory.path, nil) else {
            throw NSError(domain: NSPOSIXErrorDomain, code: Int(errno))
        }
        defer { free(temporary) }
        root = URL(fileURLWithPath: String(cString: temporary), isDirectory: true)
            .appending(component: "MacBusinessGallery-\(UUID().uuidString)", directoryHint: .isDirectory)
        try manager.createDirectory(at: root, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
        do {
            for folder in ["Download", "Documents", "Pictures", "DCIM", "Download/项目资料", "Download/会议记录", "Download/旅行照片"] {
                try manager.createDirectory(at: root.appending(path: folder), withIntermediateDirectories: false)
            }
            let samples = [
                "Download/使用说明.txt": "双击预览文件。可在临时目录中练习上传、下载、复制、移动与删除。\n退出 Gallery 后将清理示例目录。",
                "Download/会议纪要.txt": "本周完成文件浏览器交互验证，下一步核对传输进度和错误提示。",
                "Download/旅行清单.csv": "物品,数量\n相机,1\n充电器,2\n地图,1\n",
                "Download/项目资料/版本记录.txt": "初版：路径导航、搜索和文件管理。",
                "Download/会议记录/周一.txt": "核对上传与下载后的文件内容。",
                "Documents/草稿.txt": "文档目录示例。"
            ]
            for (name, text) in samples {
                try Data(text.utf8).write(to: root.appending(path: name), options: .withoutOverwriting)
            }
        } catch {
            do { try manager.removeItem(at: root) }
            catch { EAppLog.warn("Gallery sample cleanup failed: \(error.localizedDescription)") }
            throw error
        }
    }

    private enum Failure: LocalizedError {
        case invalidPath, notFile, recursiveMove

        var errorDescription: String? {
            switch self {
            case .invalidPath: "路径无效，示例目录中不允许使用链接或特殊文件。"
            case .notFile: "预览、上传和下载仅支持普通文件。"
            case .recursiveMove: "不能将文件夹复制或移动到自身或其子目录。"
            }
        }
    }

    private func attributes(_ url: URL) throws -> [FileAttributeKey: Any] {
        let values = try manager.attributesOfItem(atPath: url.path)
        let type = values[.type] as? FileAttributeType
        guard type == .typeDirectory || (type == .typeRegular && values[.referenceCount] as? Int == 1) else {
            throw Failure.invalidPath
        }
        return values
    }

    // 目录项逐段检查，避免中间目录是指向样例树外的链接。根目录只允许列出。
    private func resolve(_ path: String, creating: Bool = false) throws -> URL {
        guard path.hasPrefix("/"), path != "/", !path.contains(":"),
              !path.contains("\\"), path.rangeOfCharacter(from: .controlCharacters) == nil else {
            throw Failure.invalidPath
        }
        let components = String(path.dropFirst()).components(separatedBy: "/")
        var url = root
        _ = try attributes(root)
        for (index, component) in components.enumerated() {
            guard !component.isEmpty, component != ".", component != ".." else { throw Failure.invalidPath }
            url.append(component: component, directoryHint: .notDirectory)
            if creating && index == components.count - 1 {
                guard !manager.fileExists(atPath: url.path) else { throw CocoaError(.fileWriteFileExists) }
            } else {
                _ = try attributes(url)
            }
        }
        return url
    }

    func list(_ path: String) throws -> [EFileItem] {
        let directory = try path == "/" ? root : resolve(path)
        guard try attributes(directory)[.type] as? FileAttributeType == .typeDirectory else {
            throw Failure.invalidPath
        }
        return try manager.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil).map { child in
            let values = try attributes(child)
            let folder = values[.type] as? FileAttributeType == .typeDirectory
            return EFileItem(name: child.lastPathComponent, isDirectory: folder,
                             size: folder ? nil : (values[.size] as? NSNumber)?.int64Value,
                             modified: values[.modificationDate] as? Date)
        }
    }

    func file(_ path: String) throws -> URL {
        let url = try resolve(path)
        guard try attributes(url)[.type] as? FileAttributeType == .typeRegular else { throw Failure.notFile }
        return url
    }

    func create(_ path: String, folder: Bool) throws {
        let url = try resolve(path, creating: true)
        if folder {
            try manager.createDirectory(at: url, withIntermediateDirectories: false)
        } else {
            try Data().write(to: url, options: .withoutOverwriting)
        }
    }

    func delete(_ path: String) throws {
        let source = try resolve(path)
        try validateTree(source)
        try manager.removeItem(at: source)
    }

    // 从 Finder 在临时目录中加入的链接，也不能通过其父文件夹参与批量操作。
    private func validateTree(_ source: URL) throws {
        guard try attributes(source)[.type] as? FileAttributeType == .typeDirectory else { return }
        for item in try manager.contentsOfDirectory(at: source, includingPropertiesForKeys: nil) {
            try Task.checkCancellation()
            try validateTree(item)
        }
    }

    func relocate(_ path: String, to destination: String, copy: Bool) throws {
        let source = try resolve(path)
        let target = try resolve(destination, creating: true)
        guard !destination.lowercased().hasPrefix(path.lowercased() + "/") else { throw Failure.recursiveMove }
        try validateTree(source)
        if copy {
            try manager.copyItem(at: source, to: target)
        } else {
            try manager.moveItem(at: source, to: target)
        }
    }

    func transfer(_ path: String, local: URL, upload: Bool, progress: EFileTransferProgress) async throws {
        guard local.isFileURL, !local.hasDirectoryPath, !local.path.contains("\0") else { throw Failure.invalidPath }
        let remote = try upload ? resolve(path, creating: true) : file(path)
        let (source, target) = upload ? (local, remote) : (remote, local)
        let values = try attributes(source)
        guard values[.type] as? FileAttributeType == .typeRegular else { throw Failure.notFile }
        let size = (values[.size] as? NSNumber)?.doubleValue ?? 0
        let inputFD = open(source.path, O_RDONLY | (upload ? O_NOFOLLOW : O_NOFOLLOW_ANY) | O_CLOEXEC)
        guard inputFD >= 0 else { throw NSError(domain: NSPOSIXErrorDomain, code: Int(errno)) }
        let input = FileHandle(fileDescriptor: inputFD, closeOnDealloc: true)
        try Task.checkCancellation()
        let fd = open(target.path, O_WRONLY | O_CREAT | O_EXCL | (upload ? O_NOFOLLOW_ANY : O_NOFOLLOW) | O_CLOEXEC, 0o600)
        guard fd >= 0 else { throw NSError(domain: NSPOSIXErrorDomain, code: Int(errno)) }
        let output = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
        do {
            var written = 0
            while let chunk = try input.read(upToCount: 1_048_576), !chunk.isEmpty {
                try Task.checkCancellation()
                try output.write(contentsOf: chunk)
                written += chunk.count
                if size > 0 { await progress(min(1, Double(written) / size)) }
            }
            try Task.checkCancellation()
            try output.close()
            await progress(1)
        } catch {
            // 更新进度期间 actor 可重入，只清理本次实际创建且仍在原位置的文件。
            var opened = stat(), current = stat()
            guard fstat(fd, &opened) == 0, lstat(target.path, &current) == 0,
                  opened.st_dev == current.st_dev, opened.st_ino == current.st_ino else { throw error }
            do { try manager.removeItem(at: target) }
            catch { EAppLog.warn("Gallery partial transfer cleanup failed: \(error.localizedDescription)") }
            throw error
        }
    }
}
