#if os(macOS)
import AppKit
import EMacCore
import ESharedCore
import SwiftUI

/// 供系统分享或保存的文件。应用保有现有文件及沙盒访问的生命周期。
public enum EFileExportSource: Sendable {
    case file(URL)
    /// 内存生成的图片、归档或文档应提供对应的文件扩展名。
    case data(Data)
}

/// 在原生分享菜单和系统保存框中导出同一份文件内容。
public struct EFileActions: View {
    @Environment(\.eControlTheme) private var theme
    @Environment(\.locale) private var locale
    @State private var presenter = MacFileActionPresenter()
    private enum Layout {
        case file
        case share
        case settings(Text, Text?)
    }
    private let layout: Layout
    private let prepare: @MainActor () async throws -> EPreparedExportFile

    /// 每次操作时才读取文件或生成数据。现有文件须保持可读，直到原生操作结束。
    public init(fileName: String, load: @escaping @MainActor () async throws -> EFileExportSource) {
        layout = .file
        prepare = {
            let source = try await load()
            return try await Task.detached(priority: .userInitiated) {
                try EPreparedExportFile.prepare(source, fileName: fileName)
            }.value
        }
    }

    private init(appName: String, layout: Layout) {
        self.layout = layout
        prepare = {
            try await Task.detached(priority: .userInitiated) {
                try EPreparedExportFile.exportLogs(appName: appName)
            }.value
        }
    }

    /// 启动时须初始化应用的 EAppLog。传入 settingsTitle 后整行可点，detail 仅用于设置行。
    /// 独立入口保留分享按钮。两种布局都在点击后才采集版本、硬件和日志。
    public static func logs(appName: String, settingsTitle: Text? = nil, detail: Text? = nil) -> Self {
        Self(appName: appName, layout: settingsTitle.map { .settings($0, detail) } ?? .share)
    }

    public var body: some View {
        @Bindable var presenter = presenter
        HStack(spacing: theme.spacing.controlGroup) {
            if case .settings(let title, let detail) = layout {
                ESettingsRow(title, systemImage: "doc.text.magnifyingglass", detail: detail, action: { run(.share) })
                    .background(EFileActionAnchor(presenter: presenter))
            } else {
                EButton(action: { run(.share) }) {
                    Label { supportText("Share") } icon: { Image(systemName: "square.and.arrow.up") }
                }
                .background(EFileActionAnchor(presenter: presenter))
                if case .file = layout {
                    EButton(action: { run(.save) }) {
                        Label { supportText("Save As") } icon: { Image(systemName: "arrow.down.document") }
                    }
                }
            }
            if presenter.busy {
                EProgressView().accessibilityLabel(supportText("Preparing file"))
            }
        }
        .disabled(presenter.busy)
        .eAlert(Text(localized("Export failed")), error: $presenter.errorMessage, dismissTitle: Text(localized("OK")))
    }

    private func run(_ action: MacFileActionPresenter.Action) {
        Task { await presenter.perform(action, locale: locale, prepare: prepare) }
    }

    private func localized(_ key: String.LocalizationValue) -> String {
        String(localized: key, table: "Support", bundle: .module, locale: locale)
    }
}

enum SupportFileError: LocalizedError {
    case invalidName
    case notAFile
    case noWindow
    case noLogs
    case logExportFailed

    var errorDescription: String? { message(locale: .current) }

    func message(locale: Locale) -> String {
        let key: String.LocalizationValue = switch self {
        case .invalidName: "Enter a valid file name."
        case .notAFile: "This item is not a readable file."
        case .noWindow: "Open the export from a visible window."
        case .noLogs: "There are no logs to export."
        case .logExportFailed: "Unable to archive the logs."
        }
        return String(localized: key, table: "Support", bundle: .module, locale: locale)
    }
}

/// 为自定义分享入口管理导出文件。宿主负责在最后一个使用方结束后清理。
public struct EPreparedExportFile: Sendable {
    /// 分享服务使用的文件地址，操作完成前须保持可读。
    public let url: URL
    let suggestedName: String
    private let ownedDirectory: URL?

    /// 内存内容写入每次独立的临时目录，已有文件仅借用。文件名不能包含路径。
    public static func prepare(_ source: EFileExportSource, fileName: String) throws -> Self {
        try validate(fileName: fileName)
        switch source {
        case .file(let url):
            guard url.isFileURL, try url.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile == true,
                  FileManager.default.isReadableFile(atPath: url.path) else {
                throw SupportFileError.notAFile
            }
            return Self(url: url, suggestedName: fileName, ownedDirectory: nil)
        case .data(let data):
            return try temporaryFile(named: fileName) { try data.write(to: $0, options: .atomic) }
        }
    }

    static func exportLogs(appName: String) throws -> Self {
        guard let config = EAppLog.currentConfig else { throw SupportFileError.noLogs }
        let name = ELogExport.makeFileName(prefix: appName) + ".zip"
        try validate(fileName: name)
        EAppLog.flush()
        let fm = FileManager.default
        let staging = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        let logs = staging.appendingPathComponent("Logs", isDirectory: true)
        try fm.createDirectory(at: logs, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: staging) }
        do {
            // 只复制 Puppy 当前文件和编号轮转文件，不把同目录的其他应用数据带进分享包。
            let names = Set((0...config.maxArchivedFilesCount).map { $0 == 0 ? config.fileName : "\(config.fileName).\($0)" })
            let keys: Set<URLResourceKey> = [.isRegularFileKey, .fileSizeKey, .isSymbolicLinkKey]
            let files = try fm.contentsOfDirectory(at: config.directoryURL, includingPropertiesForKeys: Array(keys))
            var hasLogs = false
            for url in files where names.contains(url.lastPathComponent) {
                let values = try url.resourceValues(forKeys: keys)
                guard values.isRegularFile == true, values.isSymbolicLink == false, let size = values.fileSize, size > 0 else { continue }
                try fm.copyItem(at: url, to: logs.appendingPathComponent(url.lastPathComponent))
                hasLogs = true
            }
            guard hasLogs else { throw SupportFileError.noLogs }
            let data = try JSONSerialization.data(withJSONObject: diagnostics(appName: appName), options: [.prettyPrinted, .sortedKeys])
            try data.write(to: staging.appendingPathComponent("diagnostics.json"))
            return try temporaryFile(named: name) { try ELogExport.archive(staging, to: $0) }
        } catch SupportFileError.noLogs {
            throw SupportFileError.noLogs
        } catch {
            EAppLog.error("Diagnostic export failed (\((error as NSError).code))")
            throw SupportFileError.logExportFailed
        }
    }

    private static func diagnostics(appName: String) -> [String: String] {
        func hardware(_ key: String) -> String? {
            var size = 0
            guard sysctlbyname(key, nil, &size, nil, 0) == 0, size > 0 else { return nil }
            var bytes = [UInt8](repeating: 0, count: size)
            guard sysctlbyname(key, &bytes, &size, nil, 0) == 0 else { return nil }
            return String(decoding: bytes.prefix { $0 != 0 }, as: UTF8.self)
        }

        let process = ProcessInfo.processInfo
        var info = ["appName": appName, "systemVersion": process.operatingSystemVersionString,
                    "memoryBytes": String(process.physicalMemory)]
        info["appVersion"] = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
        info["buildNumber"] = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String
        info["hardwareModel"] = hardware("hw.model")
        info["chip"] = hardware("machdep.cpu.brand_string")
        return info
    }

    func save(to destination: URL) throws {
        if url.standardizedFileURL == destination.standardizedFileURL { return }
        try Data(contentsOf: url, options: .mappedIfSafe).write(to: destination, options: .atomic)
    }

    /// 分享完成、取消或失败后调用，仅清理本次创建的目录。
    public func cleanUp() {
        if let ownedDirectory { try? FileManager.default.removeItem(at: ownedDirectory) }
    }

    private static func validate(fileName: String) throws {
        guard !fileName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              fileName != ".", fileName != "..",
              fileName.rangeOfCharacter(from: CharacterSet(charactersIn: "/\\:\0")) == nil else {
            throw SupportFileError.invalidName
        }
    }

    private static func temporaryFile(named fileName: String, write: (URL) throws -> Void) throws -> Self {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
        let url = directory.appendingPathComponent(fileName, isDirectory: false)
        let file = Self(url: url, suggestedName: fileName, ownedDirectory: directory)
        do {
            try write(url)
            return file
        } catch {
            file.cleanUp()
            throw error
        }
    }
}

@MainActor
@Observable
private final class MacFileActionPresenter {
    enum Action { case share, save }
    @ObservationIgnored weak var anchor: NSView?
    private(set) var busy = false
    var errorMessage: String?

    func perform(_ action: Action, locale: Locale, prepare: @MainActor () async throws -> EPreparedExportFile) async {
        guard !busy else { return }
        guard let anchor, let window = anchor.window, window.isVisible else {
            errorMessage = SupportFileError.noWindow.message(locale: locale)
            return
        }

        busy = true
        defer { busy = false }
        do {
            let file = try await prepare()
            defer { file.cleanUp() }
            guard anchor.window === window, window.isVisible else { throw SupportFileError.noWindow }
            switch action {
            case .share:
                try await withCheckedThrowingContinuation { continuation in
                    MacFileSharingSession(onFinish: { continuation.resume(with: $0) })
                        .present(file.url, relativeTo: anchor)
                }
            case .save:
                guard let destination = await EFileDialog.chooseSaveDestination(
                    suggestedName: file.suggestedName, attachedTo: window
                ) else { return }
                try await Task.detached(priority: .userInitiated) { try file.save(to: destination) }.value
            }
        } catch let error as SupportFileError {
            errorMessage = error.message(locale: locale)
        } catch is CancellationError {
            return
        } catch let error as NSError where error.domain == NSCocoaErrorDomain && error.code == NSUserCancelledError {
            return
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

private struct EFileActionAnchor: NSViewRepresentable {
    let presenter: MacFileActionPresenter

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        presenter.anchor = view
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        presenter.anchor = nsView
    }
}

@MainActor
private final class MacFileSharingSession: NSObject, @MainActor NSSharingServicePickerDelegate, @MainActor NSSharingServiceDelegate {
    private var picker: EFileSharingPicker?
    private var service: NSSharingService?
    private var onFinish: ((Result<Void, Error>) -> Void)?
    // AppKit 的两个 delegate 都是弱引用。即使视图消失，文件也须保留到服务结束。
    private var retainedSession: MacFileSharingSession?

    init(onFinish: @escaping (Result<Void, Error>) -> Void) { self.onFinish = onFinish }

    func present(_ url: URL, relativeTo anchor: NSView) {
        let picker = EFileSharingPicker(file: url, delegate: self)
        self.picker = picker
        retainedSession = self
        picker.present(relativeTo: anchor.bounds, of: anchor)
    }

    func sharingServicePicker(_ sharingServicePicker: NSSharingServicePicker, delegateFor service: NSSharingService) -> (any NSSharingServiceDelegate)? {
        self.service = service
        return self
    }

    func sharingServicePicker(_ sharingServicePicker: NSSharingServicePicker, didChoose service: NSSharingService?) {
        if let service {
            self.service = service
            service.delegate = self
        } else {
            finish(.success(()))
        }
    }

    func sharingService(_ sharingService: NSSharingService, didShareItems items: [Any]) {
        if sharingService === service { finish(.success(())) }
    }

    func sharingService(_ sharingService: NSSharingService, didFailToShareItems items: [Any], error: Error) {
        if sharingService === service { finish(.failure(error)) }
    }

    private func finish(_ result: Result<Void, Error>) {
        let callback = onFinish
        onFinish = nil
        picker = nil
        service = nil
        retainedSession = nil
        callback?(result)
    }
}
#endif
