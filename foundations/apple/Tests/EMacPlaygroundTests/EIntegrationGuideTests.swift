#if os(macOS)
import XCTest
@testable import EMacPlayground

final class EIntegrationGuideTests: XCTestCase {
    func testBundledGuidesAndRunnableExamplesMatchTheirSource() throws {
        let guides = try EIntegrationGuide.catalog.get()
        let root = URL(fileURLWithPath: "../../../../", relativeTo: URL(fileURLWithPath: #filePath)).standardizedFileURL
        XCTAssertEqual(Set(guides.map(\.source)).count, guides.count)
        XCTAssertEqual(Set(guides.map(\.file)).count, guides.count)
        for guide in guides {
            let url = try XCTUnwrap(guide.url, guide.source)
            XCTAssertEqual(try String(contentsOf: root.appendingPathComponent(guide.source), encoding: .utf8),
                           guide.text, guide.source)
            XCTAssertTrue(try String(contentsOf: url, encoding: .utf8).contains("charset=\"utf-8\""), guide.source)
        }
        XCTAssertTrue(guides.contains { $0.group == .examples && $0.source.hasSuffix("MacControlsGallery.swift") })
        XCTAssertTrue(guides.contains { $0.group == .examples && $0.source.hasSuffix("project.yml") })
        XCTAssertTrue(guides.contains { $0.group == .guides && $0.matches("EControlTheme") })
        XCTAssertFalse(guides.contains { $0.matches("NoSuchPlaygroundGuideExampleXYZ") })
    }

    func testRelativeGuideLinkTargetsAnOfflineHeading() throws {
        let guides = try EIntegrationGuide.catalog.get()
        let source = try XCTUnwrap(guides.first { $0.source.hasSuffix("/MACOS_DESIGN_SYSTEM.md") }?.url)
        let target = try XCTUnwrap(guides.first { $0.source.hasSuffix("/COMPONENT_SPECIFICATIONS.md") }?.url)
        let html = try String(contentsOf: source, encoding: .utf8)
        let fragment = "liquid-glass-的适用范围"
        let encodedFragment = try XCTUnwrap(fragment.addingPercentEncoding(withAllowedCharacters: .urlFragmentAllowed))
        XCTAssertTrue(html.contains("href=\"\(target.lastPathComponent)#\(encodedFragment)\""))
        XCTAssertTrue(try String(contentsOf: target, encoding: .utf8).contains("id=\"\(fragment)\""))
    }
}
#endif
