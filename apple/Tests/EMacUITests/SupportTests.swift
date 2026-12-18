#if os(macOS)
import Foundation
import XCTest
import SwiftUI
@testable import EMacUI

final class SupportTests: XCTestCase {
    @MainActor
    func testFeedbackContactUsesHostImage() {
        let contact = EFeedbackContact(id: "chat", title: Text("Chat"), action: .copy("123"), image: Image("Chat"))
        XCTAssertNotNil(contact.image)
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

    func testHelpDocumentAndContactUseSeparateURLPolicies() throws {
        let web = try XCTUnwrap(URL(string: "https://example.com/help"))
        let email = try XCTUnwrap(URL(string: "mailto:help@example.com"))
        let script = try XCTUnwrap(URL(string: "javascript:example()"))
        XCTAssertTrue(SupportLink.canOpenDocument(web))
        XCTAssertTrue(SupportLink.canOpen(email))
        XCTAssertFalse(SupportLink.canOpenDocument(email))
        XCTAssertFalse(SupportLink.canOpen(script))
        XCTAssertFalse(SupportLink.canOpenDocument(URL(fileURLWithPath: "/example")))
    }

    func testExportRejectsNamesThatCanEscapeItsTemporaryDirectory() {
        for name in ["", "..", "../image.png", "/image.png", "my:photo.png"] {
            XCTAssertThrowsError(try EPreparedExportFile.prepare(.data(Data()), fileName: name))
        }
    }

    func testLogExportRequiresAnApplicationLogDirectory() {
        XCTAssertThrowsError(try EPreparedExportFile.exportLogs(fileNamePrefix: "BusinessKitMacTests")) { error in
            guard let failure = error as? SupportFileError, case .noLogs = failure else {
                return XCTFail("Expected app log initialization error, got \(error)")
            }
        }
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
