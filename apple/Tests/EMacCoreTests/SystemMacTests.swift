#if os(macOS)
import AppKit
import UniformTypeIdentifiers
import XCTest
@testable import EMacCore

@MainActor
final class SystemMacTests: XCTestCase {
    func testFileDialogConfigurationPreservesDirectoryAndFileRestrictions() {
        let folder = EFileDialog.makePanel(selection: .directories, directory: URL(fileURLWithPath: "/tmp"),
                                           message: "Grant access", prompt: "Allow")
        XCTAssertTrue(folder.canChooseDirectories)
        XCTAssertFalse(folder.canChooseFiles)
        XCTAssertFalse(folder.allowsMultipleSelection)
        XCTAssertEqual(folder.prompt, "Allow")
        let files = EFileDialog.makePanel(selection: .files, allowedContentTypes: [.image])
        XCTAssertTrue(files.canChooseFiles)
        XCTAssertFalse(files.canChooseDirectories)
        XCTAssertFalse(files.allowsMultipleSelection)
        XCTAssertEqual(files.allowedContentTypes, [.image])
        XCTAssertEqual(EFileDialog.result(for: .cancel, panel: files), [])
    }

    func testFileDialogMultipleSelectionKeepsFileRestrictionsAndCancelsWithNoURLs() {
        let files = EFileDialog.makePanel(selection: .files, allowedContentTypes: [.image],
                                          allowsMultipleSelection: true)
        XCTAssertTrue(files.canChooseFiles)
        XCTAssertFalse(files.canChooseDirectories)
        XCTAssertTrue(files.allowsMultipleSelection)
        XCTAssertEqual(files.allowedContentTypes, [.image])
        XCTAssertEqual(EFileDialog.result(for: .cancel, panel: files), [])
    }

    func testMixedLocationPanelCanShowHiddenFilesAndTreatPackagesAsDirectories() {
        let panel = EFileDialog.makePanel(selection: .filesAndDirectories, showsHiddenFiles: true,
                                          treatsFilePackagesAsDirectories: true)
        XCTAssertTrue(panel.canChooseFiles)
        XCTAssertTrue(panel.canChooseDirectories)
        XCTAssertTrue(panel.showsHiddenFiles)
        XCTAssertTrue(panel.treatsFilePackagesAsDirectories)
        XCTAssertFalse(panel.allowsMultipleSelection)
    }

    func testSavePanelKeepsSuggestedNameAndType() {
        let panel = EFileDialog.makeSavePanel(suggestedName: "export.zip", allowedContentTypes: [.zip])
        XCTAssertTrue(panel.canCreateDirectories)
        XCTAssertEqual(panel.nameFieldStringValue, "export.zip")
        XCTAssertEqual(panel.allowedContentTypes, [.zip])
    }

    func testCancelledDirectorySelectionDoesNotOpenPanel() async {
        let task = Task { @MainActor in
            await EFileDialog.chooseDirectoryAsync(showsHiddenFiles: true)
        }
        task.cancel()
        let result = await task.value
        XCTAssertNil(result)
    }

    func testPasteboardCopyReplacesPreviousTypes() {
        let board = NSPasteboard.general
        let saved = board.string(forType: .string)
        defer { if let saved { EPasteboard.copy(saved) } }
        board.clearContents()
        board.setData(Data("rich".utf8), forType: .rtf)
        EPasteboard.copy("192.168.1.2")
        XCTAssertEqual(board.string(forType: .string), "192.168.1.2")
        XCTAssertNil(board.data(forType: .rtf), "旧类型不能残留，否则粘贴方可能优先读到旧内容")
    }
}
#endif
