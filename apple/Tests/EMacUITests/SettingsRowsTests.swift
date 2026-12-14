#if os(macOS)
import AppKit
import EMacUI
import SwiftUI
import XCTest
@testable import EMacUI

@MainActor
final class BusinessSettingsRowsTests: XCTestCase {
    private func fittingSize<V: View>(_ view: V, width: CGFloat = 480) -> CGSize {
        _ = NSApplication.shared
        return NSHostingView(rootView: view.frame(width: width)).fittingSize
    }

    func testRowsFillTheProposedWidthAndKeepAReadableHeight() {
        var isOn = true
        let binding = Binding(get: { isOn }, set: { isOn = $0 })
        let rows: [AnyView] = [
            AnyView(ESettingsRow(Text(verbatim: "Version"), systemImage: "info.circle", value: Text(verbatim: "1.0"))),
            AnyView(ESettingsRow(Text(verbatim: "Debug"), systemImage: "ladybug",
                                       detail: Text(verbatim: "Show extra diagnostics"), isOn: binding)),
            AnyView(ESettingsRow(Text(verbatim: "Feedback"), systemImage: "envelope",
                                    detail: Text(verbatim: "Email, Discord"), action: {})),
            AnyView(ESettingsRow(Text(verbatim: "Language"), systemImage: "globe") {
                Text(verbatim: "English")
            }),
        ]
        for row in rows {
            let size = fittingSize(row)
            XCTAssertEqual(size.width, 480, accuracy: 1)
            XCTAssertGreaterThanOrEqual(size.height, 28)
            XCTAssertLessThan(size.height, 80)
        }
    }

    func testOrdinarySettingsRowsCanOmitTheirLeadingIcon() {
        let rows = EBusinessSettingsGroup {
            ESettingsRow(Text("Version"), value: Text("1.0"))
            ESettingsRow(Text("Enabled"), isOn: .constant(true))
            ESettingsRow(Text("Language")) { Text("English") }
            ESettingsRow(Text("Help"), action: {})
        }
        XCTAssertGreaterThan(fittingSize(rows).height, 4 * 20)
    }

    func testGroupSeparatesRowsWithAnInsetDividerButNotAroundThem() {
        let one = EBusinessSettingsGroup {
            ESettingsRow(Text(verbatim: "A"), systemImage: "info.circle", value: Text(verbatim: "1"))
        }
        let three = EBusinessSettingsGroup {
            ESettingsRow(Text(verbatim: "A"), systemImage: "info.circle", value: Text(verbatim: "1"))
            ESettingsRow(Text(verbatim: "B"), systemImage: "info.circle", value: Text(verbatim: "2"))
            ESettingsRow(Text(verbatim: "C"), systemImage: "info.circle", value: Text(verbatim: "3"))
        }
        let singleHeight = fittingSize(one).height
        let tripleHeight = fittingSize(three).height
        // 三行比单行高出至少两行高度，说明每行都被渲染；分隔线只在行间出现。
        XCTAssertGreaterThan(tripleHeight, singleHeight + 2 * 28)
        XCTAssertLessThan(tripleHeight, 3 * singleHeight)
    }

    func testGroupHidesConditionalRowsWithoutLeavingDividers() {
        let show = false
        let group = EBusinessSettingsGroup {
            ESettingsRow(Text(verbatim: "A"), systemImage: "info.circle", value: Text(verbatim: "1"))
            if show {
                ESettingsRow(Text(verbatim: "B"), systemImage: "info.circle", value: Text(verbatim: "2"))
            }
        }
        let single = EBusinessSettingsGroup {
            ESettingsRow(Text(verbatim: "A"), systemImage: "info.circle", value: Text(verbatim: "1"))
        }
        XCTAssertEqual(fittingSize(group).height, fittingSize(single).height, accuracy: 1)
    }
}
#endif
