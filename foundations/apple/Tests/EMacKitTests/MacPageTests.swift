#if os(macOS)
import AppKit
import SwiftUI
import XCTest
import EMacKit

@MainActor
final class MacPageTests: XCTestCase {
    func testUnderlineTabsFollowHostSpacing() {
        _ = NSApplication.shared
        func height(_ inset: CGFloat) -> CGFloat {
            var theme = EControlTheme.standard
            theme.spacing.controlGroup = inset
            let tabs = EUnderlineTabs(Text("Mode"), selection: .constant(0)) {
                Text("QR").tag(0)
                Text("Manual").tag(1)
            }.eControlTheme(theme)
            return NSHostingController(rootView: tabs)
                .sizeThatFits(in: CGSize(width: 380, height: 540)).height
        }
        XCTAssertEqual(height(12) - height(8), 8, accuracy: 0.5)
    }

    func testUnderlineTabsFillOnlyInEqualLayout() {
        _ = NSApplication.shared
        func width(_ layout: EUnderlineTabLayout) -> CGFloat {
            let tabs = EUnderlineTabs(Text("Mode"), selection: .constant(0), layout: layout) {
                Text("QR").tag(0)
                Text("Manual").tag(1)
            }
            return NSHostingController(rootView: tabs)
                .sizeThatFits(in: CGSize(width: 380, height: 100)).width
        }
        XCTAssertEqual(width(.equal), 380, accuracy: 1)
        XCTAssertGreaterThan(width(.content), 0)
        XCTAssertLessThan(width(.content), 380)
    }

    func testUnderlineTabsMeasureTallestLabelWithoutFillingSheetHeight() {
        _ = NSApplication.shared
        for layout in [EUnderlineTabLayout.equal, .content] {
            func height(_ label: String) -> CGFloat {
                let tabs = EUnderlineTabs(Text("Mode"), selection: .constant(0), layout: layout) {
                    Text("QR").tag(0)
                    Text(label).tag(1)
                }
                return NSHostingController(rootView: tabs)
                    .sizeThatFits(in: CGSize(width: 380, height: 540)).height
            }
            let mixed = height("Manual\nconnection")
            XCTAssertGreaterThan(mixed, height("Manual"))
            XCTAssertLessThan(mixed, 100)
        }
    }

    func testSearchAbsorbsExtraWidthAndAccessoriesWrapTogether() async {
        _ = NSApplication.shared
        func measure(_ width: CGFloat) -> [CGRect] {
            let page = EManagementPage(title: Text("Apps")) {
                Text("Results")
            } tools: {
                ESearchField("Search", text: .constant("")).background(Probe())
                ESegmented("Filter", selection: .constant(0)) {
                    Text("Third-party").tag(0)
                    Text("System").tag(1)
                    Text("All").tag(2)
                }.background(Probe())
                EButton("Reverse order", systemImage: "arrow-up-down", iconOnly: true) {}.background(Probe())
            }
            let host = NSHostingView(rootView: page.frame(width: width, height: 340))
            host.frame.size = CGSize(width: width, height: 340)
            host.layoutSubtreeIfNeeded()
            func collect(_ view: NSView) -> [CGRect] {
                if view is Marker { return [view.convert(view.bounds, to: host)] }
                return view.subviews.flatMap(collect)
            }
            return collect(host).sorted { abs($0.midY - $1.midY) < 1 ? $0.minX < $1.minX : $0.midY < $1.midY }
        }
        let medium = measure(760), wide = measure(1240), narrow = measure(400)
        for frames in [medium, wide, narrow] {
            XCTAssertEqual(frames.count, 3)
            guard frames.count == 3 else { return }
            XCTAssertEqual(frames[1].midY, frames[2].midY, accuracy: 1)
            XCTAssertLessThan(frames[1].maxX, frames[2].minX)
        }
        XCTAssertEqual(wide[1].width, medium[1].width, accuracy: 1)
        XCTAssertLessThan(wide[1].width, 320)
        XCTAssertEqual(wide[0].width - medium[0].width, 480, accuracy: 1)
        XCTAssertLessThan(narrow[0].maxY, narrow[1].minY)
    }

    func testToolsWrapAndFooterStaysVisible() async {
        _ = NSApplication.shared
        func frames<V: View>(_ view: V, width: CGFloat) -> [CGRect] {
            let host = NSHostingView(rootView: view.frame(width: width, height: 360))
            host.frame.size = CGSize(width: width, height: 360)
            host.layoutSubtreeIfNeeded()
            func collect(_ v: NSView) -> [CGRect] {
                if v is Marker { return [v.convert(v.bounds, to: host)] }
                return v.subviews.flatMap(collect)
            }
            return collect(host)
        }
        let page = EManagementPage(title: Text("Items")) {
            Text("Results")
        } tools: {
            Probe().frame(width: 190, height: 24)
            Probe().frame(width: 160, height: 24)
        }
        let wide = frames(page, width: 640)
        let narrow = frames(page, width: 320)
        XCTAssertEqual(wide.count, 2)
        XCTAssertEqual(narrow.count, 2)
        XCTAssertEqual(Set(wide.map { $0.midY }).count, 1)
        XCTAssertEqual(Set(narrow.map { $0.midY }).count, 2)
        let onlyActions = EManagementPage(title: Text("Tools")) {
            Text("Results")
        } tools: {
            ForEach(0..<4) { _ in Probe().frame(width: 96, height: 28) }
        }
        let wrapped = frames(onlyActions, width: 280)
        XCTAssertEqual(wrapped.count, 4)
        XCTAssertEqual(Set(wrapped.map { $0.midY }).count, 2)
        XCTAssertTrue(wrapped.allSatisfy { $0.minX >= 0 && $0.maxX <= 280 })
        let table = EManagementPage(title: Text("Files"), layout: .fill) {
            Probe().frame(maxWidth: .infinity, maxHeight: .infinity)
        } footer: {
            Probe().frame(width: 100, height: 26)
        }
        let regions = frames(table, width: 540).sorted { $0.minY < $1.minY }
        XCTAssertEqual(regions.count, 2)
        if regions.count == 2 {
            XCTAssertGreaterThan(regions[0].height, 180)
            XCTAssertLessThan(regions[0].maxY, regions[1].minY)
            XCTAssertLessThanOrEqual(regions[1].maxY, 360)
        }
        let compact = EEditorPage(title: Text("Edit"), maxContentWidth: 380) {
            Text("Field")
        } actions: {
            Probe().frame(width: 60, height: 28)
        }
        XCTAssertEqual(frames(compact, width: 800).first?.maxX ?? 0, 590, accuracy: 2)
        let editor = EEditorPage(title: Text("Edit")) {
            Color.clear.frame(height: 1000)
        } actions: { Probe().frame(width: 80, height: 28) }
        let footer = frames(editor, width: 480)
        XCTAssertEqual(footer.count, 1)
        XCTAssertTrue(footer.allSatisfy { $0.minY > 270 && $0.maxY <= 360 })
        let state = EStateView(.empty, title: Text("Empty")) {
            Probe().frame(width: 80, height: 28)
        }.page()
        let action = frames(state, width: 800)
        XCTAssertEqual(action.count, 1)
        XCTAssertTrue(action.allSatisfy { abs($0.midX - 400) < 1 && $0.midY > 180 && $0.midY < 270 }, "\(action)")
        let longState = EStateView(.failure, title: Text("Failed"),
                                   detail: Text(verbatim: String(repeating: "Long description\n", count: 40))) {
            Probe().frame(width: 80, height: 28)
        }.page()
        let last = frames(longState, width: 320)
        XCTAssertEqual(last.count, 1)
        XCTAssertTrue(last.allSatisfy { $0.minY > 360 }, "\(last)")
    }

    private final class Marker: NSView {}
    private struct Probe: NSViewRepresentable {
        func makeNSView(context: Context) -> Marker { Marker() }
        func updateNSView(_ view: Marker, context: Context) {}
    }
}
#endif
