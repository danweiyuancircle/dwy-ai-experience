#if os(macOS)
import Foundation
import XCTest
import SwiftUI
@testable import ESharedKit
@testable import EMacKit

final class SupportTests: XCTestCase {
    @MainActor
    func testFeedbackSettingsShowOneRowOnlyWhenConfigured() throws {
        let contacts: [EFeedbackContact] = [
            .email("help@example.com"), .discord(try XCTUnwrap(URL(string: "https://discord.gg/example"))),
            .qqGroup("123456789"), .wechat("AppSupport"),
            EFeedbackContact(id: "chat", title: Text("Chat"), action: .copy("123"), image: Image("Chat"))
        ]
        let privacy = EBusinessSettingsAction(Text("Privacy")) { XCTFail("Unexpected navigation") }
        func height(_ contacts: [EFeedbackContact]) -> CGFloat {
            NSHostingView(rootView: EBusinessHelpSettings(contacts: contacts, privacy: privacy)
                .frame(width: 480)).fittingSize.height
        }
        let single = height([contacts[0]])
        XCTAssertGreaterThan(single, height([]))
        XCTAssertEqual(height([.email("")]), height([]), accuracy: 1)
        XCTAssertEqual(height(contacts), single, accuracy: 1)
        let center = EHelpCenter(title: Text("Help"), contacts: contacts)
        XCTAssertGreaterThan(NSHostingView(rootView: center.frame(width: 480)).fittingSize.height, 0)
    }

    @MainActor
    func testAboutHeaderAndDiagnosticSettingsRow() {
        let about = NSHostingView(rootView: EBusinessAboutSettings().frame(width: 480))
        XCTAssertGreaterThan(about.fittingSize.height, 100)
        let row = EFileActions.logs(appName: "Example", settingsTitle: Text("Diagnostics"), detail: Text("Share logs"))
        let host = NSHostingView(rootView: row.frame(width: 480))
        let titleOnly = EFileActions.logs(appName: "Example", settingsTitle: Text("Diagnostics"))
        let singleLine = NSHostingView(rootView: titleOnly.frame(width: 480))
        XCTAssertGreaterThan(host.fittingSize.height, singleLine.fittingSize.height)
    }

    func testConcurrentExportsKeepTheirNamesAndSeparateData() throws {
        let first = try EPreparedExportFile.prepare(.data(Data([1])), fileName: "report.txt")
        defer { first.cleanUp() }
        let second = try EPreparedExportFile.prepare(.data(Data([2])), fileName: "report.txt")
        defer { second.cleanUp() }
        XCTAssertEqual(first.url.lastPathComponent, second.url.lastPathComponent)
        XCTAssertNotEqual(first.url, second.url)
        XCTAssertEqual(try Data(contentsOf: first.url), Data([1]))
        first.cleanUp()
        XCTAssertFalse(FileManager.default.fileExists(atPath: first.url.path))
        XCTAssertEqual(try Data(contentsOf: second.url), Data([2]))
    }

    func testHelpDocumentAllowsOnlyWebURLs() throws {
        let web = try XCTUnwrap(URL(string: "https://example.com/help"))
        let email = try XCTUnwrap(URL(string: "mailto:help@example.com"))
        let script = try XCTUnwrap(URL(string: "javascript:example()"))
        XCTAssertTrue(SupportLink.canOpenDocument(web))
        XCTAssertFalse(SupportLink.canOpenDocument(email))
        XCTAssertFalse(SupportLink.canOpenDocument(script))
        XCTAssertFalse(SupportLink.canOpenDocument(URL(fileURLWithPath: "/example")))
    }

    func testExportRejectsNamesThatCanEscapeItsTemporaryDirectory() {
        for name in ["", "..", "../image.png", "/image.png", "my:photo.png"] {
            XCTAssertThrowsError(try EPreparedExportFile.prepare(.data(Data()), fileName: name))
        }
    }

    func testLogExportRequiresAnApplicationLogDirectory() {
        XCTAssertThrowsError(try EPreparedExportFile.exportLogs(appName: "BusinessKitMacTests")) { error in
            guard let failure = error as? SupportFileError, case .noLogs = failure else {
                return XCTFail("Expected app log initialization error, got \(error)")
            }
        }
    }

    func testDiagnosticShareIncludesOnlyProjectLogsAndEnvironment() throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let logs = root.appendingPathComponent("input")
        try fm.createDirectory(at: logs, withIntermediateDirectories: true)
        defer { EAppLog.resetForTesting(); try? fm.removeItem(at: root) }
        XCTAssertTrue(EAppLog.bootstrap(config: LogConfig(subsystem: "test.share", directoryURL: logs,
                                                          fileName: "custom.log", alsoLogToConsole: false)))
        XCTAssertThrowsError(try EPreparedExportFile.exportLogs(appName: "Project"))
        let excluded = ["other.log", "custom.log.0", "custom.log.01", "custom.log.6"]
        for name in excluded {
            try Data("other".utf8).write(to: logs.appendingPathComponent(name))
        }
        try Data("previous".utf8).write(to: logs.appendingPathComponent("custom.log.1"))
        try fm.createSymbolicLink(at: logs.appendingPathComponent("custom.log.2"),
                                  withDestinationURL: logs.appendingPathComponent("other.log"))
        EAppLog.info("diagnostic-test-entry")
        let file = try EPreparedExportFile.exportLogs(appName: "Project")
        defer { file.cleanUp() }
        XCTAssertTrue(file.url.lastPathComponent.hasPrefix("Project-"))
        let output = root.appendingPathComponent("result")
        let unzip = Process()
        unzip.executableURL = URL(fileURLWithPath: "/usr/bin/ditto")
        unzip.arguments = ["-x", "-k", file.url.path, output.path]
        try unzip.run()
        unzip.waitUntilExit()
        XCTAssertEqual(unzip.terminationStatus, 0)
        let files = try fm.subpathsOfDirectory(atPath: output.path).map { output.appendingPathComponent($0) }
        func entry(_ name: String) throws -> URL {
            try XCTUnwrap(files.first { $0.lastPathComponent == name })
        }
        let data = try Data(contentsOf: entry("diagnostics.json"))
        let info = try JSONDecoder().decode([String: String].self, from: data)
        XCTAssertEqual(info["appName"], "Project")
        XCTAssertEqual(info["systemVersion"], ProcessInfo.processInfo.operatingSystemVersionString)
        for key in ["hardwareModel", "chip", "memoryBytes"] {
            XCTAssertFalse(try XCTUnwrap(info[key]).isEmpty)
        }
        XCTAssertTrue(try String(contentsOf: entry("custom.log"), encoding: .utf8).contains("diagnostic-test-entry"))
        XCTAssertEqual(try String(contentsOf: entry("custom.log.1"), encoding: .utf8), "previous")
        XCTAssertFalse(files.contains { excluded.contains($0.lastPathComponent) || $0.lastPathComponent == "custom.log.2" })
        XCTAssertFalse(fm.fileExists(atPath: logs.appendingPathComponent("diagnostics.json").path))
        file.cleanUp()
        XCTAssertFalse(fm.fileExists(atPath: file.url.path))
    }

    func testGeneratedAndBorrowedFileLifetimesAreSeparate() throws {
        let data = Data([1, 2, 3])
        let generated = try EPreparedExportFile.prepare(.data(data), fileName: "preview.png")
        defer { generated.cleanUp() }
        let destination = try EPreparedExportFile.prepare(.data(Data([4])), fileName: "old.png")
        defer { destination.cleanUp() }

        let borrowed = try EPreparedExportFile.prepare(.file(generated.url), fileName: "new.png")
        try borrowed.save(to: destination.url)
        borrowed.cleanUp()
        XCTAssertEqual(try Data(contentsOf: generated.url), data)
        XCTAssertEqual(try Data(contentsOf: destination.url), data)

        generated.cleanUp()
        XCTAssertFalse(FileManager.default.fileExists(atPath: generated.url.path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: destination.url.path))
    }
}
#endif
