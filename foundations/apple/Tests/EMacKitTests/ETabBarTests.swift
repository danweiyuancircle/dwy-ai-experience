#if os(macOS)
import AppKit
import SwiftUI
import XCTest
@testable import EMacKit

@MainActor
final class ETabBarTests: XCTestCase {
    private struct Tab: Identifiable {
        let id: Int
    }

    func testCloseUsesRightThenLeftAndPreservesBackgroundSelection() {
        var tabs = [0, 1, 2, 3].map(Tab.init)
        var selected: Int? = 1
        let bar = ETabBar(items: Binding(get: { tabs }, set: { tabs = $0 }),
                          selection: Binding(get: { selected }, set: { selected = $0 }),
                          canClose: { $0.id != 0 }, title: { Text(verbatim: String($0.id)) })
        bar.close(0)
        XCTAssertEqual(tabs.count, 4)
        bar.close(1)
        XCTAssertEqual(selected, 2)
        bar.close(3)
        XCTAssertEqual(selected, 2)
        bar.close(2)
        XCTAssertEqual(selected, 0)
        XCTAssertEqual(tabs.map(\.id), [0])
    }

    func testAddCancelReopenAndCloseLast() {
        var tabs: [Tab] = []
        var selected: Int?
        var next: Tab?
        let bar = ETabBar(items: Binding(get: { tabs }, set: { tabs = $0 }),
                          selection: Binding(get: { selected }, set: { selected = $0 }),
                          onAdd: { next }, title: { _ in Text("Example") })
        bar.add()
        XCTAssertTrue(tabs.isEmpty)
        next = Tab(id: 7)
        bar.add()
        bar.add()
        XCTAssertEqual(tabs.count, 1)
        XCTAssertEqual(selected, 7)
        bar.close(7)
        XCTAssertNil(selected)
        XCTAssertTrue(tabs.isEmpty)
    }
}
#endif
