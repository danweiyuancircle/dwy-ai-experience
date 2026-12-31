#if os(macOS)
import Foundation
import Observation

func fileBrowserText(_ key: String.LocalizationValue, locale: Locale) -> String {
    String(localized: key, table: "FileBrowser", bundle: .module, locale: locale)
}

enum BrowserPath {
    static func validName(_ name: String) -> Bool {
        !name.isEmpty && name != "." && name != ".." && !name.contains("/")
            && name.rangeOfCharacter(from: .controlCharacters) == nil
    }

    static func directory(_ value: String) -> String? {
        let parts = value.split(separator: "/").map(String.init)
        guard value.hasPrefix("/"), parts.allSatisfy(validName) else { return nil }
        return "/" + parts.joined(separator: "/")
    }

    static func join(_ parent: String, _ name: String) -> String {
        parent == "/" ? "/" + name : parent + "/" + name
    }
}

enum BrowserOrder: CaseIterable {
    case name, reverseName, largest, smallest, newest, oldest

    var title: String.LocalizationValue {
        switch self {
        case .name: "Name A–Z"
        case .reverseName: "Name Z–A"
        case .largest: "Largest First"
        case .smallest: "Smallest First"
        case .newest: "Newest First"
        case .oldest: "Oldest First"
        }
    }

    func precedes(_ a: EFileItem, _ b: EFileItem) -> Bool {
        if a.isDirectory != b.isDirectory { return a.isDirectory }
        func compare<T: Comparable>(_ l: T?, _ r: T?, descending: Bool) -> Bool? {
            guard let l, let r else { return l == nil && r == nil ? nil : l != nil }
            return l == r ? nil : (descending ? l > r : l < r)
        }
        switch self {
        case .largest, .smallest:
            if let before = compare(a.size, b.size, descending: self == .largest) { return before }
        case .newest, .oldest:
            if let before = compare(a.modified, b.modified, descending: self == .newest) { return before }
        default: break
        }
        return a.name.localizedStandardCompare(b.name) == (self == .reverseName ? .orderedDescending : .orderedAscending)
    }
}

@Observable @MainActor
final class BrowserModel {
    let provider: any EFileBrowserProvider
    var locale = Locale.current
    private(set) var path: String
    private(set) var items: [EFileItem] = []
    private(set) var visible: [EFileItem] = []
    var query = "" {
        didSet {
            if query.count > 200 { query = String(query.prefix(200)) }
            filter()
        }
    }
    var order = BrowserOrder.name { didSet { filter() } }
    var selection = Set<String>()
    var selected: [EFileItem] { visible.filter { selection.contains($0.id) } }
    var error: String?
    var status: String?
    private(set) var loading = false
    private(set) var loaded = false
    private(set) var progress: Double?
    private(set) var request = UUID()
    @ObservationIgnored private var navigation: Task<Void, Never>?
    @ObservationIgnored private var work: Task<Void, Never>?
    private(set) var busy = false

    init(provider: any EFileBrowserProvider, initialPath: String) {
        self.provider = provider
        path = initialPath
    }

    func text(_ key: String.LocalizationValue) -> String { fileBrowserText(key, locale: locale) }

    private func filter() {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines)
        visible = items.filter {
            needle.isEmpty || $0.name.range(of: needle, options: [.caseInsensitive, .diacriticInsensitive]) != nil
        }.sorted(by: order.precedes)
        selection.formIntersection(visible.map(\.id))
    }

    func navigate(_ next: String) {
        guard !busy else { return }
        navigation?.cancel()
        navigation = Task { await load(next) }
    }

    func load(_ next: String) async {
        guard !Task.isCancelled else { return }
        guard let directory = BrowserPath.directory(next) else {
            error = text("Invalid file name or absolute path.")
            return
        }
        let id = UUID()
        request = id
        loading = true
        status = nil
        error = nil
        defer { if request == id { loading = false } }
        do {
            let rows = try await provider.list(directory)
            guard id == request, !Task.isCancelled else { return }
            guard rows.allSatisfy({ BrowserPath.validName($0.name) }), Set(rows.map(\.name)).count == rows.count else {
                error = text("Invalid folder contents.")
                return
            }
            items = rows
            loaded = true
            if path != directory {
                path = directory
                selection = []
                query = ""
            } else { filter() }
        } catch is CancellationError {
            return
        } catch {
            if id == request, !Task.isCancelled { self.error = error.localizedDescription }
        }
    }

    func stop() {
        request = UUID()
        navigation?.cancel()
        loading = false
        work?.cancel()
    }

    func cancel() { work?.cancel() }

    func availability(_ op: EFileOperation, _ targets: [EFileItem]) -> EFileAvailability {
        let actions = provider.capabilities
        guard loaded, actions.supports(op) else { return .hidden }
        switch op {
        case .upload, .createFile, .createFolder: break
        case .download, .delete:
            guard !targets.isEmpty else { return .hidden }
            if op == .download && !actions.downloadFolders && targets.contains(where: \.isDirectory) {
                return .disabled(text("Folder transfers are not supported."))
            }
        default:
            guard targets.count == 1, op != .preview || !targets[0].isDirectory else { return .hidden }
        }
        return provider.availability(op, in: path, selection: targets)
    }

    func authorize(_ op: EFileOperation, _ targets: [EFileItem], resume: (@MainActor () -> Void)? = nil) -> Bool {
        guard !busy, !loading else { return false }
        switch availability(op, targets) {
        case .enabled: return true
        case .hidden: error = text("Action unavailable")
        case .disabled(let reason): error = reason
        case .locked(_, let unlock): unlock()
        case .requiresAuthorization(_, let unlock):
            let id = request, original = selection
            var consumed = false
            unlock { [weak self] in
                guard !consumed else { return }
                consumed = true
                guard let self, let resume, self.request == id, self.selection == original,
                      !self.busy, !self.loading, case .enabled = self.availability(op, targets) else { return }
                resume()
            }
        }
        return false
    }

    // 每个任务绑定原目录和会话。取消只能停止后续项，已提交的更改仍需刷新。
    func run(_ op: EFileOperation, targets: [EFileItem], names: [String],
             perform: @escaping @MainActor (Int, EFileCapabilities, EFileTransferProgress) async throws -> Void) {
        guard !names.isEmpty, authorize(op, targets) else { return }
        let id = request
        busy = true
        status = nil
        error = nil
        work = Task {
            defer { busy = false; progress = nil; work = nil }
            var completed = 0
            var skipped = 0
            var failures: [String] = []
            var denied = false
            for (index, name) in names.enumerated() {
                guard !Task.isCancelled, id == request else { break }
                let actions = provider.capabilities
                guard actions.supports(op), case .enabled = availability(op, targets) else {
                    denied = true
                    break
                }
                let report: EFileTransferProgress = { [self] value in
                    guard self.request == id, value.isFinite else { return }
                    self.progress = (Double(index) + min(max(value, 0), 1)) / Double(names.count)
                }
                report(0)
                status = String(format: text("%lld of %lld"), index + 1, names.count)
                do {
                    try await perform(index, actions, report)
                    completed += 1
                } catch is EFileTransferSkipped {
                    skipped += 1
                } catch is CancellationError {
                    break
                } catch CocoaError.userCancelled {
                    break
                } catch {
                    failures.append(name + " · " + error.localizedDescription)
                }
            }
            guard id == request else { return }
            let remaining = names.count - completed - failures.count - skipped
            provider.didFinish(op, completed: completed, skipped: skipped, failed: failures.count, remaining: remaining)
            if completed > 0 && op != .download && op != .preview {
                await Task { if request == id { await load(path) } }.value
            }
            var notices: [String] = []
            if skipped > 0 { notices.append(String(format: text("%lld skipped"), skipped)) }
            if remaining > 0 {
                notices.append(text(denied ? "Action unavailable" : "Transfer cancelled"))
                notices.append(String(format: text("%lld not completed"), remaining))
            }
            status = notices.isEmpty ? nil : notices.joined(separator: " · ")
            if !failures.isEmpty || denied {
                let summary = String(format: text("%lld completed, %lld failed"), completed, failures.count)
                error = ([summary] + failures + [status, error].compactMap { $0 }).joined(separator: "\n")
            }
        }
    }
}
#endif
