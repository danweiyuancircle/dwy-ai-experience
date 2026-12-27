#if os(macOS)
import AppKit
import SwiftUI
import XCTest
@testable import EMacKit

@MainActor
final class MacControlHostTests: XCTestCase {
    func testDropdownDoesNotInventOrClearSelections() {
        let first = EDropdownOption(1, "One")
        let second = EDropdownOption(2, "Two")
        let locked = EDropdownOption(3, "Locked", disabled: true)
        var selected = 99
        var writes = 0
        let single = EDropdownSelection(title: Text("Mode"), selection: Binding(
            get: { selected }, set: { selected = $0; writes += 1 }
        ), options: [first, locked])
        XCTAssertFalse(single.isOn(first).wrappedValue)
        single.isOn(locked).wrappedValue = true
        single.isOn(second).wrappedValue = true
        XCTAssertEqual(selected, 99)
        XCTAssertEqual(writes, 0)
        single.isOn(first).wrappedValue = true
        single.isOn(first).wrappedValue = false
        XCTAssertEqual(selected, 1)
        XCTAssertEqual(writes, 1)

        var ids: Set<Int> = [1, 99]
        let multiple = EDropdownSelection(title: Text("Tags"), selection: Binding(
            get: { ids }, set: { ids = $0 }
        ), options: [first, second, locked])
        XCTAssertTrue(multiple.isOn(first).wrappedValue)
        multiple.isOn(second).wrappedValue = true
        multiple.isOn(locked).wrappedValue = true
        XCTAssertEqual(ids, [1, 2, 99])
        multiple.isOn(first).wrappedValue = false
        XCTAssertEqual(ids, [2, 99])
    }

    func testStandardAndCustomSettingsCanShareAGroup() {
        let options = [EDropdownOption(1, "One"), EDropdownOption(2, "Two")]
        let group = ESettingsGroup {
            ESettingsRow.picker("Mode", selection: .constant(1), options: options)
            ESettingsRow.picker("Filters", selection: .constant(Set([1])), options: options)
            ESettingsRow.toggle("Enabled", isOn: .constant(true))
            ESettingsRow.input("Name", text: .constant("Test"))
            ESettingsRow.slider("Level", value: .constant(0.5), in: 0...1)
            ESettingsRow.value("Version", value: Text("1"))
            ESettingsRow.navigation("Details") {}
            ESettingsRow.action("Refresh") {}
            ESettingsRow.destructive("Remove") {}
            ESettingsRow.custom("Tint") { Circle().frame(width: 16, height: 16) }
            ESettingsRow.custom { Text("Custom") }
        }.frame(width: 320)
        #if os(macOS)
        let size = NSHostingView(rootView: group).fittingSize
        #else
        let size = UIHostingController(rootView: group).sizeThatFits(in: CGSize(width: 320, height: 2000))
        #endif
        XCTAssertEqual(size.width, 320, accuracy: 1)
        XCTAssertGreaterThanOrEqual(size.height, 10 * 44)
    }

    func testContentMenuMatchesActionHeight() {
        for height: CGFloat in [36, 44] {
            var theme = EControlTheme.standard
            theme.size.action = height
            let button = EButton("Connect", systemImage: "plus", emphasis: .primary) {}
            let menu = EDropdown { Button("Share") {} } label: { Label("Tools", lucide: "wrench") }
            let text = EDropdown("Tools") { Button("Share") {} }
            let expected = measure(button.eControlTheme(theme), width: nil).height
            let input = EInput("Address", text: .constant(""))
            let search = ESearchField("Search", text: .constant(""))
            let picker = EDropdown("Mode", selection: .constant(0), options: [.init(0, "Auto")])
            for control in [AnyView(input), AnyView(search), AnyView(picker)] {
                XCTAssertEqual(measure(control.eControlTheme(theme), width: 240).height, expected, accuracy: 1)
            }
            XCTAssertEqual(expected, height, accuracy: 1)
            theme.fieldHeight = 30
            XCTAssertEqual(measure(input.eControlTheme(theme), width: 240).height, 30, accuracy: 1)
            XCTAssertEqual(measure(picker.eControlTheme(theme), width: 240).height, expected, accuracy: 1)
            XCTAssertEqual(measure(menu.eControlTheme(theme), width: nil).height, expected, accuracy: 1)
            XCTAssertEqual(measure(text.eControlTheme(theme), width: nil).height, expected, accuracy: 1)
        }
    }

    func testIconOnlyHidesTheTitleAndPreservesTheSquareHitTarget() {
        func size<V: View>(_ view: V) -> CGSize {
            NSHostingView(rootView: view.fixedSize()).fittingSize
        }
        let text = size(EButton("Refresh files", systemImage: "refresh-cw") {})
        let explicit = size(EButton("Refresh files", systemImage: "refresh-cw", iconOnly: false) {})
        let icon = size(EButton("Refresh files", systemImage: "refresh-cw", iconOnly: true) {})
        XCTAssertEqual(text, explicit)
        XCTAssertGreaterThan(text.width, icon.width)
        XCTAssertEqual(icon.width, icon.height, accuracy: 0.5)
        XCTAssertGreaterThanOrEqual(icon.width, EControlTheme.standard.iconSide)
    }

    func testSelectionHighlightsOnlyTheRequestedButton() throws {
        let row = HStack(spacing: 0) {
            EButton("First", systemImage: "plus", iconOnly: true) {}.eActionSelected(true)
            EButton("Second", systemImage: "plus", iconOnly: true) {}
        }
        .environment(\.colorScheme, .light)
        .background(Color.white)
        let renderer = ImageRenderer(content: row)
        renderer.scale = 2
        let image = try XCTUnwrap(renderer.cgImage)
        let bitmap = NSBitmapImageRep(cgImage: image)
        func red(_ x: Int) throws -> CGFloat {
            try XCTUnwrap(bitmap.colorAt(x: x, y: 6)?.usingColorSpace(.sRGB)).redComponent
        }
        XCTAssertLessThan(try red(image.width / 4), 0.98)
        XCTAssertGreaterThan(try red(image.width * 3 / 4), 0.99)
    }

    func testAppKitMenuCopiesInheritedItemsAndPreservesNativeAction() {
        let original = NSMenu()
        let action = #selector(NSView.removeFromSuperview)
        original.addItem(withTitle: "Inherited", action: nil, keyEquivalent: "")
        let target = NSView()

        let menu = EAppKitMenu.make([
            .init("Remove", action: action, keyEquivalent: "k", systemImage: "x")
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

    func testOrdinaryActionsShareTransparentGlyphsAndGroupSpacing() throws {
        _ = NSApplication.shared
        func render(_ theme: EControlTheme, scheme: ColorScheme = .light, size: ControlSize = .regular) throws -> [CGRect] {
            let row = EActionGroup {
                EButton("Record", systemImage: "circle-dot", iconOnly: true) {}
                EDropdown("Options", systemImage: "circle-dot") { Button("Option") {} }
                EDropdown(Text("Screenshot"), systemImage: "camera", primaryAction: {}) { Button("Copy frame") {} }
                EButton("Stop", systemImage: "square") {}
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
            guard surfaces.count == 4 else { return XCTFail("Expected two glyphs and two native button surfaces: \(surfaces)") }
            let icon = surfaces[0], menu = surfaces[1], split = surfaces[2]
            XCTAssertEqual(menu.size, icon.size)
            XCTAssertGreaterThan(surfaces[3].height, icon.height)
            XCTAssertGreaterThan(split.width, EControlTheme.standard.iconSide)
            XCTAssertGreaterThan(split.height, icon.height)
            for rect in surfaces.prefix(4) {
                XCTAssertEqual(rect.midY, menu.midY, accuracy: 1)
            }
            XCTAssertGreaterThan(surfaces[3].width, EControlTheme.standard.iconSide)
        }
        // 透明按钮的着色像素只覆盖字形；独立测量宿主布局以验证完整按钮尺寸。
        XCTAssertEqual(standardSurfaces[0].height, EControlTheme.standard.iconGlyph, accuracy: 1)
        let icon = NSHostingView(rootView: EButton("Record", systemImage: "circle-dot", iconOnly: true) {}.fixedSize())
        XCTAssertEqual(icon.fittingSize.height, EControlTheme.standard.iconSide, accuracy: 1)
        XCTAssertEqual(icon.fittingSize.width, EControlTheme.standard.iconSide, accuracy: 1)
        XCTAssertEqual(largeSurfaces[0].height, standardSurfaces[0].height, accuracy: 1)
        XCTAssertEqual(largeSurfaces[1].size, standardSurfaces[1].size)
        XCTAssertGreaterThan(largeSurfaces[2].height, smallSurfaces[2].height)
        XCTAssertGreaterThan(largeSurfaces[2].minX - largeSurfaces[1].maxX,
                             standardSurfaces[2].minX - standardSurfaces[1].maxX)
    }

    func testContentToolbarPreservesLabelSizeAcrossStates() {
        let theme = EControlTheme.standard
        let button = EButton("Screenshot", systemImage: "camera") {}
            .eControlPlacement(.contentToolbar)
        let idle = measure(button, width: nil)
        XCTAssertGreaterThanOrEqual(idle.height, theme.actionHeight)
        XCTAssertGreaterThan(idle.width, measure(Text("Screenshot").font(theme.typography.body), width: nil).width)
        XCTAssertEqual(idle, measure(button.eActionSelected(true), width: nil))
        XCTAssertEqual(idle, measure(button.disabled(true), width: nil))
        var tall = theme
        tall.actionHeight = 44
        XCTAssertGreaterThanOrEqual(measure(button.eControlTheme(tall), width: nil).height, tall.actionHeight)
    }

    func testContentButtonsShareHeightAndKeepToolbarNative() {
        let title = LocalizedStringResource("Refresh")
        let ordinary = EButton(title) {}
        let primary = EButton(title, systemImage: "check", emphasis: .primary) {}
        let destructive = EButton(title, role: .destructive) {}
        XCTAssertEqual(measure(ordinary, width: nil).height, 36)
        XCTAssertEqual(measure(primary, width: nil).height, 36)
        XCTAssertEqual(measure(destructive.disabled(true), width: nil).height, 36)
        let native = Button {} label: { Text(title).font(EControlTheme.standard.typography.body) }
        XCTAssertEqual(measure(ordinary.eControlPlacement(.toolbar), width: nil), measure(native, width: nil))
    }

    func testBusySystemImageButtonKeepsItsIntrinsicSize() {
        let refresh = LocalizedStringResource("Refresh")
        let idle = measure(EButton(refresh, systemImage: "refresh-cw", action: {}), width: nil)
        let busy = measure(EButton(refresh, systemImage: "refresh-cw", isBusy: true, action: {}), width: nil)
        XCTAssertGreaterThan(idle.width, 0)
        XCTAssertEqual(busy.width, idle.width, accuracy: 0.5)
        XCTAssertEqual(busy.height, idle.height, accuracy: 0.5)
    }

    func testToastIsCompactForShortFeedbackAndWrapsLongMessages() {
        let toast = EToastCenter()
        toast.show("Copied")
        let short = measure(EToast(toast)
            .fixedSize(horizontal: true, vertical: true), width: nil)
        XCTAssertLessThan(short.width, 200)
        XCTAssertLessThan(short.height, 50)
        toast.show(verbatim: String(repeating: "Long feedback message. ", count: 8))
        let long = measure(EToast(toast), width: 180)
        XCTAssertLessThanOrEqual(long.width, 181)
        XCTAssertGreaterThan(long.height, short.height)

        var largeText = EControlTheme.standard
        largeText.typography.body = .system(size: 24)
        toast.show("Copied")
        let large = measure(EToast(toast)
            .eControlTheme(largeText).fixedSize(), width: nil)
        XCTAssertGreaterThan(large.height, short.height)
    }

    func testWindowToastRendersAboveBottomEdgeWithoutResizingHost() throws {
        _ = NSApplication.shared
        let size = NSSize(width: 420, height: 240)
        var theme = EControlTheme.standard
        theme.colors.text = Color(red: 1, green: 0, blue: 1)
        theme.colors.success = Color(red: 0, green: 1, blue: 0)
        let toast = EToastCenter()
        toast.show("Copied", tone: .success)
        let content = Color.white.frame(width: size.width, height: size.height)
            .eToast(toast)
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
        // 用不同的主题色区分正文与状态图标。
        let scale = CGFloat(bitmap.pixelsHigh) / size.height
        let rows = (0..<bitmap.pixelsHigh).filter { y in
            (bitmap.pixelsWide / 2 - 40 ..< bitmap.pixelsWide / 2 + 40).contains { x in
                guard let color = bitmap.colorAt(x: x, y: y)?.usingColorSpace(.sRGB) else { return false }
                return min(color.redComponent, color.blueComponent) - color.greenComponent > 0.45
            }
        }
        let center = try CGFloat(XCTUnwrap(rows.first) + XCTUnwrap(rows.last)) / (2 * scale)
        XCTAssertTrue(rows.contains { y in
            (bitmap.pixelsWide / 2 - Int(50 * scale) ..< bitmap.pixelsWide / 2).contains { x in
                guard let color = bitmap.colorAt(x: x, y: y)?.usingColorSpace(.sRGB) else { return false }
                return color.greenComponent - max(color.redComponent, color.blueComponent) > 0.45
            }
        })
        let height = measure(EToast(toast).eControlTheme(theme), width: nil).height
        XCTAssertEqual(size.height - center, 100 + height / 2, accuracy: 3)
    }

    func testTextFieldAccessoriesMatchesConvenienceFieldAndSupportsNativeAccessory() {
        let title = Text(verbatim: "Name")
        let plain = measure(EInput(title, text: .constant("Text")))
        let composite = measure(EInput(title, text: .constant("Text"), leading: { Image(lucide: "user") }))
        XCTAssertEqual(composite.height, plain.height, accuracy: 0.5)
        let accessory = Button("Reveal") {}
        let wrapped = measure(EInput(Text("Password"), text: .constant("secret"), type: .password,
                                         trailing: { accessory }))
        XCTAssertGreaterThanOrEqual(wrapped.height, max(EControlTheme.standard.fieldHeight, measure(accessory).height))
        let search = measure(EInput("Search", text: .constant(""))
            .eControlTheme(EControlTheme(fieldHeight: 52, searchHeight: 52)))
        XCTAssertGreaterThanOrEqual(search.height, 52)
    }

    func testInputClearButtonTracksContentAndOptOut() {
        for type in [EInputType.text, .password] {
            XCTAssertFalse(EInput("Value", text: .constant(""), type: type).canClear)
            XCTAssertTrue(EInput("Value", text: .constant("abc"), type: type).canClear)
            XCTAssertFalse(EInput("Value", text: .constant("abc"), type: type, showsClearButton: false).canClear)
        }
    }

    func testOnlyFocusedInputShowsClearButtonAndKeepsFocusAfterClearing() throws {
        struct Form: View {
            @State var path = "/sdcard"
            var body: some View {
                VStack(spacing: 0) {
                    EInput("Path", text: $path).frame(height: 50)
                    EInput("Password", text: .constant("abc"), type: .password).frame(height: 50)
                    EInput("Notes", text: .constant("notes"), axis: .vertical).frame(height: 50)
                }
            }
        }
        var theme = EControlTheme.standard
        theme.colors.secondaryText = Color(nsColor: .magenta)
        let host = NSHostingView(rootView: Form().eControlTheme(theme))
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 320, height: 150),
                              styleMask: .titled, backing: .buffered, defer: false)
        window.contentView = host
        window.makeKeyAndOrderFront(nil)
        defer { window.orderOut(nil) }
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.1))

        func clearButtonRows() throws -> [Int] {
            let bitmap = try XCTUnwrap(host.bitmapImageRepForCachingDisplay(in: host.bounds))
            host.cacheDisplay(in: host.bounds, to: bitmap)
            return (0..<3).filter { row in
                let y = (2 * row + 1) * bitmap.pixelsHigh / 6
                return (bitmap.pixelsWide * 9 / 10..<bitmap.pixelsWide).contains { x in
                    guard let color = bitmap.colorAt(x: x, y: y)?.usingColorSpace(.sRGB) else { return false }
                    return min(color.redComponent, color.blueComponent) - color.greenComponent > 0.4
                }
            }
        }
        for row in [1, 2, 0] {
            try click(window, at: NSPoint(x: 40, y: 125 - 50 * row))
            XCTAssertEqual(try clearButtonRows(), [row])
        }
        try click(window, at: NSPoint(x: 305, y: 125))
        XCTAssertEqual(try clearButtonRows(), [])
        let editor = try XCTUnwrap(window.firstResponder as? NSTextView)
        XCTAssertEqual(editor.string, "")
        editor.insertText("a", replacementRange: editor.selectedRange())
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.05))
        XCTAssertEqual(try clearButtonRows(), [0])
    }

    func testLargeTextFieldCanGrowBeyondTheNormalFieldHeight() {
        let normal = measure(EInput("Name", text: .constant("Text")))
        let large = measure(EInput("Name", text: .constant("Text")).font(.system(size: 40)))
        XCTAssertGreaterThanOrEqual(normal.height, 28)
        XCTAssertGreaterThan(large.height, normal.height)
    }

    func testPrefilledInputOpensWithCaretAtEndAndAllowsSelectAll() throws {
        struct Prompt: View {
            @State var text = "/sdcard/文件📁"
            @FocusState var focused: Bool

            var body: some View {
                EInput("Path", text: $text)
                    .focused($focused)
                    .onAppear { focused = true }
            }
        }

        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 350, height: 80),
                              styleMask: .titled, backing: .buffered, defer: false)
        window.contentView = NSHostingView(rootView: Prompt())
        window.makeKeyAndOrderFront(nil)
        defer { window.orderOut(nil) }
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.15))
        let editor = try XCTUnwrap(window.firstResponder as? NSTextView)
        let path = "/sdcard/文件📁"
        XCTAssertEqual(editor.selectedRange(), NSRange(location: path.utf16.count, length: 0))
        editor.insertText("/a", replacementRange: editor.selectedRange())
        XCTAssertEqual(editor.string, path + "/a")
        editor.selectAll(nil)
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.05))
        XCTAssertEqual(editor.selectedRange(), NSRange(location: 0, length: editor.string.utf16.count))
    }

    func testFirstClickInPrefilledInputPreservesNativeSelection() throws {
        let path = "/sdcard/Documents"
        let native = try firstClickSelection(TextField("Path", text: .constant(path)).textFieldStyle(.plain)
            .padding(.horizontal, EControlTheme.standard.spacing.controlGroup))
        let input = try firstClickSelection(EInput("Path", text: .constant(path)))
        XCTAssertEqual(input, native)
        XCTAssertLessThan(input.location, path.utf16.count)
    }

    private func firstClickSelection(_ field: some View) throws -> NSRange {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 350, height: 100),
                              styleMask: .titled, backing: .buffered, defer: false)
        window.contentView = NSHostingView(rootView: VStack(spacing: 0) {
            TextField("First", text: .constant("")).frame(height: 50)
            field.frame(height: 50)
        })
        window.makeKeyAndOrderFront(nil)
        defer { window.orderOut(nil) }
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.1))
        try click(window, at: NSPoint(x: 65, y: 25))
        let editor = try XCTUnwrap(window.firstResponder as? NSTextView)
        XCTAssertEqual(editor.string, "/sdcard/Documents")
        return editor.selectedRange()
    }

    private func click(_ window: NSWindow, at point: NSPoint) throws {
        func mouse(_ type: NSEvent.EventType) throws -> NSEvent {
            try XCTUnwrap(NSEvent.mouseEvent(with: type, location: point,
                modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                context: nil, eventNumber: 1, clickCount: 1, pressure: 1))
        }
        let up = try mouse(.leftMouseUp)
        // 部分编辑器会在按下时跟踪到松开，只补发本次点击尚未处理的事件。
        NSApp.postEvent(up, atStart: true)
        window.sendEvent(try mouse(.leftMouseDown))
        if let pending = window.nextEvent(matching: .leftMouseUp, until: .distantPast, inMode: .default, dequeue: true) {
            if pending.windowNumber == window.windowNumber && pending.locationInWindow == point {
                window.sendEvent(pending)
            } else {
                NSApp.postEvent(pending, atStart: true)
            }
        }
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.1))
    }

    func testInputUsesThemeSurfaceAndKeepsClearButtonInside() throws {
        var theme = EControlTheme.standard
        theme.colors.surface = Color(red: 1, green: 0, blue: 1)
        theme.fieldHeight = 48
        let view = EInput("Search", text: .constant("1241"))
            .eControlTheme(theme).frame(width: 320)
        let host = NSHostingView(rootView: view)
        let window = NSWindow(contentRect: CGRect(origin: .zero, size: host.fittingSize),
                              styleMask: [.borderless], backing: .buffered, defer: false)
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        window.display()
        let bitmap = try XCTUnwrap(host.bitmapImageRepForCachingDisplay(in: host.bounds))
        host.cacheDisplay(in: host.bounds, to: bitmap)
        XCTAssertEqual(host.fittingSize.height, theme.fieldHeight, accuracy: 1)
        for x in [bitmap.pixelsWide / 16, bitmap.pixelsWide / 2, bitmap.pixelsWide * 15 / 16] {
            let color = try XCTUnwrap(bitmap.colorAt(x: x, y: bitmap.pixelsHigh / 5)?.usingColorSpace(.sRGB))
            XCTAssertGreaterThan(min(color.redComponent, color.blueComponent) - color.greenComponent, 0.5)
        }
    }

    func testFileSharingActionUsesTheProvidedTitleAndSkipsMissingSymbol() {
        let action = EFileSharingPicker.action("Save a copy", systemImage: "download") {}
        XCTAssertEqual(action?.title, "Save a copy")
        XCTAssertNil(EFileSharingPicker.action("Save a copy", systemImage: "missing.sharing.symbol.fixture") {})
    }

    func testVerticalTextFieldGrowsForMultilineContent() {
        let value = Binding.constant("First line\nSecond line\nThird line")
        let single = measure(EInput("Command", text: value), width: 220)
        let multiple = measure(EInput("Command", text: value, axis: .vertical)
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

    func testNativeSearchTracksBindingAndInheritsTheme() throws {
        _ = NSApplication.shared
        var query = "Mac"
        let binding = Binding(get: { query }, set: { query = $0 })
        var theme = EControlTheme()
        theme.typography = ETypography(bodySize: 19)
        let host = NSHostingView(rootView: ESearchField("Search", text: binding)
            .controlSize(.small).eControlTheme(theme).frame(width: 320))
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 320, height: 80),
                              styleMask: [.titled], backing: .buffered, defer: false)
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        func find(_ view: NSView) -> NSSearchField? {
            if let field = view as? NSSearchField { return field }
            for child in view.subviews { if let field = find(child) { return field } }
            return nil
        }
        let field = try XCTUnwrap(find(host))
        XCTAssertEqual(field.stringValue, "Mac")
        XCTAssertEqual(field.controlSize, .small)
        XCTAssertEqual(field.font?.pointSize, 19)
        XCTAssertEqual(field.placeholderString, "Search")
        for value in ["设备", ""] {
            field.stringValue = value
            XCTAssertTrue(field.sendAction(field.action, to: field.target))
            XCTAssertEqual(query, value)
        }
    }

    func testThemeAppliesToSearchAndComboWithoutAdboxDependencies() {
        let theme = EControlTheme(fieldHeight: 52, searchHeight: 52)
        let search = measure(ESearchField("Search", text: .constant("")).eControlTheme(theme))
        let combo = measure(EComboBox("Choose", text: .constant(""), suggestions: ["One"]) { _ in }
            .eControlTheme(theme))
        XCTAssertGreaterThanOrEqual(search.height, 52)
        XCTAssertGreaterThanOrEqual(combo.height, 52)
    }

    func testLongValidationMessageWrapsRatherThanClipping() {
        let short = measure(EField("Name", error: "Error") { EInput("Name", text: .constant("")) })
        let long = measure(EField(Text("Name"), error: Text(verbatim: String(repeating: "A long validation message. ", count: 12))) {
            EInput("Name", text: .constant(""))
        })
        XCTAssertGreaterThan(long.height, short.height)
    }

    func testPublicNativeSelectionAndMenuCompositionBuildInAHost() {
        enum Choice: Hashable { case first, second, disabled }
        let size = measure(VStack {
            EDropdown("Choice", selection: .constant(Choice.first), options: [
                .init(.first, "First", systemImage: "star"), .init(.second, "Second"),
                .init(.disabled, "Disabled", systemImage: "lock", disabled: true)
            ])
            EDropdown("Optional choice", selection: .constant(nil as Choice?), options: [
                .init(nil, "None"), .init(.first, "First", systemImage: "star"), .init(.second, "Second")
            ])
            EDropdown("Multiple", selection: .constant(Set([Choice.first])), options: [
                EDropdownOption(Choice.first, "First"), .init(.second, "Second")
            ])
            ESegmented("Segments", selection: .constant(Choice.first)) {
                Text("First").tag(Choice.first)
                Text("Second").tag(Choice.second)
            }
            EDropdown("Actions") {
                Section("Group") {
                    Button("Action") {}
                    Button {} label: { Label("Icon action", lucide: "play") }
                    Button("Disabled") {}.disabled(true)
                    Toggle(isOn: .constant(true)) { Label("Enabled", lucide: "bell") }
                    Menu {
                        Button {} label: { Label("Retry", lucide: "refresh-cw") }
                        Button("Cancel") {}
                    } label: { Label("More", lucide: "folder") }
                    Button(role: .destructive) {} label: { Label("Delete", lucide: "trash") }
                }
            }
            EDropdown { Button("Text option") {} } label: {
                Label("Icon trigger", lucide: "circle-ellipsis").labelStyle(.titleAndIcon)
            }
            EDropdown { Button("Alternative") {} } label: {
                Text("Custom split trigger")
            } primaryAction: {}
            EToggle("Enabled", isOn: .constant(true))
            EActionGroup {
                EButton("Save", emphasis: .primary) {}
                EButton("Camera", systemImage: "camera", iconOnly: true) {}
                EButton("Busy", isBusy: true) {}
            }.eControlPlacement(.floating)
            EInput("Password", text: .constant(""), type: .password)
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
            measure(EDropdown(Text("Language"), selection: .constant(selected), options: [
                .init(0, Text(verbatim: "System")), .init(1, Text(verbatim: candidate))
            ]).frame(maxWidth: maximum), width: maximum).width
        }

        let short = width(candidate: "French", selected: 0)
        let trigger = measure(EDropdown(Text(verbatim: "System")) { EAction("French") {} }, width: nil)
        XCTAssertEqual(short, trigger.width, accuracy: 1)
        XCTAssertEqual(width(candidate: longName, selected: 0), short, accuracy: 1)
        XCTAssertEqual(width(candidate: longName, selected: 0, maximum: 100), width(candidate: "French", selected: 0, maximum: 100), accuracy: 1)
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

    func testSheetKeepsToolbarAndFooterWhenContentChanges() {
        for layout in [ESheetLayout.center, .scroll, .fill] {
            let top = NSView()
            let bottom = NSView()
            func sheet(_ height: CGFloat) -> some View {
                ESheet(title: Text("Task"), layout: layout, onClose: {}) {
                    Color.blue.frame(height: height)
                } toolbar: {
                    SheetMarker(view: top).frame(width: 24, height: 24)
                } footer: {
                    SheetMarker(view: bottom).frame(width: 80, height: 24)
                }
                .frame(width: 360, height: 270)
            }
            let host = NSHostingView(rootView: sheet(20))
            host.frame = NSRect(x: 0, y: 0, width: 360, height: 270)
            host.layoutSubtreeIfNeeded()
            let header = top.convert(top.bounds, to: host)
            let footer = bottom.convert(bottom.bounds, to: host)
            XCTAssertTrue(top.isDescendant(of: host))
            XCTAssertTrue(bottom.isDescendant(of: host))
            XCTAssertGreaterThan(abs(header.midY - footer.midY), 180)
            for height: CGFloat in [140, 600, 20] {
                host.rootView = sheet(height)
                host.layoutSubtreeIfNeeded()
                XCTAssertEqual(top.convert(top.bounds, to: host), header)
                XCTAssertEqual(bottom.convert(bottom.bounds, to: host), footer)
            }
        }
    }

    private struct SheetMarker: NSViewRepresentable {
        let view: NSView
        func makeNSView(context: Context) -> NSView { view }
        func updateNSView(_ nsView: NSView, context: Context) {}
    }
}
#endif
