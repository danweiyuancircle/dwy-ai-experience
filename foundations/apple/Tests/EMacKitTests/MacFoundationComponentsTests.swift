#if os(macOS)
import AppKit
import SwiftUI
import XCTest
@testable import EMacKit

@MainActor
final class MacFoundationComponentsTests: XCTestCase {
    func testSettingsRowUsesThemeWithoutOverridingExplicitForeground() throws {
        var theme = EControlTheme.standard
        theme.colors.text = Color(.sRGB, red: 1, green: 0, blue: 0)
        for scheme in [ColorScheme.light, .dark] {
            let sample = ESettingsRow.custom {
                HStack(spacing: 0) {
                    Rectangle()
                    Rectangle().foregroundStyle(Color(.sRGB, red: 0, green: 0, blue: 1))
                }.frame(width: 40, height: 36)
            } control: { EmptyView() }
            .frame(width: 100)
            .eControlTheme(theme)
            .environment(\.colorScheme, scheme)
            let bitmap = NSBitmapImageRep(cgImage: try XCTUnwrap(ImageRenderer(content: sample).cgImage))
            let inherited = try XCTUnwrap(bitmap.colorAt(x: 10, y: 10)?.usingColorSpace(.sRGB))
            let explicit = try XCTUnwrap(bitmap.colorAt(x: 30, y: 10)?.usingColorSpace(.sRGB))
            XCTAssertGreaterThan(inherited.redComponent - inherited.greenComponent, 0.7)
            XCTAssertGreaterThan(explicit.blueComponent - explicit.redComponent, 0.7)
        }
    }

    func testFeedbackIconResolvesBrandAndThemeAtDisplayTime() {
        var colors = ESemanticColors()
        let email = EFeedbackContact.email("help@example.org")
        colors.accent = .purple
        colors.onAccent = .yellow
        XCTAssertEqual(email.iconColors(colors).background, .purple)
        XCTAssertEqual(email.iconColors(colors).foreground, .yellow)
        colors.accent = .orange
        XCTAssertEqual(email.iconColors(colors).background, .orange)
        XCTAssertEqual(EFeedbackContact.wechat("example").iconColors(colors).background, .green)
    }

    func testCardBorderOccupiesOnePointAtEveryScale() throws {
        var theme = EControlTheme.standard
        XCTAssertEqual(theme.borderWidth, 1)
        theme.colors.surface = .white
        theme.colors.border = .black
        for scale in [1, 2, 3] {
            let card = ECard { Color.clear.frame(height: 24) }
                .frame(width: 100)
                .eControlTheme(theme)
                .environment(\.displayScale, CGFloat(scale))
            let renderer = ImageRenderer(content: card)
            renderer.scale = CGFloat(scale)
            let bitmap = NSBitmapImageRep(cgImage: try XCTUnwrap(renderer.cgImage))
            for x in 0...scale {
                let sample = try XCTUnwrap(bitmap.colorAt(x: x, y: bitmap.pixelsHigh / 2)?.usingColorSpace(.sRGB))
                XCTAssertEqual(sample.redComponent, x < scale ? 0 : 1, accuracy: 0.01)
            }
        }
    }

    func testTaskActionsSitBelowTheProgress() {
        let view = EProgress("Loading") {
            Color.clear.frame(width: 180, height: 70)
        }
        let size = NSHostingView(rootView: view).fittingSize
        XCTAssertEqual(size.width, 180, accuracy: 1)
        XCTAssertGreaterThan(size.height, 70)
    }

    func testSheetHeaderOwnsIconPlacementEvenWhenAnActionRequestsToolbar() {
        var theme = EControlTheme.standard
        theme.actionHeight = 40
        theme.chromeIconSide = 24
        let copy = EButton("Copy", systemImage: "copy", iconOnly: true) {}
            .eControlPlacement(.toolbar)
        let header = EBusinessSheetHeader(onClose: nil) { copy }.eControlTheme(theme)
        let close = EBusinessSheetHeader(onClose: {}) { EmptyView() }.eControlTheme(theme)
        let size = NSHostingView(rootView: header).fittingSize
        XCTAssertEqual(size, NSHostingView(rootView: close).fittingSize)
        XCTAssertEqual(size.height, theme.compactActionHeight + 2 * theme.spacing.controlGroup, accuracy: 1)
        XCTAssertEqual(NSHostingView(rootView: copy.eControlTheme(theme)).fittingSize.height, theme.chromeIconSide, accuracy: 1)
    }

    func testIconActionsUseTheSameButtonAndGlyphSlots() {
        var theme = EControlTheme.standard
        theme.iconSide = 30
        theme.iconGlyph = 15
        for name in ["pencil", "trash", "info", "plus", "x"] {
            let button = EButton("Action", systemImage: name, iconOnly: true) {}.eControlTheme(theme)
            XCTAssertEqual(NSHostingView(rootView: button).fittingSize, CGSize(width: 30, height: 30))
            XCTAssertEqual(NSHostingView(rootView: EDropdown("Action", systemImage: name) { Button("Choose") {} }.eControlTheme(theme)).fittingSize,
                           CGSize(width: 30, height: 30))
            let icon = EIcon(name).eControlTheme(theme)
            XCTAssertEqual(NSHostingView(rootView: icon).fittingSize, CGSize(width: 15, height: 15))
        }
        let add = EButton("Add", systemImage: "plus", iconOnly: true) {}.eControlPlacement(.toolbar)
        XCTAssertEqual(NSHostingView(rootView: add).fittingSize, CGSize(width: 26, height: 26))
        for placement in [EControlPlacement.content, .toolbar] {
            let close = ESheetCloseButton(Text("Close")) {}.eControlPlacement(placement).eControlTheme(theme)
            let add = EButton("Add", systemImage: "plus", iconOnly: true) {}.eControlPlacement(placement).eControlTheme(theme)
            XCTAssertEqual(NSHostingView(rootView: close).fittingSize, NSHostingView(rootView: add).fittingSize)
        }
    }

    func testLucideInkPreservesViewBoxInsetsWithoutStretching() throws {
        let theme = EControlTheme.standard
        // Lucide 的 24 点画布保留图形各自的留白，以下为含 2 点描边的最长边。
        let inkSides: [String: CGFloat] = ["pencil": 22, "trash": 22, "info": 22, "plus": 16, "x": 14]
        for placement in [EControlPlacement.content, .toolbar] {
            let glyphSide = placement == .toolbar ? theme.toolbarGlyph : theme.iconGlyph
            for (name, inkSide) in inkSides {
                let icon = EButton(Text("Action"), iconOnly: true, action: {}) {
                    EIcon(name).foregroundStyle(.red)
                }.eControlPlacement(placement).eControlTheme(theme)
                    .environment(\.colorScheme, .light)
                    .frame(width: 46, height: 46).background(.white)
                let host = NSHostingView(rootView: icon)
                let window = NSWindow(contentRect: CGRect(origin: .zero, size: host.fittingSize),
                                      styleMask: .borderless, backing: .buffered, defer: false)
                window.contentView = host
                host.layoutSubtreeIfNeeded()
                window.display()
                let bitmap = try XCTUnwrap(host.bitmapImageRepForCachingDisplay(in: host.bounds))
                host.cacheDisplay(in: host.bounds, to: bitmap)
                let scale = CGFloat(bitmap.pixelsWide) / host.bounds.width
                // 在图标与触点边缘之间取样，默认状态应透出宿主背景。
                let y = bitmap.pixelsHigh / 2
                let background = try XCTUnwrap(bitmap.colorAt(x: 1, y: y))
                let edge = bitmap.pixelsWide / 2 + Int(10 * scale)
                XCTAssertEqual(bitmap.colorAt(x: edge, y: y), background, "\(placement) \(name)")
                var ink = CGRect.null
                for y in 0..<bitmap.pixelsHigh {
                    for x in 0..<bitmap.pixelsWide {
                        if let color = bitmap.colorAt(x: x, y: y)?.usingColorSpace(.sRGB),
                           color.alphaComponent > 0.9, color.redComponent - color.greenComponent > 0.15 {
                            ink = ink.union(CGRect(x: x, y: y, width: 1, height: 1))
                        }
                    }
                }
                XCTAssertFalse(ink.isNull, name)
                XCTAssertEqual(max(ink.width, ink.height) / scale, glyphSide * inkSide / 24, accuracy: 1, name)
                XCTAssertEqual(ink.midX / scale, host.bounds.midX, accuracy: 1, name)
                XCTAssertEqual(ink.midY / scale, host.bounds.midY, accuracy: 1, name)
            }
        }
    }

    func testAsyncButtonAndIconActionCompileBesideSyncOverloads() {
        // 同名重载不能让既有同步调用产生歧义，异步闭包也不需要显式标注。
        _ = EButton("Save") {}
        _ = EButton("Refresh") { await Task.yield() }
        _ = EButton("Refresh", systemImage: "refresh-cw") { await Task.yield() }
        _ = EButton(emphasis: .primary, action: { await Task.yield() }) { Text("Sync") }
        _ = EButton("Refresh", systemImage: "refresh-cw", iconOnly: true) {}
        _ = EButton("Refresh", systemImage: "refresh-cw", iconOnly: true) { await Task.yield() }
        _ = EButton(Text("Refresh"), iconOnly: true, action: { await Task.yield() }) { Image(lucide: "refresh-cw") }
    }

    func testShareAndCopyActionsBuildFromPublicAPI() {
        let file = ESharedFile(fileName: "logs.txt") { Data("log".utf8) }
        let views: [NSView] = [
            NSHostingView(rootView: EShareButton("Share", url: URL(string: "https://example.com")!)),
            NSHostingView(rootView: EShareButton("Share logs", file: file, emphasis: .primary)),
            NSHostingView(rootView: ECopyButton("value", title: "Copy", confirmation: "Copied")),
        ]
        for view in views { XCTAssertGreaterThan(view.fittingSize.width, 0) }
    }

    func testToastStateIconsAndIdentity() {
        let toast = EToastCenter()
        toast.show("Done")
        let first = toast.message?.id
        XCTAssertEqual(toast.message?.tone, .neutral)
        XCTAssertEqual(toast.message?.systemImage, "info")
        toast.show("Done", tone: .warning, systemImage: "trash")
        XCTAssertNotEqual(first, toast.message?.id)
        XCTAssertEqual(toast.message?.tone, .warning)
        XCTAssertEqual(toast.message?.systemImage, "trash")
        XCTAssertEqual(EStatusTone.allCases.map(\.symbolName),
                       ["info", "info", "circle-check", "triangle-alert", "circle-alert"])
        toast.show("Deleted", tone: .error, systemImage: "trash")
        XCTAssertEqual(toast.message?.systemImage, "trash")
        XCTAssertEqual(toast.message?.tone.color(.init()), ESemanticColors().danger)
        toast.dismiss()
        XCTAssertNil(toast.message)
    }

    func testOldTimerCannotDismissReplacement() async throws {
        let toast = EToastCenter()
        toast.show("Saved")
        let first = try XCTUnwrap(toast.message)
        toast.show("Saved")
        await toast.expire(id: first.id, after: .zero)
        let latest = try XCTUnwrap(toast.message)
        XCTAssertNotEqual(latest.id, first.id)
        await toast.expire(id: latest.id, after: .zero)
        XCTAssertNil(toast.message)
    }

    func testVerbatimToastDoesNotTranslateTextThatMatchesAResourceKeyAndPreservesWarningTone() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString).appendingPathExtension("bundle")
        let language = root.appendingPathComponent("zh-Hans.lproj")
        try FileManager.default.createDirectory(at: language, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        try "\"Saved\" = \"已保存\";".write(to: language.appendingPathComponent("Localizable.strings"),
                                                     atomically: true, encoding: .utf8)
        let resource = LocalizedStringResource("Saved", bundle: .atURL(root))
        let localized = EToastMessage(resource, tone: .success)
        let verbatim = EToastMessage(verbatim: "Saved", tone: .warning)
        XCTAssertEqual(localized.announcement(locale: Locale(identifier: "zh-Hans")), "已保存")
        XCTAssertEqual(verbatim.announcement(locale: Locale(identifier: "zh-Hans")), "Saved")
        XCTAssertEqual(verbatim.title, .verbatim("Saved"))
        XCTAssertEqual(verbatim.tone, .warning)
        XCTAssertEqual(verbatim.systemImage, "triangle-alert")
    }

    func testToastAnnouncementPreservesBundleInterpolationAndInjectedLocale() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString).appendingPathExtension("bundle")
        let language = root.appendingPathComponent("zh-Hans.lproj")
        try FileManager.default.createDirectory(at: language, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        try "\"Transferred %@\" = \"已传输 %@\";".write(to: language.appendingPathComponent("Localizable.strings"),
                                                                     atomically: true, encoding: .utf8)
        let resource = LocalizedStringResource("Transferred \("文件")", locale: Locale(identifier: "en"), bundle: .atURL(root))
        let message = EToastMessage(resource)
        XCTAssertEqual(message.announcement(locale: Locale(identifier: "zh-Hans")), "已传输 文件")
    }

    func testProgressRejectsInvalidExternalValuesInsteadOfClamping() {
        for value in [Double.nan, .infinity, -.infinity, -0.01, 1.01] {
            XCTAssertNil(EProgressValue(value))
        }
        XCTAssertEqual(EProgressValue(0)?.fraction, 0)
        XCTAssertEqual(EProgressValue(1)?.fraction, 1)
        XCTAssertEqual(EProgressValue(0.4)?.fraction, 0.4)
    }

    func testGlobalControlSizeKeepsOverridesAcrossDensityChanges() {
        var theme = EControlTheme.standard.applyingDensity(.compact)
        theme.size.action = 44
        XCTAssertEqual(theme.actionHeight, 40)
        XCTAssertEqual(theme.fieldHeight, 40)
        XCTAssertEqual(theme.searchHeight, 40)
        XCTAssertEqual(theme.tabHeight, 36)
        theme.fieldHeight = 35
        theme.size.action = 48
        let standard = theme.applyingDensity(.standard)
        XCTAssertEqual(standard.fieldHeight, 39)
        XCTAssertEqual(standard.searchHeight, 48)
        XCTAssertEqual(standard.applyingDensity(.compact).fieldHeight, 35)
        theme.fieldRadius = 0
        XCTAssertEqual(theme.badgeRadius, 0)
        XCTAssertEqual(theme.tagRadius, 0)
        XCTAssertEqual(theme.cardRadius, 12)
    }

    func testDensityPreservesBrandAndType() {
        let base = EControlTheme(accent: .purple)
        let compact = base.applyingDensity(.compact)
        let comfortable = base.applyingDensity(.comfortable)
        XCTAssertEqual(compact.fieldHeight, 32)
        XCTAssertEqual(comfortable.fieldHeight, 40)
        XCTAssertEqual(compact.applyingDensity(.standard).spacing.group, base.spacing.group)
        XCTAssertLessThan(compact.spacing.section, comfortable.spacing.section)
        XCTAssertEqual(compact.accent, .purple)
        XCTAssertEqual(comfortable.typography.nativeBodySize, base.typography.nativeBodySize)
    }

    func testCustomAccentKeepsForegroundReadableAndStatusIndependent() {
        var theme = EControlTheme.standard
        for color in [Color.black, .white, Color(nsColor: .systemIndigo), Color(nsColor: .controlAccentColor)] {
            theme.accent = color
            XCTAssertGreaterThanOrEqual(contrast(theme.accent, theme.colors.onAccent), 4.5)
            XCTAssertEqual(theme.colors.warning, EControlTheme.standard.colors.warning)
        }
    }

    func testDefaultThemeMatchesMacGeometryAndDynamicBrandContrast() {
        let theme = EControlTheme()
        XCTAssertEqual(theme.colors.accent, EControlTheme.standard.colors.accent)
        XCTAssertEqual(theme.colors.onAccent, EControlTheme.standard.colors.onAccent)
        XCTAssertEqual(theme.iconSide, 28)
        XCTAssertEqual(theme.chromeIconSide, 26)
        XCTAssertEqual(theme.toolbarGlyph, 13)
        XCTAssertEqual(theme.fieldHeight, 36)
        XCTAssertEqual(theme.searchHeight, 36)
        XCTAssertEqual(theme.fieldRadius, 9)
        XCTAssertEqual(theme.tagRadius, 6)
        XCTAssertEqual(theme.cardRadius, 12)
        XCTAssertEqual(theme.iconGlyph, 16)
        XCTAssertEqual(theme.spacing.cardInset, 14)
        XCTAssertEqual(theme.typography.nativeBodySize, NSFont.preferredFont(forTextStyle: .body).pointSize)
        XCTAssertEqual(theme.typography.body, .body)
        XCTAssertEqual(theme.typography.secondary, .subheadline)
        XCTAssertEqual(theme.typography.caption, .caption)
        XCTAssertEqual(theme.typography.monospaced, .body.monospaced())
        for name in [NSAppearance.Name.aqua, .darkAqua, .accessibilityHighContrastAqua, .accessibilityHighContrastDarkAqua] {
            let colors = ESemanticColors(appearance: name)
            let increasedContrast = name == .accessibilityHighContrastAqua || name == .accessibilityHighContrastDarkAqua
            let isDark = name == .darkAqua || name == .accessibilityHighContrastDarkAqua
            if increasedContrast {
                XCTAssertGreaterThanOrEqual(contrast(colors.border, colors.surface), 3)
            }
            var systemAccent = Color.clear
            NSAppearance(named: name)!.performAsCurrentDrawingAppearance {
                if name == .aqua {
                    XCTAssertEqual(rgb(colors.background), 0xF5F5F7)
                    XCTAssertEqual(rgb(colors.canvas), 0xF5F5F7)
                    XCTAssertEqual(rgb(colors.surface), 0xFFFFFF)
                    XCTAssertEqual(rgb(colors.elevatedSurface), 0xFFFFFF)
                    XCTAssertEqual(rgb(colors.sidebarSurface), 0xF0F4F8)
                    XCTAssertEqual(rgb(colors.selection), 0x3282E6)
                    let selected = NSColor(colors.sidebarSurface).blended(withFraction: 0.20, of: NSColor(colors.selection))!
                    XCTAssertGreaterThanOrEqual(contrast(colors.text, Color(nsColor: selected)), 4.5)
                    XCTAssertGreaterThanOrEqual(contrast(colors.secondaryText, colors.sidebarSurface), 4.5)
                    XCTAssertEqual(rgb(colors.text), 0x20262C)
                    XCTAssertEqual(rgb(colors.secondaryText), 0x64707B)
                    XCTAssertEqual(rgb(colors.separator), 0xE8EBEF)
                    XCTAssertEqual(rgb(colors.border), rgb(Color(nsColor: .separatorColor)))
                    XCTAssertEqual(rgb(colors.onAccent), 0xFFFFFF)
                    return
                }
                XCTAssertEqual(rgb(colors.background), increasedContrast ? rgb(Color(nsColor: .windowBackgroundColor)) : 0x1E1E20)
                XCTAssertEqual(rgb(colors.surface), increasedContrast ? rgb(Color(nsColor: .textBackgroundColor)) : 0x2C2C2E)
                XCTAssertEqual(rgb(colors.elevatedSurface), rgb(Color(nsColor: .controlBackgroundColor)))
                XCTAssertEqual(rgb(colors.canvas), increasedContrast ? rgb(Color(nsColor: .windowBackgroundColor)) : 0x1E1E20)
                XCTAssertEqual(rgb(colors.text), rgb(Color(nsColor: .labelColor)))
                if !increasedContrast {
                    XCTAssertEqual(rgb(colors.separator), rgb(Color(nsColor: .separatorColor)))
                    XCTAssertEqual(rgb(colors.border), rgb(Color(nsColor: .separatorColor)))
                }
                systemAccent = Color(nsColor: NSColor.systemBlue.usingColorSpace(.sRGB)!)
            }
            XCTAssertEqual(rgb(colors.accent), increasedContrast
                           ? (isDark ? 0x93C5FD : 0x1E40AF)
                           : (isDark ? rgb(systemAccent) : 0x076BE3))
            let minimum = increasedContrast ? 7.0 : 4.5
            XCTAssertEqual(rgb(colors.warning), increasedContrast
                           ? (isDark ? 0xFFE082 : 0x654000)
                           : (isDark ? 0xFBBF24 : 0xB45309))
            XCTAssertEqual(rgb(colors.warningFill), isDark ? (increasedContrast ? 0xFFB340 : 0xFF9F0A) : 0xFF9500)
            XCTAssertGreaterThanOrEqual(contrast(colors.warning, colors.warningSurface), minimum)
            XCTAssertGreaterThanOrEqual(contrast(.black, colors.warningFill), minimum)
            XCTAssertEqual(rgb(colors.danger), increasedContrast
                           ? (isDark ? 0xFDA4AF : 0x991B1B)
                           : (isDark ? 0xFF6C78 : 0xC3313E))
            XCTAssertGreaterThanOrEqual(contrast(colors.accent, colors.onAccent), minimum)
            for foreground in [colors.text, colors.secondaryText, colors.tertiaryText, colors.success, colors.warning, colors.danger] {
                for background in [colors.background, colors.surface, colors.elevatedSurface, colors.canvas] {
                    XCTAssertGreaterThanOrEqual(contrast(foreground, background), minimum, "\(name.rawValue)")
                }
            }
            if increasedContrast {
                XCTAssertGreaterThanOrEqual(contrast(colors.separator, colors.surface), 3)
            }
        }
    }

    func testSharedColorsResolveUsingAppKitEffectiveAppearance() {
        let dynamic = EControlTheme.standard.colors
        let roles: [KeyPath<ESemanticColors, Color>] = [\.background, \.surface, \.elevatedSurface, \.secondaryText, \.separator, \.accent, \.danger]
        for name in [NSAppearance.Name.aqua, .darkAqua] {
            NSAppearance(named: name)!.performAsCurrentDrawingAppearance {
                let resolved = ESemanticColors(appearance: NSAppearance.currentDrawing().name)
                for role in roles {
                    XCTAssertEqual(rgb(dynamic[keyPath: role]), rgb(resolved[keyPath: role]))
                }
            }
        }
    }

    func testIconButtonFeedbackUsesThemeAndPressTakesPriority() {
        var colors = EControlTheme.standard.colors
        XCTAssertEqual(colors.pressed, colors.text.opacity(0.12))
        colors.hover = .mint
        colors.text = .purple
        XCTAssertEqual(colors.buttonFeedback(hovering: false, pressed: false), .clear)
        XCTAssertEqual(colors.buttonFeedback(hovering: false, focused: true, pressed: false), .mint)
        XCTAssertEqual(colors.buttonFeedback(hovering: true, pressed: false), .mint)
        XCTAssertEqual(colors.buttonFeedback(hovering: true, pressed: true), Color.purple.opacity(0.12))
        colors.pressed = .indigo
        XCTAssertEqual(colors.buttonFeedback(hovering: false, focused: true, pressed: true), .indigo)
        colors.text = .orange
        XCTAssertEqual(colors.buttonFeedback(hovering: false, pressed: true), .indigo)
        XCTAssertEqual(colors.buttonFeedback(hovering: true, pressed: true), .indigo)
        XCTAssertEqual(colors.buttonFeedback(hovering: true, pressed: false), .mint)
    }

    func testHoverIsIndependentOfAccentAndSupportsOverrides() {
        var theme = EControlTheme.standard
        theme.accent = .purple
        XCTAssertEqual(theme.colors.hover, Color.primary.opacity(0.07))
        theme.colors.hover = .mint
        theme.accent = .orange
        XCTAssertEqual(theme.colors.hover, .mint)
        XCTAssertEqual(EnvironmentValues().eControlTheme.colors.accent, EControlTheme.standard.colors.accent)
    }

    func testSelectedRowRendersSelectionIndependentlyOfBrandAndHover() throws {
        _ = NSApplication.shared
        for scheme in [ColorScheme.light, .dark] {
            var theme = EControlTheme.standard
            theme.accent = .purple
            theme.colors.selection = .green
            theme.colors.hover = .red
            let renderer = ImageRenderer(content: HStack(spacing: 0) {
                EItemRow(isSelected: true) { Color.clear.frame(height: 12) }.frame(width: 100)
                theme.colors.selection.opacity(0.20).frame(width: 100)
                EItemRow { Color.clear.frame(height: 12) }.frame(width: 100)
            }.background(theme.colors.background).eControlTheme(theme).environment(\.colorScheme, scheme))
            let image = try XCTUnwrap(renderer.cgImage)
            let bitmap = NSBitmapImageRep(cgImage: image)
            let y = image.height / 2
            let selected = try XCTUnwrap(bitmap.colorAt(x: 50, y: y))
            XCTAssertEqual(selected, bitmap.colorAt(x: 150, y: y))
            XCTAssertNotEqual(selected, bitmap.colorAt(x: 250, y: y))
        }
    }

    func testSharedCardRendersLightDarkAndInjectedSurface() throws {
        _ = NSApplication.shared
        let standard = EControlTheme.standard
        var custom = standard
        custom.colors.surface = Color(red: 0, green: 0, blue: 1)
        let samples: [(ColorScheme, EControlTheme, Color)] = [
            (.light, standard, ESemanticColors(appearance: .aqua).surface),
            (.dark, standard, ESemanticColors(appearance: .darkAqua).surface),
            (.dark, custom, custom.colors.surface),
        ]
        for (scheme, theme, expected) in samples {
            // 用同一张图的参考色消除显示色域和渲染色域的换算差异。
            let renderer = ImageRenderer(content: HStack(spacing: 0) {
                ECard { Color.clear.frame(height: 36) }.frame(width: 120)
                expected.frame(width: 120, height: 60)
            }.eControlTheme(theme).environment(\.colorScheme, scheme))
            let image = try XCTUnwrap(renderer.cgImage)
            let bitmap = NSBitmapImageRep(cgImage: image)
            let card = try XCTUnwrap(bitmap.colorAt(x: image.width / 4, y: image.height / 2))
            let swatch = try XCTUnwrap(bitmap.colorAt(x: image.width * 3 / 4, y: image.height / 2))
            XCTAssertEqual(card, swatch)
        }
    }

    func testCardFeedbackCoversCenterAndEdgesWithoutChangingInsets() throws {
        var theme = EControlTheme.standard
        theme.colors.surface = .white
        theme.accent = .blue
        theme.spacing.controlGroup = 16
        let content = Color.clear.frame(width: 72, height: 36)
        let plain = ECard { content }.eControlTheme(theme)
        let button = ECard(action: {}) { content }.eControlTheme(theme)
        XCTAssertEqual(NSHostingView(rootView: plain.fixedSize()).fittingSize,
                       NSHostingView(rootView: button.fixedSize()).fittingSize)

        let renderer = ImageRenderer(content: HStack(spacing: 0) {
            plain.frame(width: 120)
            button.eActionSelected(true).frame(width: 120)
        })
        renderer.scale = 1
        let image = try XCTUnwrap(renderer.cgImage)
        let bitmap = NSBitmapImageRep(cgImage: image)
        let y = image.height / 2
        let center = try XCTUnwrap(bitmap.colorAt(x: 180, y: y))
        XCTAssertNotEqual(center, bitmap.colorAt(x: 60, y: y))
        XCTAssertEqual(center, bitmap.colorAt(x: 124, y: y))
        XCTAssertEqual(center, bitmap.colorAt(x: 235, y: y))
    }

    func testPublicCompositionsKeepLongMessagesAndActionsMeasurable() {
        _ = NSApplication.shared
        let host = NSHostingView(rootView: VStack {
            ECard {
                ESettingsRow.custom("A long localized setting title", detail: Text("Description can wrap across lines")) {
                    EToggle("Enabled", isOn: .constant(true))
                }
                ELabelValue("Value", value: Text(verbatim: "User original text"))
            }
            ETag("Failure", tone: .error, icon: "circle-alert")
            EStateView(.empty, title: "Empty") { EButton("Add") {} }
            EProgress("Transferring", progress: 0.4) { EButton("Cancel") {} }
            EToggle("Remember", isOn: .constant(false), style: .checkbox)
        }.frame(width: 280))
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 280, height: 1000),
                              styleMask: [.titled], backing: .buffered, defer: false)
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        XCTAssertGreaterThan(host.fittingSize.height, 200)
        XCTAssertTrue(host.fittingSize.height.isFinite)
    }

    private func rgb(_ color: Color) -> UInt32 {
        let resolved = NSColor(color).usingColorSpace(.sRGB)!
        return [resolved.redComponent, resolved.greenComponent, resolved.blueComponent].reduce(0) {
            ($0 << 8) | UInt32(($1 * 255).rounded())
        }
    }

    private func contrast(_ foreground: Color, _ background: Color) -> Double {
        let ink = NSColor(foreground).usingColorSpace(.sRGB)!
        let surface = NSColor(background).usingColorSpace(.sRGB)!
        let composited = surface.blended(withFraction: ink.alphaComponent, of: ink.withAlphaComponent(1))!
        let a = luminance(Color(nsColor: composited)), b = luminance(background)
        return (max(a, b) + 0.05) / (min(a, b) + 0.05)
    }

    private func luminance(_ swiftUIColor: Color) -> Double {
        let color = NSColor(swiftUIColor).usingColorSpace(.sRGB)!
        func linear(_ value: Double) -> Double { value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4) }
        return 0.2126 * linear(color.redComponent) + 0.7152 * linear(color.greenComponent) + 0.0722 * linear(color.blueComponent)
    }
}
#endif
