import XCTest
@testable import ESharedCore

final class AppLogTests: XCTestCase {
    private var tempDir: URL!

    func testRotatingTextFileKeepsRawLinesSeparateFromAppLog() throws {
        let url = tempDir.appendingPathComponent("raw.log")
        let file = try ERotatingTextFile(url: url, maxFileBytes: 8, maxArchivedFiles: 1)
        file.append("0123456789")
        file.append("新")
        XCTAssertEqual(try String(contentsOf: url.appendingPathExtension("1"), encoding: .utf8), "0123456789\r\n")
        XCTAssertEqual(try String(contentsOf: url, encoding: .utf8), "新\r\n")
        XCTAssertNil(EAppLog.currentConfig)
    }

    override func setUpWithError() throws {
        try super.setUpWithError()
        EAppLog.resetForTesting()
        tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("LogKitTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        EAppLog.resetForTesting()
        try? FileManager.default.removeItem(at: tempDir)
        tempDir = nil
        try super.tearDownWithError()
    }

    private func makeConfig(minimumLevel: AppLogLevel = .debug) -> LogConfig {
        LogConfig(
            subsystem: "com.dwy.apple-app-kit.tests",
            minimumLevel: minimumLevel,
            directoryURL: tempDir,
            fileName: "app.log",
            alsoLogToConsole: false
        )
    }

    func testBootstrapOnce() {
        XCTAssertTrue(EAppLog.bootstrap(config: makeConfig()))
        XCTAssertFalse(EAppLog.bootstrap(config: makeConfig(minimumLevel: .error)))
        XCTAssertEqual(EAppLog.currentConfig?.minimumLevel, .debug)
    }

    func testWritesToFile() throws {
        XCTAssertTrue(EAppLog.bootstrap(config: makeConfig()))
        EAppLog.info("hello-logkit-write")
        EAppLog.flushForTesting()
        let text = try String(
            contentsOf: tempDir.appendingPathComponent("app.log"),
            encoding: .utf8
        )
        XCTAssertTrue(text.contains("hello-logkit-write"))
        XCTAssertTrue(text.contains("INFO"))
    }

    func testLevelFilterSkipsLower() throws {
        XCTAssertTrue(EAppLog.bootstrap(config: makeConfig(minimumLevel: .error)))
        EAppLog.info("should-not-appear")
        EAppLog.error("must-appear")
        EAppLog.flushForTesting()
        let text = try String(
            contentsOf: tempDir.appendingPathComponent("app.log"),
            encoding: .utf8
        )
        XCTAssertFalse(text.contains("should-not-appear"))
        XCTAssertTrue(text.contains("must-appear"))
    }

    func testExportZipIncludesLogFile() throws {
        XCTAssertTrue(EAppLog.bootstrap(config: makeConfig()))
        EAppLog.info("export-me-\(UUID().uuidString)")
        EAppLog.flush()
        let zipURL = try ELogExport.exportZip(fileName: ELogExport.makeFileName(prefix: "LogKitTest"))
        defer { try? FileManager.default.removeItem(at: zipURL) }
        XCTAssertTrue(FileManager.default.fileExists(atPath: zipURL.path))
        XCTAssertTrue(zipURL.pathExtension == "zip")
        let attrs = try FileManager.default.attributesOfItem(atPath: zipURL.path)
        let size = attrs[.size] as? NSNumber
        XCTAssertNotNil(size)
        XCTAssertGreaterThan(size?.intValue ?? 0, 0)
    }

    func testMakeFileNameContainsPrefixAndDigits() {
        let name = ELogExport.makeFileName(prefix: "MyApp", date: Date(timeIntervalSince1970: 1_700_000_000))
        XCTAssertTrue(name.hasPrefix("MyApp-"))
        XCTAssertEqual(name.count, "MyApp-".count + 14)
    }
}
