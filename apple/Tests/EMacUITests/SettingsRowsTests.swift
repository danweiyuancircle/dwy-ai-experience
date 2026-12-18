#if os(macOS)
import AppKit
import EMacUI
import SwiftUI
import XCTest
@testable import EMacUI

@MainActor
final class BusinessSettingsRowsTests: XCTestCase {
    // 原生 GroupBox 需要 AppKit 宿主，ImageRenderer 无法绘制它。
    private func renderGroup<V: View>(_ view: V) throws -> NSBitmapImageRep {
        let host = NSHostingView(rootView: view)
        let window = NSWindow(contentRect: CGRect(origin: .zero, size: host.fittingSize),
                              styleMask: [.borderless], backing: .buffered, defer: false)
        window.appearance = NSAppearance(named: .aqua)
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        window.display()
        let bitmap = try XCTUnwrap(host.bitmapImageRepForCachingDisplay(in: host.bounds))
        host.cacheDisplay(in: host.bounds, to: bitmap)
        return bitmap
    }

    func testGeneralSettingsRenderThreeLeadingIcons() throws {
        // 留空标题，避免缺失图标时左移的文字被误识别为图标。
        var theme = EControlTheme.standard
        theme.colors.secondaryText = Color(red: 1, green: 0, blue: 1)
        let settings = EBusinessGeneralSettings(
            languages: [AppLanguage.system], language: .constant(.system),
            appearance: .constant(.system), textSize: .constant(.standard),
            languageTitle: Text(""), appearanceTitle: Text(""),
            languageName: { _ in Text("System") }, appearanceName: { _ in Text("System") },
            sizeTitle: Text("")
        ).frame(width: 480).environment(\.colorScheme, .light).eControlTheme(theme)
        let bitmap = try renderGroup(settings)
        let scale = CGFloat(bitmap.pixelsWide) / 480
        let left = Int(theme.spacing.group * scale)
        let rowHeight = bitmap.pixelsHigh / 3
        for row in 0..<3 {
            let center = rowHeight * row + rowHeight / 2
            let hasIcon = (left..<(left + Int((theme.spacing.group + theme.iconGlyph) * scale))).contains { x in
                (center - 8...center + 8).contains { y in
                    guard let color = bitmap.colorAt(x: x, y: y)?.usingColorSpace(.sRGB) else { return false }
                    return min(color.redComponent, color.blueComponent) - color.greenComponent > 0.45
                }
            }
            XCTAssertTrue(hasIcon, "Missing icon in row \(row)")
        }
    }

    func testNavigationAlignsIconsAndKeepsChevronBesideWrappedText() throws {
        func ink<V: View>(_ view: V, in range: Range<Int>) throws -> Range<Int> {
            let image = try XCTUnwrap(ImageRenderer(content: view.frame(width: 320)).cgImage)
            let bitmap = NSBitmapImageRep(cgImage: image)
            let columns = range.filter { x in
                (0..<image.height).contains { y in
                    (bitmap.colorAt(x: x, y: y)?.alphaComponent ?? 0) > 0.1
                }
            }
            return try XCTUnwrap(columns.first)..<(XCTUnwrap(columns.last) + 1)
        }
        let value = ESettingsRow(Text("Version"), systemImage: "star.fill", value: Text("1"))
        let action = ESettingsRow(Text("Rate"), systemImage: "star.fill", action: {})
        let wrapped = ESettingsRow(Text("Upgrade"), systemImage: "star.fill",
                                   detail: Text(String(repeating: "Long description ", count: 5)), action: {})
        XCTAssertEqual(try ink(value, in: 0..<20), try ink(action, in: 0..<20))
        let calendar = ESettingsRow(Text("Version"), systemImage: "calendar", action: {})
        XCTAssertEqual(try ink(value, in: 20..<100), try ink(calendar, in: 20..<100))
        let plain = ESettingsRow(Text("Version"), value: Text("1"))
        let rating = ESettingsRow(Text("Rate"), systemImage: "star.bubble.fill", action: {})
        XCTAssertEqual(try ink(plain, in: 0..<20).lowerBound, try ink(rating, in: 0..<20).lowerBound, accuracy: 2)
        XCTAssertEqual(try ink(action, in: 304..<320), try ink(wrapped, in: 304..<320))
    }

    func testAdjacentRowsReceiveClicksInsideTheirVerticalInsets() async throws {
        var hits = [Int]()
        let host = NSHostingView(rootView: EBusinessSettingsGroup {
            ESettingsRow(Text("Help"), action: { hits.append(1) })
            ESettingsRow(Text("Privacy"), action: { hits.append(2) })
        }.frame(width: 320))
        let window = NSWindow(contentRect: CGRect(origin: .zero, size: host.fittingSize),
                              styleMask: [.titled], backing: .buffered, defer: false)
        window.contentView = host
        window.setFrameOrigin(NSPoint(x: -10000, y: -10000))
        window.makeKeyAndOrderFront(nil)
        defer { window.orderOut(nil) }
        host.layoutSubtreeIfNeeded()
        await Task.yield()
        for offset: CGFloat in [-22, -4, 4, 22] {
            let point = host.convert(CGPoint(x: 160, y: host.bounds.midY + offset), to: nil)
            for type: NSEvent.EventType in [.leftMouseDown, .leftMouseUp] {
                let event = try XCTUnwrap(NSEvent.mouseEvent(with: type, location: point, modifierFlags: [],
                    timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                    context: nil, eventNumber: 0, clickCount: 1, pressure: 1))
                window.sendEvent(event)
                await Task.yield()
            }
        }
        XCTAssertEqual(hits, [1, 1, 2, 2])
    }

    func testGroupHighlightCoversTheFullRowBetweenDividers() throws {
        let group = EBusinessSettingsGroup {
            ESettingsRow(Text("Privacy"), systemImage: "hand.raised.fill", action: {}).eActionSelected(true)
        }
        .frame(width: 320)
        .environment(\.colorScheme, .light)
        .environment(\.eControlTheme, EControlTheme(accent: .blue))
        let bitmap = try renderGroup(group)
        let scale = CGFloat(bitmap.pixelsWide) / 320
        let highlighted = try (0..<bitmap.pixelsHigh).filter { y in
            let color = try XCTUnwrap(bitmap.colorAt(x: bitmap.pixelsWide / 2, y: y)?.usingColorSpace(.sRGB))
            return color.blueComponent - color.redComponent > 0.08
        }
        let theme = EControlTheme.standard
        XCTAssertEqual(CGFloat(highlighted.count) / scale, theme.fieldHeight + 2 * theme.spacing.formRow, accuracy: 1)
    }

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
