#if os(macOS)
import AppKit
import SwiftUI
import XCTest
@testable import EMacUI

@MainActor
final class MacFoundationComponentsTests: XCTestCase {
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

    func testIconActionsUseTheSameButtonAndGlyphSlots() {
        var theme = EControlTheme.standard
        theme.iconSide = 30
        theme.iconGlyph = 15
        for name in ["pencil", "trash", "info.circle", "plus", "xmark"] {
            let button = EButton("Action", systemImage: name, iconOnly: true) {}.eControlTheme(theme)
            XCTAssertEqual(NSHostingView(rootView: button).fittingSize, CGSize(width: 30, height: 30))
            XCTAssertEqual(NSHostingView(rootView: EMenu("Action", systemImage: name) { Button("Choose") {} }.eControlTheme(theme)).fittingSize,
                           CGSize(width: 30, height: 30))
            let icon = EIcon(systemName: name).eControlTheme(theme)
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

    func testSymbolInkFitsTheSameSquareWithoutStretching() throws {
        let theme = EControlTheme.standard
        for placement in [EControlPlacement.content, .toolbar] {
            let glyphSide = placement == .toolbar ? theme.toolbarGlyph : theme.iconGlyph
            for name in ["pencil", "trash", "info.circle", "plus", "xmark"] {
                let icon = EButton(Text("Action"), iconOnly: true, action: {}) {
                    EIcon(systemName: name).foregroundStyle(.red)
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
                XCTAssertEqual(max(ink.width, ink.height) / scale, glyphSide, accuracy: 1, name)
                XCTAssertEqual(ink.midX / scale, host.bounds.midX, accuracy: 1, name)
                XCTAssertEqual(ink.midY / scale, host.bounds.midY, accuracy: 1, name)
            }
        }
    }

    func testAsyncButtonAndIconActionCompileBesideSyncOverloads() {
        // 同名重载不能让既有同步调用产生歧义，异步闭包也不需要显式标注。
        _ = EButton("Save") {}
        _ = EButton("Refresh") { await Task.yield() }
        _ = EButton("Refresh", systemImage: "arrow.clockwise") { await Task.yield() }
        _ = EButton(emphasis: .primary, action: { await Task.yield() }) { Text("Sync") }
        _ = EButton("Refresh", systemImage: "arrow.clockwise", iconOnly: true) {}
        _ = EButton("Refresh", systemImage: "arrow.clockwise", iconOnly: true) { await Task.yield() }
        _ = EButton(Text("Refresh"), iconOnly: true, action: { await Task.yield() }) { Image(systemName: "arrow.clockwise") }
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
        XCTAssertEqual(toast.message?.systemImage, "info.circle")
        toast.show("Done", tone: .warning, systemImage: "trash")
        XCTAssertNotEqual(first, toast.message?.id)
        XCTAssertEqual(toast.message?.tone, .warning)
        XCTAssertEqual(toast.message?.systemImage, "trash")
        XCTAssertEqual(EStatusTone.allCases.map(\.symbolName),
                       ["info.circle", "checkmark.circle", "exclamationmark.triangle", "exclamationmark.circle"])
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
        XCTAssertEqual(verbatim.systemImage, "exclamationmark.triangle")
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

    func testDensityPreservesBrandAndType() {
        let base = EControlTheme(accent: .purple)
        let compact = base.applyingDensity(.compact)
        let comfortable = base.applyingDensity(.comfortable)
        XCTAssertEqual(compact.fieldHeight, 24)
        XCTAssertEqual(comfortable.fieldHeight, 32)
        XCTAssertEqual(compact.applyingDensity(.standard).spacing.group, base.spacing.group)
        XCTAssertLessThan(compact.spacing.section, comfortable.spacing.section)
        XCTAssertEqual(compact.accent, .purple)
        XCTAssertEqual(comfortable.typography.nativeBodySize, 13)
    }

    func testDefaultThemeMatchesMacGeometryAndDynamicBrandContrast() {
        let theme = EControlTheme()
        XCTAssertEqual(theme.colors.accent, EControlTheme.standard.colors.accent)
        XCTAssertEqual(theme.colors.onAccent, EControlTheme.standard.colors.onAccent)
        XCTAssertEqual(theme.iconSide, 28)
        XCTAssertEqual(theme.chromeIconSide, 26)
        XCTAssertEqual(theme.toolbarGlyph, 13)
        XCTAssertEqual(theme.fieldHeight, 28)
        XCTAssertEqual(theme.searchHeight, 36)
        XCTAssertEqual(theme.fieldRadius, 8)
        XCTAssertEqual(theme.cardRadius, 8)
        XCTAssertEqual(theme.typography.nativeBodySize, 13)
        XCTAssertEqual(theme.typography.body, .system(size: 13))
        XCTAssertEqual(theme.typography.secondary, .system(size: 11))
        for name in [NSAppearance.Name.aqua, .darkAqua, .accessibilityHighContrastAqua, .accessibilityHighContrastDarkAqua] {
            let colors = ESemanticColors(appearance: name)
            let increasedContrast = name == .accessibilityHighContrastAqua || name == .accessibilityHighContrastDarkAqua
            let isDark = name == .darkAqua || name == .accessibilityHighContrastDarkAqua
            XCTAssertEqual(rgb(colors.background), isDark ? 0x0A0A0B : 0xFAFAFA)
            XCTAssertEqual(rgb(colors.surface), isDark ? 0x18181B : 0xFFFFFF)
            if increasedContrast {
                XCTAssertGreaterThanOrEqual(contrast(colors.border, colors.surface), 3)
            } else {
                XCTAssertEqual(rgb(colors.border), isDark ? 0x3A3A40 : 0xDEDEE3)
            }
            XCTAssertEqual(rgb(colors.elevatedSurface), isDark ? 0x1F1F23 : 0xFFFFFF)
            var systemAccent = Color.clear
            NSAppearance(named: name)!.performAsCurrentDrawingAppearance {
                systemAccent = Color(nsColor: NSColor.controlAccentColor.usingColorSpace(.sRGB)!)
            }
            XCTAssertEqual(rgb(colors.accent), increasedContrast
                           ? (isDark ? 0x93C5FD : 0x1E40AF)
                           : rgb(systemAccent))
            let minimum = increasedContrast ? 7.0 : 4.5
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
                ESettingsRow("A long localized setting title", detail: "Description can wrap across lines") {
                    EToggle("Enabled", isOn: .constant(true))
                }
                ELabelValue("Value", value: Text(verbatim: "User original text"))
            }
            EStatusBadge("Failure", tone: .error)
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
        let a = luminance(foreground), b = luminance(background)
        return (max(a, b) + 0.05) / (min(a, b) + 0.05)
    }

    private func luminance(_ swiftUIColor: Color) -> Double {
        let color = NSColor(swiftUIColor).usingColorSpace(.sRGB)!
        func linear(_ value: Double) -> Double { value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4) }
        return 0.2126 * linear(color.redComponent) + 0.7152 * linear(color.greenComponent) + 0.0722 * linear(color.blueComponent)
    }
}
#endif
