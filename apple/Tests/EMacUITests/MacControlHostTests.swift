#if os(macOS)
import AppKit
import SwiftUI
import XCTest
import EMacUI

@MainActor
final class MacControlHostTests: XCTestCase {
    func testAppKitMenuCopiesInheritedItemsAndPreservesNativeAction() {
        let original = NSMenu()
        let action = #selector(NSView.removeFromSuperview)
        original.addItem(withTitle: "Inherited", action: nil, keyEquivalent: "")
        let target = NSView()

        let menu = EAppKitMenu.make([
            .init("Remove", action: action, keyEquivalent: "k", systemImage: "xmark")
        ], target: target, appendingTo: original)

        XCTAssertEqual(original.items.map(\.title), ["Inherited"])
        XCTAssertEqual(menu.items.count, 3)
        XCTAssertEqual(menu.items.first?.title, "Inherited")
        XCTAssertEqual(menu.items.dropFirst().first?.isSeparatorItem, true)
        XCTAssertEqual(menu.items.last?.title, "Remove")
        XCTAssertEqual(menu.items.last?.action, action)
        XCTAssertEqual(menu.items.last?.keyEquivalent, "k")
        XCTAssertTrue(menu.items.last?.target as? NSView === target)
        XCTAssertNotNil(menu.items.last?.image)
    }

    func testContentActionsFollowNativeControlSizeAndGroupSpacing() throws {
        _ = NSApplication.shared
        func render(_ theme: EControlTheme, scheme: ColorScheme = .light, size: ControlSize = .regular) throws -> [CGRect] {
            let row = EActionGroup {
                EIconAction("Record", systemImage: "record.circle") {}
                EMenu("Options", systemImage: "slider.horizontal.3") { Button("Option") {} }
                EMenu(Text("Screenshot"), systemImage: "camera", primaryAction: {}) { Button("Copy frame") {} }
                EButton("Stop", systemImage: "stop.fill") {}
            }
            .eControlTheme(theme)
            .controlSize(size)
            .environment(\.controlActiveState, .active)
            .environment(\.colorScheme, scheme)
            .fixedSize()
            .padding(10)
            .background(scheme == .dark ? Color.black : Color.white)
            let host = NSHostingView(rootView: row)
            let window = NSWindow(contentRect: NSRect(origin: .zero, size: host.fittingSize),
                                  styleMask: [.borderless], backing: .buffered, defer: false)
            window.appearance = NSAppearance(named: scheme == .dark ? .darkAqua : .aqua)
            window.contentView = host
            window.displayIfNeeded()
            host.layoutSubtreeIfNeeded()
            let rep = try XCTUnwrap(host.bitmapImageRepForCachingDisplay(in: host.bounds))
            host.cacheDisplay(in: host.bounds, to: rep)
            let scale = CGFloat(rep.pixelsWide) / host.bounds.width
            var bounds: [CGRect] = []
            var current = CGRect.null
            for x in 0..<rep.pixelsWide {
                let ys = (0..<rep.pixelsHigh).filter { y in
                    guard let color = rep.colorAt(x: x, y: y)?.usingColorSpace(.sRGB) else { return false }
                    let differsFromBackground = scheme == .dark
                        ? max(color.redComponent, color.greenComponent, color.blueComponent) > 0.015
                        : min(color.redComponent, color.greenComponent, color.blueComponent) < 0.985
                    return color.alphaComponent > 0.95 && differsFromBackground
                }
                if let first = ys.first, let last = ys.last {
                    current = current.union(CGRect(x: CGFloat(x) / scale, y: CGFloat(first) / scale,
                                                   width: 1 / scale, height: CGFloat(last - first + 1) / scale))
                } else if !current.isNull {
                    bounds.append(current)
                    current = .null
                }
            }
            for menu in bounds.dropFirst().prefix(2) {
                let pixels = (Int(menu.minX * scale)..<Int(menu.maxX * scale)).flatMap { x in
                    (0..<rep.pixelsHigh).compactMap { rep.colorAt(x: x, y: $0)?.usingColorSpace(.sRGB) }
                }
                let tintedPixels = pixels.filter { color in
                    let range = max(color.redComponent, color.greenComponent, color.blueComponent)
                        - min(color.redComponent, color.greenComponent, color.blueComponent)
                    return color.alphaComponent > 0.95 && range > 0.12
                }
                XCTAssertTrue(tintedPixels.isEmpty, "Ordinary menu triggers should not inherit the theme tint")
            }
            return bounds
        }
        var large = EControlTheme.standard
        large.actionControlSize = .large
        large.spacing.controlGroup = 16
        let standardSurfaces = try render(.standard)
        let largeSurfaces = try render(large)
        let smallSurfaces = try render(.standard, size: .small)
        var dark = EControlTheme.standard
        dark.accent = .pink
        for surfaces in [smallSurfaces, standardSurfaces, largeSurfaces, try render(dark, scheme: .dark)] {
            guard surfaces.count == 4 else { return XCTFail("Expected four distinct native action surfaces") }
            let menu = try XCTUnwrap(surfaces.dropFirst().first)
            XCTAssertEqual(menu.height, surfaces[2].height, accuracy: 1)
            // 菜单宽度随标签变化，不再强制统一底板宽度。
            XCTAssertGreaterThan(menu.width, 24)
            for rect in surfaces {
                XCTAssertEqual(rect.midY, menu.midY, accuracy: 1)
            }
        }
        // 透明按钮的着色像素只覆盖字形；独立测量宿主布局以验证完整按钮尺寸。
        XCTAssertEqual(standardSurfaces[0].height, EControlTheme.standard.iconGlyph, accuracy: 1)
        let icon = NSHostingView(rootView: EIconAction("Record", systemImage: "record.circle") {}.fixedSize())
        XCTAssertEqual(icon.fittingSize.height, EControlTheme.standard.iconSide, accuracy: 1)
        XCTAssertEqual(icon.fittingSize.width, EControlTheme.standard.iconSide, accuracy: 1)
        XCTAssertEqual(largeSurfaces[0].height, standardSurfaces[0].height, accuracy: 1)
        for (standard, large) in zip(standardSurfaces.dropFirst(), largeSurfaces.dropFirst()) {
            XCTAssertGreaterThan(large.height, standard.height)
        }
        XCTAssertGreaterThan(largeSurfaces[2].minX - largeSurfaces[1].maxX,
                             standardSurfaces[2].minX - standardSurfaces[1].maxX)
    }

    func testBusySystemImageButtonKeepsItsIntrinsicSize() {
        let refresh = LocalizedStringResource("Refresh")
        let idle = measure(EButton(refresh, systemImage: "arrow.clockwise", action: {}), width: nil)
        let busy = measure(EButton(refresh, systemImage: "arrow.clockwise", isBusy: true, action: {}), width: nil)
        XCTAssertGreaterThan(idle.width, 0)
        XCTAssertEqual(busy.width, idle.width, accuracy: 0.5)
        XCTAssertEqual(busy.height, idle.height, accuracy: 0.5)
    }

    func testToastIsCompactForShortFeedbackAndWrapsLongMessages() {
        let short = measure(EToast(message: .constant(EToastMessage("Copied")), dismissTitle: "Close")
            .fixedSize(horizontal: true, vertical: true), width: nil)
        let previousCard = measure(ENotice("Copied", tone: .success) { EButton("Close") {} }, width: nil)
        XCTAssertLessThan(short.width, 200)
        XCTAssertLessThan(short.height, previousCard.height)
        let long = measure(EToast(message: .constant(EToastMessage(verbatim: String(repeating: "Long feedback message. ", count: 8))),
                                  dismissTitle: "Close"), width: 180)
        XCTAssertLessThanOrEqual(long.width, 181)
        XCTAssertGreaterThan(long.height, short.height)

        var largeText = EControlTheme.standard
        largeText.typography.body = .system(size: 24)
        let large = measure(EToast(message: .constant(EToastMessage("Copied")), dismissTitle: "Close")
            .eControlTheme(largeText).fixedSize(), width: nil)
        XCTAssertGreaterThan(large.height, short.height)
    }

    func testWindowToastRendersAboveBottomEdgeWithoutResizingHost() throws {
        _ = NSApplication.shared
        let size = NSSize(width: 420, height: 240)
        var theme = EControlTheme.standard
        theme.colors.elevatedSurface = Color(red: 1, green: 0, blue: 1)
        let content = Color.white.frame(width: size.width, height: size.height)
            .eToast(message: .constant(EToastMessage("Copied")), dismissTitle: Text("Close"))
            .eControlTheme(theme)
        let host = NSHostingView(rootView: content)
        let window = NSWindow(contentRect: NSRect(origin: .zero, size: size),
                              styleMask: [.borderless], backing: .buffered, defer: false)
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        window.display()
        XCTAssertEqual(host.fittingSize, size)

        let bitmap = try XCTUnwrap(host.bitmapImageRepForCachingDisplay(in: host.bounds))
        host.cacheDisplay(in: host.bounds, to: bitmap)
        let centerX = bitmap.pixelsWide / 2
        let bottomPixel = try XCTUnwrap((0..<bitmap.pixelsHigh).last { y in
            guard let color = bitmap.colorAt(x: centerX, y: y)?.usingColorSpace(.sRGB) else { return false }
            return color.alphaComponent > 0.95
                && min(color.redComponent, color.blueComponent) - color.greenComponent > 0.45
        })
        let scale = CGFloat(bitmap.pixelsHigh) / size.height
        XCTAssertEqual(CGFloat(bitmap.pixelsHigh - 1 - bottomPixel) / scale, 44, accuracy: 2)
    }

    func testPersistentNoticeKeepsShortActionInlineAndLongTextReadable() {
        let short = measure(ENotice(Text("连接已断开"), tone: .failure) {
            Button("重连") {}.buttonStyle(.plain)
            Button {} label: { Image(systemName: "xmark") }
        }, width: 340)
        let long = measure(ENotice(Text(verbatim: String(repeating: "The device is disconnected. ", count: 12)), tone: .failure) {
            Button("Reconnect to this device") {}
        }, width: 240)
        XCTAssertLessThan(short.height, 50)
        XCTAssertLessThanOrEqual(long.width, 241)
        XCTAssertGreaterThan(long.height, short.height)
    }

    func testPublicFieldShellMatchesConvenienceFieldAndSupportsNativeAccessory() {
        let title = Text(verbatim: "Name")
        // 两层使用相同的原生字段构造，避免 SwiftUI 按便利初始化重载选择不同的标签布局。
        let direct = measure(EFieldShell { TextField(text: .constant("Text")) { title }.textFieldStyle(.plain) })
        let convenience = measure(ETextField(title, text: .constant("Text")))
        let composite = measure(EFieldShell { ETextInput(title, text: .constant("Text")) })
        XCTAssertEqual(direct.height, convenience.height, accuracy: 0.5)
        XCTAssertEqual(composite.height, convenience.height, accuracy: 0.5)
        let accessory = HStack {
            ESecureInput(Text("Password"), text: .constant("secret"))
            Button("Reveal") {}
        }
        let wrapped = measure(EFieldShell { accessory })
        XCTAssertGreaterThanOrEqual(wrapped.height, max(EControlTheme.standard.fieldHeight, measure(accessory).height))
        let search = measure(EFieldShell(isSearch: true) { TextField("Search", text: .constant("")) }
            .eControlTheme(EControlTheme(searchHeight: 52)))
        XCTAssertGreaterThanOrEqual(search.height, 52)
    }

    func testLargeTextFieldCanGrowBeyondTheNormalFieldHeight() {
        let normal = measure(ETextField("Name", text: .constant("Text")))
        let large = measure(ETextField("Name", text: .constant("Text")).font(.system(size: 40)))
        XCTAssertGreaterThanOrEqual(normal.height, 28)
        XCTAssertGreaterThan(large.height, normal.height)
    }

    func testFileSharingActionUsesTheProvidedTitleAndSkipsMissingSymbol() {
        let action = EFileSharingPicker.action("Save a copy", systemImage: "square.and.arrow.down") {}
        XCTAssertEqual(action?.title, "Save a copy")
        XCTAssertNil(EFileSharingPicker.action("Save a copy", systemImage: "missing.sharing.symbol.fixture") {})
    }

    func testVerticalTextFieldGrowsForMultilineContent() {
        let value = Binding.constant("First line\nSecond line\nThird line")
        let single = measure(ETextField("Command", text: value), width: 220)
        let multiple = measure(ETextField("Command", text: value, axis: .vertical)
            .lineLimit(1...4), width: 220)
        XCTAssertGreaterThan(multiple.height, single.height)
    }

    func testNativeComboFontUsesTheInjectedTypographySize() throws {
        _ = NSApplication.shared
        var theme = EControlTheme()
        theme.typography = ETypography(bodySize: 26)
        XCTAssertEqual(theme.typography.body, .system(size: 26))
        XCTAssertEqual(theme.typography.secondary, .system(size: 24))
        let host = NSHostingView(rootView: EComboBox("Choose", text: .constant(""), suggestions: []) { _ in }
            .eControlTheme(theme).frame(width: 320))
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 320, height: 200),
                              styleMask: [.titled], backing: .buffered, defer: false)
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        func find(_ view: NSView) -> NSComboBox? {
            if let combo = view as? NSComboBox { return combo }
            for child in view.subviews { if let combo = find(child) { return combo } }
            return nil
        }
        XCTAssertEqual(try XCTUnwrap(find(host)?.font).pointSize, 26)
    }

    func testThemeAppliesToSearchAndComboWithoutAdboxDependencies() {
        let theme = EControlTheme(searchHeight: 52)
        let search = measure(ESearchField("Search", text: .constant(""), clearTitle: "Clear").eControlTheme(theme))
        let combo = measure(EComboBox("Choose", text: .constant(""), suggestions: ["One"]) { _ in }
            .eControlTheme(theme))
        XCTAssertGreaterThanOrEqual(search.height, 52)
        XCTAssertGreaterThanOrEqual(combo.height, 52)
    }

    func testLongValidationMessageWrapsRatherThanClipping() {
        let short = measure(EField("Name", error: "Error") { ETextField("Name", text: .constant("")) })
        let long = measure(EField(Text("Name"), error: Text(verbatim: String(repeating: "A long validation message. ", count: 12))) {
            ETextField("Name", text: .constant(""))
        })
        XCTAssertGreaterThan(long.height, short.height)
    }

    func testPublicNativeSelectionAndMenuCompositionBuildInAHost() {
        enum Choice: Hashable { case first, second, disabled }
        let size = measure(VStack {
            EPicker("Choice", selection: .constant(Choice.first)) {
                Label("First", systemImage: "star").tag(Choice.first)
                Text("Second").tag(Choice.second)
                Label("Disabled", systemImage: "lock").tag(Choice.disabled).disabled(true)
            }
            EPicker("Optional choice", selection: .constant(nil as Choice?)) {
                Text("None").tag(nil as Choice?)
                Label("First", systemImage: "star").tag(Choice.first as Choice?)
                Text("Second").tag(Choice.second as Choice?)
            }
            EPicker("Segments", selection: .constant(Choice.first), presentation: .segmented) {
                Text("First").tag(Choice.first)
                Text("Second").tag(Choice.second)
            }
            EPicker("Inline", selection: .constant(Choice.first), presentation: .inline) {
                Text("First").tag(Choice.first)
                Text("Second").tag(Choice.second)
            }
            EPicker("Radio group", selection: .constant(Choice.first), presentation: .radioGroup) {
                Text("First").tag(Choice.first)
                Text("Second").tag(Choice.second)
            }
            EMenu("Actions") {
                Section("Group") {
                    Button("Action") {}
                    Button {} label: { Label("Icon action", systemImage: "play.fill") }
                    Button("Disabled") {}.disabled(true)
                    Toggle(isOn: .constant(true)) { Label("Enabled", systemImage: "bell") }
                    Menu {
                        Button {} label: { Label("Retry", systemImage: "arrow.clockwise") }
                        Button("Cancel") {}
                    } label: { Label("More", systemImage: "folder") }
                    Button(role: .destructive) {} label: { Label("Delete", systemImage: "trash") }
                }
            }
            EMenu { Button("Text option") {} } label: {
                Label("Icon trigger", systemImage: "ellipsis.circle").labelStyle(.titleAndIcon)
            }
            EMenu { Button("Alternative") {} } label: {
                Text("Custom split trigger")
            } primaryAction: {}
            ESwitch("Enabled", isOn: .constant(true))
            EActionGroup {
                EButton("Save", emphasis: .primary) {}
                EIconAction("Camera", systemImage: "camera") {}
                EButton("Busy", isBusy: true) {}
            }.eControlPlacement(.floating)
            ESecureField("Password", text: .constant(""))
        })
        XCTAssertTrue(size.width.isFinite && size.height.isFinite)
        XCTAssertGreaterThan(size.height, 100)
    }

    func testLabelValueFormRowKeepsNativeSizing() {
        let title = Text("Connection")
        let value = Text("Available")
        let expected = measure(LabeledContent { value } label: { title }, width: nil)
        let actual = measure(ELabelValue(title, value: value, presentation: .formRow), width: nil)

        XCTAssertEqual(actual.width, expected.width, accuracy: 1)
        XCTAssertEqual(actual.height, expected.height, accuracy: 1)
    }

    func testMenuPickerMeasuresOnlyTheSelectedLabel() {
        let longName = String(repeating: "Long language name ", count: 5)
        func width(candidate: String, selected: Int, maximum: CGFloat? = nil) -> CGFloat {
            measure(EPicker(Text("Language"), selection: .constant(selected), selectedLabel: {
                Text(verbatim: $0 == 0 ? "System" : candidate)
            }, maxLabelWidth: maximum) {
                Text("System").tag(0)
                Text(verbatim: candidate).tag(1)
            }, width: nil).width
        }

        let short = width(candidate: "French", selected: 0)
        XCTAssertEqual(width(candidate: longName, selected: 0), short, accuracy: 1)
        XCTAssertEqual(width(candidate: longName, selected: 0, maximum: 100), short, accuracy: 1)
        let capped = width(candidate: longName, selected: 1, maximum: 100)
        XCTAssertGreaterThan(capped, short)
        XCTAssertLessThan(capped, width(candidate: longName, selected: 1))
    }

    private func measure<V: View>(_ view: V, width: CGFloat? = 320) -> NSSize {
        _ = NSApplication.shared
        let host = NSHostingView(rootView: view.frame(width: width))
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: width ?? 320, height: 800),
                              styleMask: [.titled], backing: .buffered, defer: false)
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        return host.fittingSize
    }
}
#endif
