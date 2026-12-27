#if os(iOS)
import SwiftUI
import UIKit
import XCTest
@testable import EIosKit

@MainActor
final class IOSSegmentedTests: XCTestCase {
    func testSliderMirrorsWithLayoutDirection() throws {
        func render(_ selection: Int, _ direction: LayoutDirection) throws -> Data {
            let view = ESegmented("Direction", selection: .constant(selection)) {
                Color.clear.frame(height: 12).tag(0)
                Color.clear.frame(height: 12).tag(1)
            }.frame(width: 360).environment(\.layoutDirection, direction)
            return try XCTUnwrap(ImageRenderer(content: view).uiImage?.pngData())
        }
        let left = try render(0, .leftToRight)
        let right = try render(1, .leftToRight)
        XCTAssertNotEqual(left, right)
        XCTAssertEqual(left, try render(1, .rightToLeft))
        XCTAssertEqual(right, try render(0, .rightToLeft))
    }

    func testSegmentedRetainsTouchHeightAndUsesTheme() throws {
        func render(height: CGFloat, selection: Int) throws -> UIImage {
            var theme = EControlTheme.standard
            theme.size.action = height
            let view = ESegmented("Modes", selection: .constant(selection)) {
                ForEach(0..<3, id: \.self) { index in
                    Text("Mode \(index)").tag(index).eSegmentDisabled(index == 1)
                }
            }.frame(width: 360).eControlTheme(theme)
            return try XCTUnwrap(ImageRenderer(content: view).uiImage)
        }
        let first = try render(height: 32, selection: 0)
        XCTAssertEqual(first.size.height, 44, accuracy: 0.5)
        XCTAssertEqual(try render(height: 56, selection: 2).size.height, 56, accuracy: 0.5)
        XCTAssertNotEqual(first.pngData(), try render(height: 32, selection: 2).pngData())
    }
}
#endif
