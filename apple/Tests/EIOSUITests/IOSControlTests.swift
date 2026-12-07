#if os(iOS)
import XCTest
import SwiftUI
import UIKit
@testable import EIOSUI

@MainActor
final class IOSControlTests: XCTestCase {
    func testProgressRejectsNonFiniteAndOutOfRangeValues() {
        for value in [Double.nan, .infinity, -.infinity, -0.01, 1.01] {
            XCTAssertThrowsError(try EProgressValue(fraction: value)) { error in
                XCTAssertEqual(error as? EProgressValue.ValidationError, .invalidFraction)
            }
        }
    }

    func testProgressPreservesValidBoundaryValues() throws {
        for value in [0.0, 0.25, 1.0] {
            XCTAssertEqual(try EProgressValue(fraction: value).fraction, value)
        }
    }

    func testStandardGeometryUsesPhysicalPixelAndAdaptiveInsets() {
        let theme = EControlTheme.standard
        XCTAssertEqual(theme.hairline(displayScale: 3), 1 / 3, accuracy: 0.0001)
        XCTAssertEqual(theme.spacing.pageInset(horizontalSizeClass: .compact), 16)
        XCTAssertEqual(theme.spacing.pageInset(horizontalSizeClass: .regular), 24)
        XCTAssertEqual(theme.size.iconHit, 44)
        XCTAssertEqual(theme.size.field, 44)
    }

    func testBrandOverrideCannotChangeDangerAndBodyRoles() {
        let standard = EControlTheme.standard
        let custom = EControlTheme(accent: EAccentColors(
            light: .purple, onLight: .white, dark: .cyan, onDark: .black,
            highContrastLight: .black, onHighContrastLight: .white,
            highContrastDark: .white, onHighContrastDark: .black
        ))
        XCTAssertEqual(standard.colors.danger, custom.colors.danger)
        XCTAssertEqual(standard.colors.primary, custom.colors.primary)
        XCTAssertEqual(custom.accentPair(scheme: .dark, contrast: .increased).accent, .white)
        XCTAssertEqual(custom.accentPair(scheme: .light, contrast: .standard).accent, .purple)
    }

    func testMenuItemUsesDangerBeforeWarningAndInheritsTintByDefault() {
        let theme = EControlTheme.standard
        let danger = EMenuItem(Text("Delete"), systemImage: "trash", role: .destructive, tone: .warning) {}
        let warning = EMenuItem(Text("Warn"), systemImage: "exclamationmark.triangle", tone: .warning) {}
        let ordinary = EMenuItem(Text("Edit"), systemImage: "pencil") {}

        XCTAssertEqual(danger.tint(in: theme), theme.colors.danger)
        XCTAssertEqual(warning.tint(in: theme), theme.colors.warning)
        XCTAssertNil(ordinary.tint(in: theme))
    }

    func testSwipeActionUsesDangerBeforeWarningAndKeepsDefaultAppearanceForOrdinaryActions() {
        let theme = EControlTheme.standard
        let danger = ESwipeAction(role: .destructive, tone: .warning, action: {}) { Text("Delete") }
        let warning = ESwipeAction(tone: .warning, action: {}) { Text("Warn") }
        let ordinary = ESwipeAction(action: {}) { Text("Edit") }

        XCTAssertEqual(danger.tint(in: theme), theme.colors.danger)
        XCTAssertEqual(warning.tint(in: theme), theme.colors.warning)
        XCTAssertNil(ordinary.tint(in: theme))
    }

    func testKeyboardRequestRequiresKeyWindowAndDismissesOnlyItsInput() throws {
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let previous = scene.windows.first { $0.isKeyWindow }
        let window = UIWindow(windowScene: scene)
        let controller = UIViewController()
        let field = UITextField(frame: CGRect(x: 0, y: 100, width: 180, height: 44))
        XCTAssertFalse(EKeyboard.request(for: field))

        window.rootViewController = controller
        controller.view.addSubview(field)
        window.makeKeyAndVisible()
        defer {
            window.isHidden = true
            previous?.makeKey()
        }
        XCTAssertTrue(EKeyboard.request(for: field))
        XCTAssertTrue(EKeyboard.request(for: field))
        XCTAssertFalse(EKeyboard.dismiss(for: UITextField()))
        XCTAssertTrue(field.isFirstResponder)
        XCTAssertTrue(EKeyboard.dismiss(for: field))
        XCTAssertFalse(field.isFirstResponder)
    }

    func testMixedActionsFollowThemeHeightAndKeepMinimumTouchSize() {
        func measure<V: View>(_ view: V, theme: EControlTheme) -> CGSize {
            UIHostingController(rootView: view.eControlTheme(theme))
                .sizeThatFits(in: CGSize(width: 320, height: 200))
        }
        func sizes(_ theme: EControlTheme) -> [CGSize] {
            [
                measure(EIconAction("Add", systemImage: "plus") {}, theme: theme),
                measure(EMenu("Options", systemImage: "ellipsis") { Button("Reset") {} }, theme: theme),
                measure(EButton("Save", systemImage: "checkmark") {}, theme: theme)
            ]
        }
        let standard = sizes(.standard)
        var custom = EControlTheme.standard
        custom.size.action = 60
        let large = sizes(custom)
        for index in standard.indices {
            XCTAssertEqual(standard[index].height, standard[0].height, accuracy: 1)
            XCTAssertEqual(large[index].height - standard[index].height, 16, accuracy: 1)
        }
        custom.size.action = 24
        custom.size.iconHit = 24
        for size in sizes(custom) {
            XCTAssertGreaterThanOrEqual(size.height, 44)
            XCTAssertGreaterThanOrEqual(size.width, 44)
        }
    }

    func testCustomMenuLeavesTriggerHeightToHost() {
        func measure(_ theme: EControlTheme) -> CGSize {
            let menu = EMenu { Button("Open", action: {}) } label: { Text("Options") }
            return UIHostingController(rootView: menu.eControlTheme(theme))
                .sizeThatFits(in: CGSize(width: 320, height: 200))
        }

        var larger = EControlTheme.standard
        larger.size.action = 64
        XCTAssertEqual(measure(.standard).height, measure(larger).height, accuracy: 1)
    }

    func testFloatingActionsKeepMinimumTouchTargets() {
        let group = EActionGroup {
            EIconAction("Settings", systemImage: "gearshape") {}
            EButton("Save", emphasis: .primary) {}
        }
        .eControlPlacement(.floating)
        let size = UIHostingController(rootView: group)
            .sizeThatFits(in: CGSize(width: 320, height: 200))
        XCTAssertGreaterThanOrEqual(size.height, 88)
        XCTAssertGreaterThanOrEqual(size.width, 44)
    }

    func testSymbolsShareSquareSlotsAndButtonGeometry() throws {
        let proposal = CGSize(width: 320, height: 200)
        let theme = EControlTheme.standard
        var firstButton: CGSize?
        for symbol in ["pencil", "trash", "info.circle", "plus", "xmark"] {
            let icon = EIcon(systemName: symbol).eControlTheme(theme).dynamicTypeSize(.large)
            let slot = UIHostingController(rootView: icon).sizeThatFits(in: proposal)
            XCTAssertEqual(slot.width, theme.size.iconGlyph, accuracy: 0.5, symbol)
            XCTAssertEqual(slot.height, slot.width, accuracy: 0.5, symbol)
            let renderer = ImageRenderer(content: icon.padding(4))
            renderer.scale = 2
            let image = try XCTUnwrap(renderer.cgImage)
            let mask = try XCTUnwrap(CGContext(data: nil, width: image.width, height: image.height,
                                               bitsPerComponent: 8, bytesPerRow: image.width * 4,
                                               space: CGColorSpaceCreateDeviceRGB(),
                                               bitmapInfo: CGBitmapInfo.byteOrder32Big.rawValue | CGImageAlphaInfo.premultipliedLast.rawValue))
            mask.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
            let alpha = try XCTUnwrap(mask.data).assumingMemoryBound(to: UInt8.self)
            var ink = CGRect.null
            for y in 0..<image.height {
                for x in 0..<image.width where alpha[y * mask.bytesPerRow + 4 * x + 3] > 32 {
                    ink = ink.union(CGRect(x: x, y: y, width: 1, height: 1))
                }
            }
            XCTAssertFalse(ink.isNull, symbol)
            XCTAssertEqual(max(ink.width, ink.height) / renderer.scale, slot.width, accuracy: 1, symbol)
            let button = EIconAction("Action", systemImage: symbol) {}.eControlTheme(theme)
            let size = UIHostingController(rootView: button).sizeThatFits(in: proposal)
            if let firstButton { XCTAssertEqual(size, firstButton, symbol) }
            else { firstButton = size }
        }
    }

    func testSystemIconFollowsThemeAndDynamicType() {
        func height(_ theme: EControlTheme, _ typeSize: DynamicTypeSize) -> CGFloat {
            let icon = EIcon(systemName: "circle.fill").eControlTheme(theme).dynamicTypeSize(typeSize)
            return UIHostingController(rootView: icon).sizeThatFits(in: CGSize(width: 200, height: 200)).height
        }
        var custom = EControlTheme.standard
        custom.size.iconGlyph *= 1.5
        XCTAssertGreaterThan(height(custom, .large), height(.standard, .large))
        XCTAssertGreaterThan(height(custom, .accessibility3), height(custom, .large))
    }

    func testTouchTokensKeepClearButtonFieldsAndRowsUsable() {
        var theme = EControlTheme.standard
        theme.size.iconHit = 12
        theme.size.action = 24
        theme.size.field = 20
        theme.size.search = 16
        theme.size.row = 8
        theme.size.toolbarAction = 22
        XCTAssertEqual([theme.size.iconHit, theme.size.action, theme.size.field, theme.size.search,
                        theme.size.row, theme.size.toolbarAction], Array(repeating: 44, count: 6))
        let field = ESearchField(Text("Search"), text: .constant("query"), clearLabel: Text("Clear"))
        XCTAssertGreaterThanOrEqual(UIHostingController(rootView: field.eControlTheme(theme))
            .sizeThatFits(in: CGSize(width: 180, height: 200)).height, 44)
    }

    func testBusySystemImageButtonKeepsItsSize() {
        func measure(isBusy: Bool) -> CGSize {
            let button = EButton("Refresh", systemImage: "arrow.clockwise", isBusy: isBusy) {}
            return UIHostingController(rootView: button)
                .sizeThatFits(in: CGSize(width: 320, height: 200))
        }

        let idle = measure(isBusy: false)
        let busy = measure(isBusy: true)
        XCTAssertEqual(busy.width, idle.width, accuracy: 0.5)
        XCTAssertEqual(busy.height, idle.height, accuracy: 0.5)
    }

    func testAsyncActionsCompileBesideSyncOverloads() {
        // 同名重载不能让既有同步调用产生歧义，异步闭包也不需要显式标注。
        _ = EButton("Save") {}
        _ = EButton("Refresh") { await Task.yield() }
        _ = EButton("Refresh", systemImage: "arrow.clockwise") { await Task.yield() }
        _ = EButton(emphasis: .primary, action: { await Task.yield() }) { Text("Sync") }
        _ = EIconAction("Refresh", systemImage: "arrow.clockwise") {}
        _ = EIconAction("Refresh", systemImage: "arrow.clockwise") { await Task.yield() }
        _ = EIconAction(accessibilityLabel: Text("Refresh"), action: { await Task.yield() }) {
            Image(systemName: "arrow.clockwise")
        }
    }

    func testPasteboardCopyAndSystemActionsBuild() {
        // 读取 string 会触发系统“允许粘贴”提示；只用不弹窗的 hasStrings 确认写入。
        EPasteboard.copy("192.168.1.2")
        XCTAssertTrue(UIPasteboard.general.hasStrings)

        let file = ESharedFile(fileName: "logs.txt") { Data("log".utf8) }
        let size = CGSize(width: 320, height: 200)
        XCTAssertGreaterThan(UIHostingController(rootView: EShareButton("Share", url: URL(string: "https://example.com")!))
            .sizeThatFits(in: size).height, 0)
        XCTAssertGreaterThan(UIHostingController(rootView: EShareButton("Share logs", file: file, emphasis: .primary))
            .sizeThatFits(in: size).height, 0)
        XCTAssertGreaterThan(UIHostingController(rootView: ECopyAction("value", title: "Copy", confirmation: "Copied"))
            .sizeThatFits(in: size).height, 0)
    }

    func testBusyIconPreservesGeometry() {
        func size<V: View>(_ view: V) -> CGSize {
            UIHostingController(rootView: view)
                .sizeThatFits(in: CGSize(width: 320, height: 200))
        }
        let normal = EIconAction("Add", systemImage: "plus") {}
        let busy = EIconAction("Add", systemImage: "plus", isBusy: true) {}
        XCTAssertEqual(size(normal), size(busy))
    }

    func testRepeatedMessagesHaveDistinctIdentityAndVerbatimIsPreserved() {
        let first = ENotice(verbatim: "  user.key \n")
        let second = ENotice(verbatim: "  user.key \n")
        XCTAssertNotEqual(first.id, second.id)
        XCTAssertEqual(first.announcement(locale: Locale(identifier: "en")), "  user.key \n")
        XCTAssertFalse(first.isTransient)
    }

    func testAnnouncementUsesHostLocaleAndOriginalResourceBundle() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".bundle")
        defer { try? FileManager.default.removeItem(at: url) }
        for (language, format) in [("en", "%lld items"), ("zh-Hans", "%lld 个项目")] {
            let directory = url.appendingPathComponent(language + ".lproj")
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            try "\"item_count %lld\" = \"\(format)\";".write(
                to: directory.appendingPathComponent("Localizable.strings"), atomically: true, encoding: .utf8
            )
        }
        let count = 3
        let resource = LocalizedStringResource("item_count \(count)", bundle: .atURL(url))
        let notice = ENotice(resource)
        XCTAssertEqual(notice.announcement(locale: Locale(identifier: "en")), "3 items")
        XCTAssertEqual(notice.announcement(locale: Locale(identifier: "zh-Hans")), "3 个项目")
    }

    func testPersistentReplacementSurvivesOldTimer() async throws {
        let center = ENoticeCenter(dismissAfter: .milliseconds(10))
        center.show(.transientSuccess("Saved"))
        let replacement = ENotice(verbatim: "Read this failure", tone: .error)
        center.show(replacement)
        try await Task.sleep(for: .milliseconds(40))
        XCTAssertEqual(center.notice?.id, replacement.id)
    }

    func testTransientSuccessDismissesAndExplicitCancellationRetainsMessage() async throws {
        let center = ENoticeCenter(dismissAfter: .milliseconds(10))
        center.show(.transientSuccess("Saved"))
        try await Task.sleep(for: .milliseconds(40))
        XCTAssertNil(center.notice)
        let retained = ENotice.transientSuccess("Saved again")
        center.show(retained)
        center.cancelPendingDismissal()
        try await Task.sleep(for: .milliseconds(40))
        XCTAssertEqual(center.notice?.id, retained.id)
        center.dismiss()
        XCTAssertNil(center.notice)
    }

    func testVoiceOverKeepsTransientMessageUntilDismissed() async throws {
        let center = ENoticeCenter(dismissAfter: .milliseconds(10))
        center.updateAccessibility(voiceOverEnabled: true)
        let notice = ENotice.transientSuccess("Saved")
        center.show(notice)
        try await Task.sleep(for: .milliseconds(40))
        XCTAssertEqual(center.notice?.id, notice.id)
        center.updateAccessibility(voiceOverEnabled: false)
        try await Task.sleep(for: .milliseconds(40))
        XCTAssertNil(center.notice)
    }

    func testInteractionPausesTimerAndReplacementRemainsPaused() async throws {
        let center = ENoticeCenter(dismissAfter: .milliseconds(10))
        center.show(.transientSuccess("Saved"))
        center.updateInteraction(active: true)
        let replacement = ENotice.transientSuccess("Saved again")
        center.show(replacement)
        try await Task.sleep(for: .milliseconds(40))
        XCTAssertEqual(center.notice?.id, replacement.id)
        center.updateInteraction(active: false)
        try await Task.sleep(for: .milliseconds(40))
        XCTAssertNil(center.notice)
    }

    func testTransientVerbatimPreservesToneSymbolAndRestartsForIdenticalText() async throws {
        let center = ENoticeCenter(dismissAfter: .milliseconds(80))
        let first = ENotice.transient(verbatim: "  copied.key  ", tone: .neutral, systemImage: "arrow.down.to.line")
        XCTAssertEqual(first.announcement(locale: Locale(identifier: "zh-Hans")), "  copied.key  ")
        XCTAssertEqual(first.tone, .neutral)
        XCTAssertEqual(first.systemImage, "arrow.down.to.line")
        center.show(first)
        try await Task.sleep(for: .milliseconds(50))
        let second = ENotice.transient(verbatim: "  copied.key  ")
        center.show(second)
        XCTAssertNotEqual(first.id, second.id)
        try await Task.sleep(for: .milliseconds(50))
        XCTAssertEqual(center.notice?.id, second.id)
        try await Task.sleep(for: .milliseconds(80))
        XCTAssertNil(center.notice)
    }

    func testFeedbackIsCompactAndGrowsWithoutClippingForAccessibility() {
        let toast = EToast(Text(verbatim: "已复制"))
        let toastSize = UIHostingController(rootView: toast).sizeThatFits(in: CGSize(width: 343, height: 500))
        XCTAssertLessThan(toastSize.width, 180)
        XCTAssertLessThan(toastSize.height, 60)

        let notice = EInlineNotice(tone: .error) { Text("连接已断开") } actions: {
            HStack(spacing: 0) {
                Button {} label: { Text("重连").frame(minWidth: 44, minHeight: 44) }
                EIconAction(accessibilityLabel: Text("关闭"), action: {}) { Image(systemName: "xmark") }
            }
        }
        let normal = UIHostingController(rootView: notice).sizeThatFits(in: CGSize(width: 343, height: 500))
        let accessible = UIHostingController(rootView: notice.environment(\.dynamicTypeSize, .accessibility3))
            .sizeThatFits(in: CGSize(width: 343, height: 1000))
        XCTAssertLessThanOrEqual(normal.width, 343)
        XCTAssertLessThan(normal.height, 65)
        XCTAssertLessThanOrEqual(accessible.width, 343)
        XCTAssertGreaterThan(accessible.height, normal.height)

        let long = EInlineNotice(tone: .error) {
            Text(verbatim: String(repeating: "Die Verbindung zum Gerät wurde unterbrochen. ", count: 5))
        } actions: {
            Button {} label: { Text("Erneut verbinden").frame(minWidth: 44, minHeight: 44) }
        }
        for width: CGFloat in [288, 343] {
            let size = UIHostingController(rootView: long).sizeThatFits(in: CGSize(width: width, height: 2000))
            XCTAssertLessThanOrEqual(size.width, width)
            XCTAssertGreaterThan(size.height, normal.height)
        }
    }

    func testNoticeCenterDoesNotRetainItselfThroughTimer() {
        weak var reference: ENoticeCenter?
        autoreleasepool {
            let center = ENoticeCenter()
            reference = center
            center.show(.transientSuccess("Saved"))
        }
        XCTAssertNil(reference)
    }

    func testLongFormFitsRequiredWidthsAndGrowsForAccessibility() {
        for width in [375.0, 393.0, 430.0] {
            let normal = measuredForm(width: width, typeSize: .large)
            let accessible = measuredForm(width: width, typeSize: .accessibility3)
            XCTAssertLessThanOrEqual(normal.width, width + 1)
            XCTAssertLessThanOrEqual(accessible.width, width + 1)
            XCTAssertGreaterThan(accessible.height, normal.height)
        }
    }

    func testVerticalTextFieldGrowsForMultilineContent() {
        let value = Binding.constant("First line\nSecond line\nThird line")
        let proposal = CGSize(width: 220, height: 500)
        let single = UIHostingController(rootView: ETextField(Text("Command"), text: value))
            .sizeThatFits(in: proposal)
        let multiple = UIHostingController(rootView: ETextField(Text("Command"), text: value, axis: .vertical)
            .lineLimit(1...4))
            .sizeThatFits(in: proposal)
        XCTAssertGreaterThan(multiple.height, single.height)
    }

    private func measuredForm(width: CGFloat, typeSize: DynamicTypeSize) -> CGSize {
        let view = VStack {
            EField(error: Text("A long validation error remains readable and does not discard the current value.")) {
                Text("A long field title that must remain readable")
            } content: {
                ETextField(Text("Title"), text: .constant("  original text  "), isInvalid: true)
            }
            ESettingsRow(detail: Text("A long explanation that grows with the preferred text size")) {
                Text("Preference")
            } content: {
                ESwitch(isOn: .constant(true)) { Text("Enabled") }
            }
        }
        .environment(\.dynamicTypeSize, typeSize)
        let host = UIHostingController(rootView: view)
        return host.sizeThatFits(in: CGSize(width: width, height: .greatestFiniteMagnitude))
    }
}

#endif
