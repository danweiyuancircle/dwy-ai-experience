#if os(macOS)
import AppKit
import SwiftUI
import XCTest
@testable import EMacKit

@MainActor
final class FileBrowserTableTests: XCTestCase {
    private let folder = EFileItem(name: "Pictures", isDirectory: true)
    private let photo = EFileItem(name: "a.jpg", isDirectory: false, size: 2048)
    private let locale = Locale(identifier: "en")

    func testSelectionLimitPreservesSelectedItemsAndCapsRange() {
        let files = (0..<120).map { EFileItem(name: String($0), isDirectory: false) }
        let value = FileBrowserTable(items: files, selection: .constant(["111"]), open: { _ in },
                                     menu: { _ in NSMenu() }, upload: nil, promise: { _ in nil }, limit: 100)
        let table = FileBrowserTable.Table(value, locale: locale)
        let result = table.tableView(table, selectionIndexesForProposedSelection: IndexSet(0..<120))
        XCTAssertEqual(result.count, 100)
        XCTAssertTrue(result.contains(111))
    }

    func testRefreshRestoresByNameAndReturnOpensCurrentSelection() throws {
        var selected: Set<String> = [photo.id]
        var opened: EFileItem?
        func browser(_ items: [EFileItem]) -> FileBrowserTable {
            FileBrowserTable(items: items, selection: Binding(get: { selected }, set: { selected = $0 }),
                             open: { opened = $0 }, menu: { _ in NSMenu() }, upload: nil, promise: { _ in nil })
        }
        let table = FileBrowserTable.Table(browser([folder, photo]), locale: locale)
        XCTAssertEqual(table.selectedRow, 1)
        table.update(browser([photo, folder]), locale: locale)
        XCTAssertEqual(table.selectedRow, 0)
        XCTAssertEqual(selected, [photo.id])
        table.selectRowIndexes(IndexSet(integer: 1), byExtendingSelection: false)
        XCTAssertEqual(selected, [folder.id])
        let event = try XCTUnwrap(NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [],
            timestamp: 0, windowNumber: 0, context: nil, characters: "\r", charactersIgnoringModifiers: "\r",
            isARepeat: false, keyCode: 36))
        table.keyDown(with: event)
        XCTAssertEqual(opened, folder)
    }

    func testMenuTargetsOnlyEffectiveRowsAndRefreshKeepsScrollPosition() throws {
        let files = (0..<30).map { EFileItem(name: "\($0).txt", isDirectory: false) }
        var selection: Set<String> = [files[0].id, files[1].id]
        var targets = [EFileItem]()
        func browser(_ items: [EFileItem]) -> FileBrowserTable {
            FileBrowserTable(items: items, selection: Binding(get: { selection }, set: { selection = $0 }),
                open: { _ in }, menu: { targets = $0; return NSMenu() }, upload: nil, promise: { _ in nil })
        }
        let table = FileBrowserTable.Table(browser(files), locale: locale)
        let scroll = NSScrollView(frame: NSRect(x: 0, y: 0, width: 640, height: 300))
        let window = NSWindow(contentRect: scroll.frame, styleMask: .borderless, backing: .buffered, defer: false)
        window.contentView = scroll
        scroll.documentView = table
        scroll.layoutSubtreeIfNeeded()
        func rightClick(_ row: Int) throws {
            let frame = table.rect(ofRow: row)
            let point = table.convert(NSPoint(x: frame.midX, y: frame.midY), to: nil)
            let event = try XCTUnwrap(NSEvent.mouseEvent(with: .rightMouseDown, location: point,
                modifierFlags: [], timestamp: 0, windowNumber: window.windowNumber, context: nil,
                eventNumber: 1, clickCount: 1, pressure: 1))
            _ = table.menu(for: event)
        }
        try rightClick(1)
        XCTAssertEqual(targets, Array(files.prefix(2)))
        try rightClick(2)
        XCTAssertEqual(targets, [files[2]])
        table.scrollRowToVisible(18)
        let offset = table.visibleRect.minY
        XCTAssertGreaterThan(offset, 0)
        table.update(browser(files + [folder]), locale: locale)
        XCTAssertEqual(table.visibleRect.minY, offset, accuracy: 1)
    }

    func testDeniedDragDoesNotUnlockOncePerRow() {
        var attempts = [[EFileItem]]()
        let value = FileBrowserTable(items: [folder, photo], selection: .constant([folder.id, photo.id]),
            open: { _ in }, menu: { _ in NSMenu() }, upload: nil, promise: { attempts.append($0); return nil })
        let table = FileBrowserTable.Table(value, locale: locale)
        XCTAssertNil(table.tableView(table, pasteboardWriterForRow: 0))
        XCTAssertNil(table.tableView(table, pasteboardWriterForRow: 1))
        XCTAssertEqual(attempts, [[folder, photo]])
    }

    func testPromiseSurvivesSourceReleaseAndReportsCancellation() async throws {
        let target = FileManager.default.temporaryDirectory.appendingPathComponent("a 2.jpg")
        let value = FileBrowserTable(items: [photo], selection: .constant([photo.id]),
            open: { _ in }, menu: { _ in NSMenu() }, upload: nil, promise: { items in
                { item, url in
                    XCTAssertEqual(items, [item])
                    XCTAssertEqual(url, target)
                    throw CancellationError()
                }
            })
        let provider = try { () -> NSFilePromiseProvider in
            let table = FileBrowserTable.Table(value, locale: locale)
            return try XCTUnwrap(table.tableView(table, pasteboardWriterForRow: 0) as? NSFilePromiseProvider)
        }()
        let writer = try XCTUnwrap(provider.delegate)
        XCTAssertEqual(writer.filePromiseProvider(provider, fileNameForType: provider.fileType), photo.name)
        let cancelled: Bool = await withCheckedContinuation { continuation in
            writer.filePromiseProvider(provider, writePromiseTo: target) { error in
                continuation.resume(returning: error is CancellationError)
            }
        }
        XCTAssertTrue(cancelled)
    }
}
#endif
