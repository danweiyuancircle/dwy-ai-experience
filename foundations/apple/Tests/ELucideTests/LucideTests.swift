import XCTest
import SwiftUI
import ELucide

final class LucideTests: XCTestCase {
    @MainActor
    func testTemplateAssets() throws {
        for name in ["check", "folder", "trash", "circle-question-mark"] {
            #if os(macOS)
            let image = try XCTUnwrap(NSImage.lucideIfAvailable(name), name)
            XCTAssertTrue(image.isTemplate, name)
            #elseif os(iOS)
            let image = UIImage.lucide(name)
            XCTAssertEqual(image.renderingMode, .alwaysTemplate)
            #endif
            XCTAssertEqual(image.size, CGSize(width: 16, height: 16))
        }
        #if os(macOS)
        XCTAssertNil(NSImage.lucideIfAvailable("nonexistent-icon"))
        #endif
    }
}
