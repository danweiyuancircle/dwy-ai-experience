#if os(iOS)
import XCTest
import SwiftUI
import UIKit
@testable import EIosKit

@MainActor
final class IOSControlTests: XCTestCase {
    func testBadgeAnchorsAboveTrailingCorner() {
        let icon = Color.clear.frame(width: 16, height: 16)
        func size(_ count: Int, placement: EControlPlacement) -> CGSize {
            let host = UIHostingController(rootView: EBadge(count: count) { icon }.eControlPlacement(placement))
            return host.sizeThatFits(in: CGSize(width: 120, height: 120))
        }
        XCTAssertEqual(size(0, placement: .navigation), CGSize(width: 16, height: 16))
        XCTAssertEqual(size(108, placement: .content), CGSize(width: 16, height: 16))
        let single = size(1, placement: .navigation)
        XCTAssertEqual(single.height, 24, accuracy: 0.5)
        XCTAssertTrue(single.width > 16 && single.width < 32)
        XCTAssertEqual(size(100, placement: .navigation), size(1234, placement: .navigation))
        XCTAssertEqual(EBadge(count: 10, max: 9) { EmptyView() }.value, "9+")
    }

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

    func testRelativeTextSize() {
        XCTAssertEqual(EBusinessTextSize.small.applying(to: .large), .medium)
        XCTAssertEqual(EBusinessTextSize.standard.applying(to: .xLarge), .xLarge)
        XCTAssertEqual(EBusinessTextSize.large.applying(to: .large), .xLarge)
        XCTAssertEqual(EBusinessTextSize.small.applying(to: .accessibility2), .accessibility2)
        XCTAssertEqual(EBusinessTextSize.large.applying(to: .accessibility5), .accessibility5)
    }

    func testShortActionTitlesKeepTheirWidthWithoutStretchingIcons() {
        func size<V: View>(_ view: V) -> CGSize {
            UIHostingController(rootView: view).sizeThatFits(in: CGSize(width: 320, height: 200))
        }
        for emphasis in [EButtonEmphasis.plain, .primary, .secondary] {
            let title = size(EButton(emphasis: emphasis, action: {}) { Text("取消") })
            XCTAssertGreaterThanOrEqual(title.width, 80)
            XCTAssertGreaterThan(title.width, title.height)
            XCTAssertGreaterThanOrEqual(title.height, 44)
            XCTAssertGreaterThanOrEqual(size(EButton("重试", systemImage: "refresh-cw", emphasis: emphasis) {}).width, 80)
        }
        let icon = size(EButton("关闭", systemImage: "x", iconOnly: true) {})
        XCTAssertEqual(icon.width, icon.height, accuracy: 0.5)
        XCTAssertLessThan(icon.width, 80)
        XCTAssertLessThan(size(EButton("完成") {}.eControlPlacement(.navigation)).width, 80)
    }

    func testSheetTaskReplacesBusinessContentUntilCleared() {
        var built = 0
        func content() -> Text {
            built += 1
            return Text("Preview")
        }
        for task: ESheetTask? in [.running(Text("Capture"), onCancel: {}),
                                 .failed(Text("Offline"), close: (Text("Close"), {}), retry: (Text("Retry"), {})), nil] {
            let sheet = ESheet(title: Text("Screenshot"), dismissTitle: Text("Close"), task: task) { content() }
            let size = UIHostingController(rootView: sheet).sizeThatFits(in: CGSize(width: 390, height: 780))
            XCTAssertGreaterThan(size.width, 0)
            XCTAssertEqual(built, task == nil ? 1 : 0)
        }
    }

    func testGlassRequiresFloatingCardActionAndTransparency() {
        for placement in [EControlPlacement.automatic, .content, .navigation, .floating] {
            XCTAssertFalse(placement.usesCardGlass(hasAction: false, reduceTransparency: false))
            XCTAssertFalse(placement.usesCardGlass(hasAction: true, reduceTransparency: true))
            XCTAssertEqual(placement.usesCardGlass(hasAction: true, reduceTransparency: false), placement == .floating)
        }
    }

    func testCardActionPreservesLayoutAcrossMaterials() {
        func size<V: View>(_ view: V) -> CGSize {
            UIHostingController(rootView: view).sizeThatFits(in: CGSize(width: 320, height: 200))
        }
        let content = Text("Details").frame(height: 48)
        let expected = size(ECard { content })
        let card = ECard(action: {}) { content }
        XCTAssertEqual(size(card), expected)
        XCTAssertEqual(size(card.eControlPlacement(.floating)), expected)
        XCTAssertEqual(size(card.eControlPlacement(.content).eActionSelected(true)), expected)
    }

    func testIconOnlyHidesTheTitleAndPreservesTheSquareHitTarget() {
        func size<V: View>(_ view: V) -> CGSize {
            UIHostingController(rootView: view).sizeThatFits(in: CGSize(width: 320, height: 200))
        }
        let text = size(EButton("Refresh files", systemImage: "refresh-cw") {})
        let explicit = size(EButton("Refresh files", systemImage: "refresh-cw", iconOnly: false) {})
        let icon = size(EButton("Refresh files", systemImage: "refresh-cw", iconOnly: true) {})
        XCTAssertEqual(text, explicit)
        XCTAssertGreaterThan(text.width, icon.width)
        XCTAssertEqual(icon.width, icon.height, accuracy: 0.5)
        XCTAssertGreaterThanOrEqual(icon.width, 44)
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
        let context = try XCTUnwrap(CGContext(data: nil, width: image.width, height: image.height,
            bitsPerComponent: 8, bytesPerRow: image.width * 4, space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        let pixels = try XCTUnwrap(context.data).assumingMemoryBound(to: UInt8.self)
        XCTAssertLessThan(pixels[6 * context.bytesPerRow + image.width], 250)
        XCTAssertGreaterThan(pixels[6 * context.bytesPerRow + 3 * image.width], 252)
    }

    func testLoadingOverlayDoesNotResizeHost() {
        for visible in [false, true] {
            let host = UIHostingController(rootView: Color.blue.frame(width: 300, height: 180)
                .eLoading(visible, title: Text("Loading…"), onCancel: {}))
            XCTAssertEqual(host.sizeThatFits(in: CGSize(width: 360, height: 640)), CGSize(width: 300, height: 180))
        }
        let spinner = UIHostingController(rootView: ELoading())
        let labeled = UIHostingController(rootView: ELoading(Text("Loading…")))
        let proposal = CGSize(width: 320, height: 160)
        XCTAssertGreaterThan(labeled.sizeThatFits(in: proposal).width, spinner.sizeThatFits(in: proposal).width)
    }

    func testLoadingFitsCompactAndFullPageHosts() {
        for size in [CGSize(width: 230, height: 72), CGSize(width: 390, height: 760)] {
            let host = UIHostingController(rootView: Color.clear.frame(width: size.width, height: size.height)
                .eLoading(true, title: Text("Downloading documents…"), onCancel: {})
                .dynamicTypeSize(.accessibility1))
            XCTAssertEqual(host.sizeThatFits(in: size), size)
            host.view.frame = CGRect(origin: .zero, size: size)
            host.view.layoutIfNeeded()
        }
    }

    func testProgressKeepsCustomActionsAndDoesNotResizeTheHost() {
        let proposal = CGSize(width: 300, height: 500)
        let progress = EProgress("Upload", progress: 0.5) {
            Color.clear.frame(width: 180, height: 70)
        }
        XCTAssertGreaterThan(UIHostingController(rootView: progress).sizeThatFits(in: proposal).height, 70)
        for visible in [false, true] {
            let host = Color.blue.frame(width: 300, height: 180)
                .eProgress(visible, title: Text("Upload"), progress: 0.5, onCancel: {})
            XCTAssertEqual(UIHostingController(rootView: host).sizeThatFits(in: proposal), CGSize(width: 300, height: 180))
        }
    }

    func testProgressRejectsNonFiniteAndOutOfRangeValues() {
        for value in [Double.nan, .infinity, -.infinity, -0.01, 1.01] {
            XCTAssertNil(EProgressValue(value))
        }
    }

    func testProgressPreservesValidBoundaryValues() {
        for value in [0.0, 0.25, 1.0] {
            XCTAssertEqual(EProgressValue(value)?.fraction, value)
        }
    }

    func testStandardPaletteAndSystemFallbacks() {
        let colors = EControlTheme.standard.colors
        let light = UITraitCollection(userInterfaceStyle: .light)
        let dark = UITraitCollection(userInterfaceStyle: .dark)
        let high = UITraitCollection(traitsFrom: [light, UITraitCollection(accessibilityContrast: .high)])
        let cases: [(Color, UInt32, UIColor)] = [
            (colors.primary, 0x20262C, .label),
            (colors.secondary, 0x64707B, .secondaryLabel),
            (colors.separator, 0xE8EBEF, .separator),
            (colors.selection, 0xF1F4F7, .tertiarySystemFill)
        ]
        for (color, rgb, system) in cases {
            let value = UIColor(color)
            let expected = UIColor(red: CGFloat(rgb >> 16) / 255, green: CGFloat(rgb >> 8 & 255) / 255,
                                   blue: CGFloat(rgb & 255) / 255, alpha: 1)
            XCTAssertEqual(value.resolvedColor(with: light), expected)
            for traits in [dark, high] {
                XCTAssertEqual(value.resolvedColor(with: traits), system.resolvedColor(with: traits))
            }
        }
        let palette: [(Color, UInt32, UInt32, UIColor)] = [
            (colors.background, 0xF5F5F7, 0x1E1E20, .systemGroupedBackground),
            (colors.surface, 0xFFFFFF, 0x2C2C2E, .secondarySystemGroupedBackground),
            (colors.danger, 0xC3313E, 0xFF6C78, .systemRed)
        ]
        for (color, day, night, system) in palette {
            let value = UIColor(color)
            for (traits, rgb) in [(light, day), (dark, night)] {
                let expected = UIColor(red: CGFloat(rgb >> 16) / 255, green: CGFloat(rgb >> 8 & 255) / 255,
                                       blue: CGFloat(rgb & 255) / 255, alpha: 1)
                XCTAssertEqual(value.resolvedColor(with: traits), expected)
                let increased = UITraitCollection(traitsFrom: [traits, UITraitCollection(accessibilityContrast: .high)])
                XCTAssertEqual(value.resolvedColor(with: increased), system.resolvedColor(with: increased))
            }
        }
    }

    func testSettingsBorderOnlyAppearsBetweenVisibleRows() throws {
        func pixels(second: Bool, border: Color) throws -> Data {
            var theme = EControlTheme.standard
            theme.colors.border = border
            let group = ESettingsGroup {
                ESettingsRow.value("First", value: Text("1"))
                if second { ESettingsRow.value("Second", value: Text("2")) }
            }.frame(width: 320).eControlTheme(theme)
            return try XCTUnwrap(ImageRenderer(content: group).uiImage?.pngData())
        }
        XCTAssertEqual(try pixels(second: false, border: .red), try pixels(second: false, border: .blue))
        XCTAssertNotEqual(try pixels(second: true, border: .red), try pixels(second: true, border: .blue))
    }

    func testSettingsTitleAndIconIndependentlyFollowThemeColors() throws {
        func pixels(_ theme: EControlTheme) throws -> Data {
            let row = ESettingsRow.custom(Text("Name"), systemImage: "search") { EmptyView() }
                .frame(width: 220).eControlTheme(theme)
            return try XCTUnwrap(ImageRenderer(content: row).uiImage?.pngData())
        }

        var theme = EControlTheme.standard
        let standard = try pixels(theme)
        theme.colors.primary = .red
        let recoloredTitle = try pixels(theme)
        XCTAssertNotEqual(standard, recoloredTitle)
        theme.colors.secondary = .green
        XCTAssertNotEqual(recoloredTitle, try pixels(theme))
    }

    func testFeedbackChannelColorsFollowContrastAndRetainBrand() {
        let theme = EControlTheme(accent: EAccentColors(
            light: .purple, onLight: .white, dark: .cyan, onDark: .black,
            highContrastLight: .black, onHighContrastLight: .white,
            highContrastDark: .white, onHighContrastDark: .black
        ))
        let custom = EFeedbackContact(id: "demo", title: Text("Support"), action: .copy("support"))
        for scheme in [ColorScheme.light, .dark] {
            for contrast in [ColorSchemeContrast.standard, .increased] {
                let pair = theme.accentPair(scheme: scheme, contrast: contrast)
                for contact in [custom, .email("support@example.com")] {
                    let icon = contact.iconColors(using: pair)
                    XCTAssertEqual(icon.background, pair.accent)
                    XCTAssertEqual(icon.foreground, pair.foreground)
                }
                let brand = EFeedbackContact.qq("123").iconColors(using: pair)
                XCTAssertEqual(brand.background, .black)
                XCTAssertEqual(brand.foreground, .white)
            }
        }
    }

    func testAutomaticGlassAndAdaptiveAccent() {
        let theme = EControlTheme.standard
        let light = theme.accentPair(scheme: .light, contrast: .standard)
        XCTAssertEqual(light.accent, Color(red: 7 / 255, green: 107 / 255, blue: 227 / 255))
        XCTAssertEqual(light.foreground, .white)
        let dark = theme.accentPair(scheme: .dark, contrast: .standard)
        XCTAssertEqual(dark.accent, Color(uiColor: .systemBlue))
        XCTAssertEqual(dark.foreground, .black)
        XCTAssertEqual(EnvironmentValues().eControlPlacement, .automatic)
        XCTAssertTrue(EControlPlacement.automatic.usesGlass(for: .primary))
        XCTAssertTrue(EControlPlacement.automatic.usesGlass(for: .secondary))
        XCTAssertFalse(EControlPlacement.automatic.usesGlass(for: .plain))
        XCTAssertFalse(EControlPlacement.content.usesGlass(for: .primary))
        XCTAssertFalse(EControlPlacement.navigation.usesGlass(for: .secondary))
        XCTAssertFalse(EControlPlacement.floating.usesGlass(for: .plain))
    }

    func testStandardGeometryUsesPointsAndAdaptiveInsets() {
        let theme = EControlTheme.standard
        XCTAssertEqual(theme.borderWidth, 1)
        XCTAssertNotEqual(theme.colors.border, theme.colors.separator)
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
        var environment = EnvironmentValues()
        environment.eControlTheme = custom
        environment.colorScheme = .light
        XCTAssertEqual(EStatusTone.primary.color(in: environment), .purple)
        XCTAssertEqual(custom.accentPair(scheme: .dark, contrast: .increased).accent, .white)
        XCTAssertEqual(custom.accentPair(scheme: .light, contrast: .standard).accent, .purple)
    }

    func testWarningTextAndBadgeContrast() {
        let colors = EControlTheme.standard.colors
        var environment = EnvironmentValues()
        for scheme in [ColorScheme.light, .dark] {
            environment.colorScheme = scheme
            func luminance(_ color: Color) -> Double {
                let rgb = color.resolve(in: environment)
                return 0.2126 * Double(rgb.linearRed) + 0.7152 * Double(rgb.linearGreen) + 0.0722 * Double(rgb.linearBlue)
            }
            let ink = luminance(colors.warning) + 0.05
            let surface = luminance(colors.warningSurface) + 0.05
            XCTAssertGreaterThanOrEqual(max(ink, surface) / min(ink, surface), 4.5)
            XCTAssertGreaterThanOrEqual((luminance(colors.warningFill) + 0.05) / 0.05, 7)
        }
    }

    func testMenuItemUsesDangerBeforeWarningAndInheritsTintByDefault() {
        let theme = EControlTheme.standard
        let danger = EAction(Text("Delete"), systemImage: "trash", role: .destructive, tone: .warning) {}
        let warning = EAction(Text("Warn"), systemImage: "triangle-alert", tone: .warning) {}
        let ordinary = EAction(Text("Edit"), systemImage: "pencil") {}

        XCTAssertEqual(danger.tint(in: EnvironmentValues()), theme.colors.danger)
        XCTAssertEqual(warning.tint(in: EnvironmentValues()), theme.colors.warning)
        XCTAssertNil(ordinary.tint(in: EnvironmentValues()))
    }

    func testSwipeActionUsesDangerBeforeWarningAndKeepsDefaultAppearanceForOrdinaryActions() {
        let theme = EControlTheme.standard
        let danger = ESwipeAction(role: .destructive, tone: .warning, action: {}) { Text("Delete") }
        let warning = ESwipeAction(tone: .warning, action: {}) { Text("Warn") }
        let ordinary = ESwipeAction(action: {}) { Text("Edit") }

        XCTAssertEqual(danger.tint(in: EnvironmentValues()), theme.colors.danger)
        XCTAssertEqual(warning.tint(in: EnvironmentValues()), theme.colors.warning)
        XCTAssertNil(ordinary.tint(in: EnvironmentValues()))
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

    func testStandaloneIconActionsStaySquare() {
        func check<V: View>(_ view: V) {
            let size = UIHostingController(rootView: view)
                .sizeThatFits(in: CGSize(width: 320, height: 200))
            XCTAssertEqual(size.width, size.height, accuracy: 1)
            XCTAssertGreaterThanOrEqual(size.height, 44)
        }
        for placement in [EControlPlacement.automatic, .floating] {
            for symbol in ["star", "circle-check", "arrow-up-down"] {
                check(EButton("Favorite", systemImage: symbol, iconOnly: true) {}.eControlPlacement(placement))
            }
            check(EDropdown("Options", systemImage: "ellipsis") { Button("Reset") {} }.eControlPlacement(placement))
        }
    }

    func testMixedActionsFollowThemeHeightAndKeepMinimumTouchSize() {
        func measure<V: View>(_ view: V, theme: EControlTheme) -> CGSize {
            UIHostingController(rootView: view.eControlTheme(theme))
                .sizeThatFits(in: CGSize(width: 320, height: 200))
        }
        func sizes(_ theme: EControlTheme) -> [CGSize] {
            [
                measure(EButton("Add", systemImage: "plus", iconOnly: true) {}, theme: theme),
                measure(EDropdown("Options", systemImage: "ellipsis") { Button("Reset") {} }, theme: theme),
                measure(EButton("Save", systemImage: "check") {}, theme: theme),
                measure(EDropdown("Options") { Button("Reset") {} }, theme: theme),
                measure(EInput("Name", text: .constant("")), theme: theme),
                measure(EInput("Find", text: .constant(""), type: .search), theme: theme)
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

    func testFieldOverridesStayIndependentWhenActionHeightChanges() {
        var theme = EControlTheme.standard
        theme.size.field = 48
        theme.size.action = 60
        XCTAssertEqual(theme.size.field, 48)
        XCTAssertEqual(theme.size.search, 60)
        theme.size.search = 50
        theme.size.action = 64
        XCTAssertEqual(theme.size.search, 50)
        XCTAssertEqual(EControlTheme.standard.size.search, 44)
    }

    func testFeedbackRadiiFollowControlAndCardRadii() {
        var theme = EControlTheme.standard
        XCTAssertEqual(theme.radius.tag, 6)
        XCTAssertEqual(theme.radius.badge, 10)
        XCTAssertEqual(theme.radius.overlay, 24)
        XCTAssertEqual(theme.radius.compactOverlay, theme.radius.field)
        theme.radius.field = 0
        theme.radius.card = 0
        XCTAssertEqual(theme.radius.tag, 0)
        XCTAssertEqual(theme.radius.badge, 0)
        XCTAssertEqual(theme.radius.overlay, 0)
        XCTAssertEqual(theme.radius.compactOverlay, 0)
        XCTAssertEqual(theme.radius.group, 0)
    }

    func testPermissionExplanationTracksFormRowSpacing() {
        func height(_ theme: EControlTheme) -> CGFloat {
            let view = EPermissionExplanation(title: "Camera", message: "Access required",
                                              settingsTitle: "Settings", retryTitle: "Retry",
                                              openSettings: {}, retry: {})
                .eControlTheme(theme)
            return UIHostingController(rootView: view).sizeThatFits(in: CGSize(width: 340, height: 600)).height
        }
        var theme = EControlTheme.standard
        let baseline = height(theme)
        theme.spacing.formRow += 6
        XCTAssertEqual(height(theme) - baseline, 18, accuracy: 0.5)
    }

    func testMenuPickerUsesTextMenuTriggerWithOptionalSelection() {
        func size(_ view: some View) -> CGSize {
            UIHostingController(rootView: view.fixedSize())
                .sizeThatFits(in: CGSize(width: 320, height: 200))
        }
        let menu = EDropdown { Button("Other") {} } label: { Text(verbatim: "Default") }
        let picker = EDropdown("Language", selection: .constant(nil as Int?), options: [
            .init(nil, Text(verbatim: "Default")), .init(1, Text(verbatim: "Long unselected option"))
        ])
        let expected = size(menu)
        XCTAssertGreaterThan(expected.width, size(Text(verbatim: "Default")).width)
        XCTAssertEqual(size(picker.labelsHidden()).width, expected.width, accuracy: 1)
    }

    func testCustomMenuUsesSharedActionHeight() {
        func measure(_ theme: EControlTheme) -> CGSize {
            let menu = EDropdown { Button("Open", action: {}) } label: { Text("Options") }
            return UIHostingController(rootView: menu.eControlTheme(theme))
                .sizeThatFits(in: CGSize(width: 320, height: 200))
        }

        var larger = EControlTheme.standard
        larger.size.action = 64
        XCTAssertEqual(measure(.standard).height, 44, accuracy: 1)
        XCTAssertEqual(measure(larger).height, 64, accuracy: 1)
    }

    func testFloatingActionsKeepMinimumTouchTargets() {
        let group = EActionGroup {
            EButton("Settings", systemImage: "settings", iconOnly: true) {}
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
        // Lucide 的 24 单位画布保留内边距。按路径外沿（含描边）核对墨迹尺寸。
        let icons: [(String, CGFloat)] = [("pencil", 22), ("trash", 22), ("info", 22), ("plus", 16), ("x", 14)]
        for (symbol, extent) in icons {
            let icon = EIcon(symbol).eControlTheme(theme).dynamicTypeSize(.large)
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
            XCTAssertEqual(max(ink.width, ink.height) / renderer.scale, slot.width * extent / 24, accuracy: 1, symbol)
            let button = EButton("Action", systemImage: symbol, iconOnly: true) {}.eControlTheme(theme)
            let size = UIHostingController(rootView: button).sizeThatFits(in: proposal)
            if let firstButton { XCTAssertEqual(size, firstButton, symbol) }
            else { firstButton = size }
        }
    }

    func testLucideIconFollowsThemeAndDynamicType() {
        func height(_ theme: EControlTheme, _ typeSize: DynamicTypeSize) -> CGFloat {
            let icon = EIcon("circle").eControlTheme(theme).dynamicTypeSize(typeSize)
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
        let field = EInput(Text("Search"), text: .constant("query"), type: .search, clearTitle: Text("Clear"))
        XCTAssertGreaterThanOrEqual(UIHostingController(rootView: field.eControlTheme(theme))
            .sizeThatFits(in: CGSize(width: 180, height: 200)).height, 44)
    }

    func testBusySystemImageButtonKeepsItsSize() {
        func measure(isBusy: Bool) -> CGSize {
            let button = EButton("Refresh", systemImage: "refresh-cw", isBusy: isBusy) {}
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
        _ = EButton("Refresh", systemImage: "refresh-cw") { await Task.yield() }
        _ = EButton(emphasis: .primary, action: { await Task.yield() }) { Text("Sync") }
        _ = EButton("Refresh", systemImage: "refresh-cw", iconOnly: true) {}
        _ = EButton("Refresh", systemImage: "refresh-cw", iconOnly: true) { await Task.yield() }
        _ = EButton(Text("Refresh"), iconOnly: true, action: { await Task.yield() }) {
            Image(lucide: "refresh-cw")
        }
    }

    func testFeedbackCenterOnlyShowsConfiguredContacts() {
        let size = CGSize(width: 320, height: 200)
        let empty = EFeedbackCenter(contacts: []) { Text("Contact us") }
        XCTAssertEqual(UIHostingController(rootView: empty).sizeThatFits(in: size).height, 0)
        let contacts: [EFeedbackContact] = [
            .email("help@example.com"), .discord(URL(string: "https://discord.com")!),
            .qqGroup("123456789"), .wechat("AppSupport")
        ]
        let standard = EFeedbackCenter(contacts: contacts)
        let custom = EFeedbackCenter(contacts: contacts) { Text("Contact us") }
        XCTAssertGreaterThan(UIHostingController(rootView: standard).sizeThatFits(in: size).height, 0)
        XCTAssertGreaterThan(UIHostingController(rootView: custom).sizeThatFits(in: size).height, 0)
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
        XCTAssertGreaterThan(UIHostingController(rootView: ECopyButton("value", title: "Copy", confirmation: "Copied"))
            .sizeThatFits(in: size).height, 0)
    }

    func testBusyIconPreservesGeometry() {
        func size<V: View>(_ view: V) -> CGSize {
            UIHostingController(rootView: view)
                .sizeThatFits(in: CGSize(width: 320, height: 200))
        }
        let normal = EButton("Add", systemImage: "plus", iconOnly: true) {}
        let busy = EButton("Add", systemImage: "plus", iconOnly: true, isBusy: true) {}
        XCTAssertEqual(size(normal), size(busy))
    }

    func testToastIsCompactAndGrowsWithoutClippingForAccessibility() {
        let toast = EToastCenter()
        toast.show("Copied")
        let proposal = CGSize(width: 343, height: 500)
        let short = UIHostingController(rootView: EToast(toast)).sizeThatFits(in: proposal)
        XCTAssertGreaterThan(short.height, 0)
        XCTAssertLessThan(short.width, 180)
        XCTAssertLessThan(short.height, 60)
        let solid = UIHostingController(rootView: EToast(toast).eControlPlacement(.content))
            .sizeThatFits(in: proposal)
        XCTAssertEqual(solid, short)
        toast.show(verbatim: String(repeating: "Long feedback. ", count: 4), tone: .error, systemImage: "wifi-off")
        let long = UIHostingController(rootView: EToast(toast)).sizeThatFits(in: proposal)
        let large = UIHostingController(rootView: EToast(toast).environment(\.dynamicTypeSize, .accessibility3))
            .sizeThatFits(in: proposal)
        XCTAssertGreaterThan(long.height, short.height)
        XCTAssertGreaterThan(large.height, long.height)
        XCTAssertLessThanOrEqual(large.width, proposal.width + 1)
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
        let single = UIHostingController(rootView: EInput(Text("Command"), text: value))
            .sizeThatFits(in: proposal)
        let multiple = UIHostingController(rootView: EInput(Text("Command"), text: value, axis: .vertical)
            .lineLimit(1...4))
            .sizeThatFits(in: proposal)
        XCTAssertGreaterThan(multiple.height, single.height)
    }

    private func measuredForm(width: CGFloat, typeSize: DynamicTypeSize) -> CGSize {
        let view = VStack {
            EField(Text("A long field title that must remain readable"), error: Text("A long validation error remains readable and does not discard the current value.")) {
                EInput(Text("Title"), text: .constant("  original text  "), isInvalid: true)
            }
            ESettingsRow.toggle(Text("Preference"), detail: Text("A long explanation that grows with the preferred text size"), isOn: .constant(true))
        }
        .environment(\.dynamicTypeSize, typeSize)
        let host = UIHostingController(rootView: view)
        return host.sizeThatFits(in: CGSize(width: width, height: .greatestFiniteMagnitude))
    }
}

#endif
