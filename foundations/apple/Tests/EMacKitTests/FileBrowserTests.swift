#if os(macOS)
import XCTest
import SwiftUI
@testable import EMacKit

@MainActor
final class FileBrowserTests: XCTestCase {
    private final class Provider: EFileBrowserProvider {
        var capabilities = EFileCapabilities()
        var policy: EFileAvailability = .enabled
        var result: [Int]?
        func didFinish(_ operation: EFileOperation, completed: Int, skipped: Int, failed: Int, remaining: Int) {
            result = [completed, skipped, failed, remaining]
        }
        func availability(_ operation: EFileOperation, in directory: String, selection: [EFileItem]) -> EFileAvailability { policy }
        var load: (String) async throws -> [EFileItem] = { _ in [] }
        func list(_ directory: String) async throws -> [EFileItem] { try await load(directory) }
    }

    func testOperationsAndInvalidTargets() async {
        let provider = Provider()
        var calls: [String] = []
        provider.capabilities.createFile = { calls.append($0) }
        provider.capabilities.createFolder = { calls.append($0) }
        provider.capabilities.rename = { calls.append($0 + "→" + $1) }
        provider.capabilities.move = provider.capabilities.rename
        provider.capabilities.copy = provider.capabilities.rename
        let model = BrowserModel(provider: provider, initialPath: "/test")
        let item = EFileItem(name: "old", isDirectory: false)
        provider.load = { _ in [item] }
        await model.load("/test")
        model.submit(.createFile, targets: [], input: "old")
        model.submit(.createFolder, targets: [], input: "../escape")
        XCTAssertFalse(model.busy)
        XCTAssertTrue(calls.isEmpty)
        for (op, value) in [(EFileOperation.createFile, "file"), (.createFolder, "dir"),
                            (.rename, "new"), (.move, "/dir/new"), (.copy, "/dir/copy")] {
            model.submit(op, targets: op.usesSelection ? [item] : [], input: value)
            while model.busy { await Task.yield() }
        }
        XCTAssertEqual(calls, ["/test/file", "/test/dir", "/test/old→/test/new", "/test/old→/dir/new", "/test/old→/dir/copy"])
    }

    func testBatchChecksPermissionsAgainAndRefreshesPartialSuccess() async {
        let provider = Provider()
        var loads = 0
        var deleted: [String] = []
        let items = ["a", "b", "c"].map { EFileItem(name: $0, isDirectory: false) }
        provider.load = { _ in loads += 1; return items }
        let model = BrowserModel(provider: provider, initialPath: "/")
        await model.load("/")
        guard case .hidden = model.availability(.delete, items) else { return XCTFail() }
        provider.capabilities.delete = { path in
            deleted.append(path)
            provider.policy = .disabled("Permission revoked")
        }
        var unlocked = false
        provider.policy = .locked("Pro") { unlocked = true }
        model.deleteConfirmed(items)
        XCTAssertTrue(unlocked)
        XCTAssertFalse(model.busy)
        provider.policy = .enabled
        model.deleteConfirmed(items)
        while model.busy { await Task.yield() }
        XCTAssertEqual(deleted, ["/a"])
        XCTAssertEqual(loads, 2)
        XCTAssertNotNil(model.error)
    }

    func testTransfersUseExactDestinationsAndRevalidateDelayedPromises() async throws {
        let provider = Provider()
        let file = EFileItem(name: "a", isDirectory: false)
        let model = BrowserModel(provider: provider, initialPath: "/demo")
        let directory = FileManager.default.temporaryDirectory.appending(component: UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: directory) }
        let source = directory.appending(component: "a")
        let data = Data("sample".utf8)
        try data.write(to: source)
        var uploaded: Data?
        provider.capabilities.upload = { url, path, progress in
            XCTAssertEqual(path, "/demo/a")
            uploaded = try Data(contentsOf: url)
            progress(1)
        }
        provider.capabilities.download = { path, url, progress in
            XCTAssertEqual(path, "/demo/a")
            try XCTUnwrap(uploaded).write(to: url, options: .withoutOverwriting)
            progress(1)
        }
        await model.load("/demo")
        if case .disabled = model.availability(.download, [file, EFileItem(name: "dir", isDirectory: true)]) {}
        else { XCTFail("mixed selection must not drop directories") }
        model.upload([source])
        while model.busy { await Task.yield() }
        let result = directory.appending(component: "saved")
        model.download([file], to: result, directory: false)
        while model.busy { await Task.yield() }
        XCTAssertEqual(try Data(contentsOf: result), data)
        let promise = try XCTUnwrap(model.promise([file]))
        provider.policy = .hidden
        do { try await promise(file, result); XCTFail() }
        catch CocoaError.fileWriteNoPermission {}
    }

    func testNativeBrowserRetainsVisibleRowsAndShowsDownload() async throws {
        let provider = Provider()
        provider.capabilities.download = { _, _, _ in }
        provider.load = { _ in
            ["项目资料", "旅行照片", "会议记录", "使用说明.txt", "会议纪要.txt", "旅行清单.csv"].map {
                EFileItem(name: $0, isDirectory: !$0.contains("."), size: 128, modified: Date())
            }
        }
        let view = EFileBrowser(provider: provider, initialPath: "/Download")
            .environment(\.locale, Locale(identifier: "zh-Hans"))
            .background(Color(nsColor: .textBackgroundColor))
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 920, height: 480),
                              styleMask: [.titled, .resizable], backing: .buffered, defer: false)
        let host = NSHostingView(rootView: view)
        window.contentView = host
        window.orderBack(nil)
        defer { window.orderOut(nil); window.contentView = nil }
        func table(in view: NSView) -> NSTableView? {
            if let table = view as? NSTableView { return table }
            for child in view.subviews { if let table = table(in: child) { return table } }
            return nil
        }
        for _ in 0..<50 where table(in: host)?.numberOfRows != 6 {
            try await Task.sleep(for: .milliseconds(20))
        }
        let browser = try XCTUnwrap(table(in: host))
        XCTAssertEqual(browser.numberOfRows, 6)
        browser.selectRowIndexes(IndexSet(integer: 4), byExtendingSelection: false)
        try await Task.sleep(for: .milliseconds(100))
        XCTAssertEqual(browser.selectedRow, 4)
        XCTAssertEqual(browser.tableColumns.first?.title, "名称")
        guard let output = ProcessInfo.processInfo.environment["FILE_BROWSER_SNAPSHOTS"] else { return }
        for width in [920, 600] {
            window.setContentSize(.init(width: width, height: 480))
            host.layoutSubtreeIfNeeded()
            try await Task.sleep(for: .milliseconds(120))
            let bitmap = try XCTUnwrap(host.bitmapImageRepForCachingDisplay(in: host.bounds))
            host.cacheDisplay(in: host.bounds, to: bitmap)
            let base = URL(fileURLWithPath: output, isDirectory: true)
            try XCTUnwrap(bitmap.representation(using: .png, properties: [:])).write(to: base.appending(path: "browser-\(width).png"))
        }
    }

    func testPanelCancellationStopsBatchAndRefreshesSuccessfulItems() async {
        let provider = Provider()
        let model = BrowserModel(provider: provider, initialPath: "/")
        let files = ["a", "b", "c"].map { EFileItem(name: $0, isDirectory: false) }
        var calls: [String] = []
        provider.load = { _ in calls.isEmpty ? files : Array(files.dropFirst()) }
        provider.capabilities.delete = { target in
            calls.append(target)
            if target == "/b" { throw CocoaError(.userCancelled) }
        }
        await model.load("/")
        model.deleteConfirmed(files)
        while model.busy { await Task.yield() }
        XCTAssertEqual(calls, ["/a", "/b"])
        XCTAssertEqual(model.visible.map(\.name), ["b", "c"])
        XCTAssertNil(model.error)
        XCTAssertTrue(model.status?.contains("2") == true)
    }

    func testNamesAndAbsolutePaths() {
        for invalid in ["", ".", "..", "x/y", "a\nb", "a\0b"] {
            XCTAssertFalse(BrowserPath.validName(invalid))
        }
        XCTAssertEqual(BrowserPath.join("/", "A B"), "/A B")
        XCTAssertEqual(BrowserPath.directory("//a///b/"), "/a/b")
        for invalid in ["a/b", "/a/../b", "/a/.", "/a\nb"] {
            XCTAssertNil(BrowserPath.directory(invalid))
        }
    }

    func testAuthorizationResumesOnlyOnceForTheCapturedSelection() async {
        let provider = Provider()
        provider.capabilities.download = { _, _, _ in }
        let model = BrowserModel(provider: provider, initialPath: "/")
        let file = EFileItem(name: "test", isDirectory: false)
        provider.load = { _ in [file] }
        await model.load("/")
        model.selection = [file.id]
        var grant: (@MainActor () -> Void)?
        var requests = 0
        provider.policy = .requiresAuthorization("Pro") { grant = $0 }
        XCTAssertFalse(model.authorize(.download, [file]) { requests += 1 })
        model.selection.removeAll()
        provider.policy = .enabled
        grant?()
        XCTAssertEqual(requests, 0)
        provider.policy = .requiresAuthorization("Pro") { grant = $0 }
        XCTAssertFalse(model.authorize(.download, [file]) { requests += 1 })
        provider.policy = .enabled
        grant?()
        grant?()
        XCTAssertEqual(requests, 1)
    }

    func testSkippedFileIsDistinctFromCancellationAndFinderDelivery() async throws {
        let provider = Provider()
        let model = BrowserModel(provider: provider, initialPath: "/")
        let items = ["a", "b"].map { EFileItem(name: $0, isDirectory: false) }
        provider.load = { _ in items }
        var promises: [String] = []
        provider.capabilities.promiseDownload = { path, _, _ in promises.append(path) }
        provider.capabilities.download = { path, _, _ in
            if path == "/a" { throw EFileTransferSkipped() }
        }
        await model.load("/")
        let destination = FileManager.default.temporaryDirectory
        model.download(items, to: destination, directory: true)
        while model.busy { await Task.yield() }
        XCTAssertEqual(provider.result, [1, 1, 0, 0])
        let promise = try XCTUnwrap(model.promise(items))
        try await promise(items[0], destination.appending(component: "a"))
        XCTAssertEqual(promises, ["/a"])
    }

    func testSearchTrimsWhitespaceIgnoresAccentsAndLimitsPastes() async {
        let provider = Provider()
        let longName = String(repeating: "z", count: 200)
        provider.load = { _ in [EFileItem(name: "Café", isDirectory: false), EFileItem(name: longName, isDirectory: false)] }
        let model = BrowserModel(provider: provider, initialPath: "/")
        await model.load("/")
        model.query = "  CAFE\n"
        XCTAssertEqual(model.visible.map(\.name), ["Café"])
        model.query = "  "
        XCTAssertEqual(model.visible.count, 2)
        model.query = longName + "x"
        XCTAssertEqual(model.query, longName)
        XCTAssertEqual(model.visible.map(\.name), [longName])
    }

    func testFilteringAndRefreshingCannotLeaveAnInvisibleTarget() async {
        let provider = Provider()
        let a = EFileItem(name: "A", isDirectory: false, size: 5000000000)
        let b = EFileItem(name: "b", isDirectory: false)
        let folder = EFileItem(name: "Z", isDirectory: true)
        provider.load = { _ in [b, folder, a] }
        let model = BrowserModel(provider: provider, initialPath: "/")
        await model.load("/")
        model.order = .largest
        XCTAssertEqual(model.visible.map(\.name), ["Z", "A", "b"])
        model.selection = ["A", "b"]
        model.query = "a"
        XCTAssertEqual(model.selection, ["A"])
        provider.load = { _ in [b] }
        await model.load("/")
        XCTAssertTrue(model.selection.isEmpty)
        XCTAssertTrue(model.visible.isEmpty)
    }

    func testOnlyNewestSuccessfulNavigationCanCommit() async {
        let provider = Provider()
        let model = BrowserModel(provider: provider, initialPath: "/")
        var resume: CheckedContinuation<Void, Never>?
        provider.load = { directory in
            if directory == "/old" { await withCheckedContinuation { resume = $0 } }
            if directory == "/denied" { throw CocoaError(.fileReadNoPermission) }
            return [EFileItem(name: String(directory.dropFirst()), isDirectory: false)]
        }
        let task = Task { await model.load("/old") }
        while resume == nil { await Task.yield() }
        await model.load("/new")
        resume?.resume()
        await task.value
        await model.load("/denied")
        XCTAssertEqual(model.path, "/new")
        XCTAssertEqual(model.visible.first?.name, "new")
        XCTAssertNotNil(model.error)
    }
}
#endif
