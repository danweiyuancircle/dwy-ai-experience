#if os(macOS)
import AppKit

extension EFileOperation {
    var label: (title: String.LocalizationValue, icon: String) {
        switch self {
        case .createFile: ("New File…", "file-plus")
        case .createFolder: ("New Folder…", "folder-plus")
        case .upload: ("Upload…", "file-up")
        case .download: ("Download…", "download")
        case .preview: ("Preview", "eye")
        case .rename: ("Rename…", "pencil")
        case .copy: ("Copy to…", "copy")
        case .move: ("Move to…", "move")
        case .delete: ("Delete…", "trash")
        }
    }

    var usesSelection: Bool { self != .upload && self != .createFile && self != .createFolder }
}

extension BrowserModel {
    func fullPath(_ item: EFileItem) -> String { BrowserPath.join(path, item.name) }

    func submit(_ op: EFileOperation, targets: [EFileItem], input: String) {
        let destination: String
        if op == .copy || op == .move {
            guard let absolute = BrowserPath.directory(input), absolute != "/",
                  let source = targets.first.map(fullPath),
                  absolute != source, !absolute.hasPrefix(source + "/") else {
                error = text("Invalid file name or absolute path.")
                return
            }
            destination = absolute
        } else {
            guard BrowserPath.validName(input) else {
                error = text("Invalid file name or absolute path.")
                return
            }
            destination = BrowserPath.join(path, input)
        }
        guard !items.contains(where: { fullPath($0) == destination }) else {
            error = text("An item with this name already exists.")
            return
        }
        let source = targets.first.map(fullPath)
        run(op, targets: targets, names: [input]) { _, actions, _ in
            switch op {
            case .createFile: try await actions.createFile?(destination)
            case .createFolder: try await actions.createFolder?(destination)
            case .rename: if let source { try await actions.rename?(source, destination) }
            case .copy: if let source { try await actions.copy?(source, destination) }
            case .move: if let source { try await actions.move?(source, destination) }
            default: preconditionFailure("Unexpected file name prompt")
            }
        }
    }

    func deleteConfirmed(_ targets: [EFileItem]) {
        let paths = targets.map(fullPath)
        run(.delete, targets: targets, names: targets.map(\.name)) { index, actions, _ in
            try await actions.delete?(paths[index])
        }
    }

    func open(_ item: EFileItem) {
        let source = fullPath(item)
        if item.isDirectory {
            navigate(source)
        } else if provider.capabilities.preview != nil {
            run(.preview, targets: [item], names: [item.name]) { _, actions, _ in
                try await actions.preview?(source)
            }
        }
    }

    func pickUploads() {
        guard authorize(.upload, []) else { return }
        let id = request
        let panel = EFileDialog.makePanel(selection: provider.capabilities.uploadFolders ? .filesAndDirectories : .files,
                                          title: text("Select Files"), allowsMultipleSelection: true)
        panel.begin { [weak self] result in
            guard let self, id == self.request, result == .OK else { return }
            self.upload(panel.urls)
        }
    }

    func upload(_ urls: [URL]) {
        let directory = path
        run(.upload, targets: [], names: urls.map(\.lastPathComponent)) { [self] index, actions, progress in
            let url = urls[index]
            guard url.isFileURL, BrowserPath.validName(url.lastPathComponent) else { throw CocoaError(.fileReadInvalidFileName) }
            let access = url.startAccessingSecurityScopedResource()
            defer { if access { url.stopAccessingSecurityScopedResource() } }
            let values = try url.resourceValues(forKeys: [.isDirectoryKey, .isRegularFileKey, .isSymbolicLinkKey])
            guard values.isSymbolicLink != true,
                  values.isRegularFile == true || (actions.uploadFolders && values.isDirectory == true) else {
                throw NSError(domain: NSCocoaErrorDomain, code: NSFileReadUnsupportedSchemeError,
                              userInfo: [NSLocalizedDescriptionKey: text("Folder transfers are not supported.")])
            }
            try await actions.upload?(url, BrowserPath.join(directory, url.lastPathComponent), progress)
        }
    }

    func pickDownload(_ targets: [EFileItem]) {
        guard authorize(.download, targets) else { return }
        let id = request
        if targets.count == 1, !targets[0].isDirectory {
            let panel = EFileDialog.makeSavePanel(suggestedName: targets[0].name, allowedContentTypes: [])
            panel.begin { [weak self] result in
                guard let self, id == self.request, result == .OK, let url = panel.url else { return }
                self.download(targets, to: url, directory: false)
            }
        } else {
            Task {
                guard let folder = await EFileDialog.chooseDirectoryAsync(message: text("Select a destination folder")),
                      id == request else { return }
                download(targets, to: folder, directory: true)
            }
        }
    }

    func download(_ targets: [EFileItem], to url: URL, directory: Bool) {
        let paths = targets.map(fullPath)
        run(.download, targets: targets, names: targets.map(\.name)) { index, actions, progress in
            let access = url.startAccessingSecurityScopedResource()
            defer { if access { url.stopAccessingSecurityScopedResource() } }
            let target = directory ? url.appendingPathComponent(targets[index].name) : url
            try await actions.download?(paths[index], target, progress)
        }
    }

    // Finder 可在源视图关闭后兑现承诺。保留原会话和原目录，重新检查权限，不能触发解锁弹窗。
    func promise(_ targets: [EFileItem]) -> (@MainActor @Sendable (EFileItem, URL) async throws -> Void)? {
        guard authorize(.download, targets) else { return nil }
        let directory = path
        return { [provider] item, destination in
            guard targets.contains(item), case .enabled = provider.availability(.download, in: directory, selection: targets),
                  !item.isDirectory || provider.capabilities.downloadFolders,
                  let transfer = provider.capabilities.promiseDownload ?? provider.capabilities.download else {
                throw CocoaError(.fileWriteNoPermission)
            }
            try await transfer(BrowserPath.join(directory, item.name), destination) { _ in }
        }
    }
}
#endif
