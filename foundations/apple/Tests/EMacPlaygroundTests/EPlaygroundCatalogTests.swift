#if os(macOS)
import XCTest
import SwiftUI
import AppKit
@testable import EMacKit
@testable import EMacPlayground

final class EPlaygroundCatalogTests: XCTestCase {
    @MainActor
    func testSheetDraftRequiresANonemptyChange() {
        let draft = NameDraft("Studio Mac")
        XCTAssertFalse(draft.canSave)
        draft.name = " \n "
        XCTAssertFalse(draft.canSave)
        draft.name = " Studio Mac "
        XCTAssertFalse(draft.canSave)
        draft.name = " Studio Mac 2 "
        XCTAssertTrue(draft.canSave)
        XCTAssertEqual(draft.trimmedName, "Studio Mac 2")
    }

    @MainActor
    func testSettingsTemplateUsesThreeStableSidebarSections() {
        XCTAssertEqual(SettingsPageExample().sections.map(\.id), ["general", "transfer", "notifications"])
    }

    @MainActor
    func testPageTemplatesOpenWithSourceAndLocalizedTitles() throws {
        XCTAssertEqual(EPageTemplate.apps.title(locale: Locale(identifier: "zh-Hans")), "应用管理")
        XCTAssertEqual(EPageTemplate.apps.title(locale: Locale(identifier: "en")), "App management")
        XCTAssertEqual(EPageTemplate.allCases.map(\.rawValue),
                       ["devices", "apps", "materials", "templates", "settings", "properties", "editor", "empty", "failure"])
        for page in EPageTemplate.allCases {
            let launch = EPlaygroundLaunch(arguments: ["--page", "pages." + page.rawValue])
            XCTAssertEqual(launch.selection, .page(page))
            XCTAssertEqual(launch.selection.menu, .basic)
            XCTAssertTrue(page.invocation.hasPrefix(page.source.fixtureName + "("))
            for language in ["zh-Hans", "en"] {
                XCTAssertNotEqual(page.title(locale: Locale(identifier: language)), page.rawValue)
                let doc = try EPlaygroundCatalog.documentation(for: page.source, locale: Locale(identifier: language))
                XCTAssertTrue(doc.swift.contains(page.source.fixtureName))
                let host = NSHostingView(rootView: page.preview.environment(\.locale, Locale(identifier: language))
                    .frame(width: 620, height: 420))
                host.layoutSubtreeIfNeeded()
                XCTAssertEqual(host.fittingSize, NSSize(width: 620, height: 420))
            }
        }
        XCTAssertEqual(EPlaygroundLaunch(arguments: ["--page", "pages"]).selection, .page(.devices))
    }

    @MainActor
    func testOverviewCoversBasicCatalog() {
        let catalog = EPlaygroundComponent.catalogComponents.filter { EPlaygroundSelection.component($0).menu == .basic }
        for count in 1...3 {
            let shown = (0..<count).flatMap { EPlaygroundOverview.column($0, count: count) } + [.tabBar]
            XCTAssertEqual(shown.count, catalog.count)
            XCTAssertEqual(Set(shown), Set(catalog))
        }
    }

    @MainActor
    func testStandardSettingsPreview() {
        for query in ["日志", "反馈", "logs", "feedback"] {
            XCTAssertTrue(EPlaygroundComponent.settingsPanel.matches(query), query)
        }
        var expected = ["general", "hotkeys", "unlock"]
        #if DEBUG
        let developer = EBusinessDeveloperSettings(unlockAll: .constant(false))
        expected.append("developer")
        #else
        let developer = EBusinessDeveloperSettings()
        #endif
        expected += ["helpFeedback", "about"]
        XCTAssertEqual(BusinessSettingsPanelExample().standardSettings(developer: developer).sections.map(\.id), expected)
    }

    func testMenusSeparateReusableControlsFromWorkflows() {
        XCTAssertEqual(EPlaygroundComponent.catalogComponents.filter {
            EPlaygroundSelection.component($0).menu == .business
        }, [.settingsPanel])
        XCTAssertEqual(ECapabilityItem.allCases.filter {
            EPlaygroundSelection.capability($0).menu == .business
        }, [.account, .purchase, .help, .review, .sync, .shortcuts])
        XCTAssertEqual(EPlaygroundSelection.foundation(.workspace).menu, .business)
        XCTAssertEqual(EPlaygroundSelection.project.menu, .business)
        XCTAssertEqual(EPlaygroundSelection.foundation(.tokens).menu, .basic)
    }

    @MainActor
    func testWorkspaceFitsNarrowAndDesktopWidths() {
        for (width, language): (CGFloat, String) in [(480, "en"), (640, "en"), (760, "en"), (835, "zh-Hans"), (1100, "en")] {
            let host = NSHostingView(rootView: EWorkspacePreview(openSettings: {})
                .eControlTheme(EControlTheme.standard.applyingDensity(.comfortable))
                .environment(\.locale, Locale(identifier: language))
                .frame(width: width, height: 640))
            host.layoutSubtreeIfNeeded()
            XCTAssertEqual(host.fittingSize.width, width, accuracy: 1)
        }
    }

    func testUnifiedCatalogLaunch() {
        XCTAssertEqual(EPlaygroundLaunch(arguments: ["--page", "workspace"]).foundation, .workspace)
        XCTAssertEqual(EPlaygroundLaunch(arguments: ["--page", "guides"]).foundation, .guides)
        for item in ECapabilityItem.allCases {
            XCTAssertEqual(EPlaygroundLaunch(arguments: ["--page", "capability." + item.id]).capability, item)
        }
    }

    @MainActor
    func testThemeComparisonStacksWhenThePreviewNarrows() {
        _ = NSApplication.shared
        func height(_ width: CGFloat) -> CGFloat {
            let host = NSHostingView(rootView: ELayoutComparison().frame(width: width))
            return host.fittingSize.height
        }
        let wide = height(780)
        XCTAssertGreaterThan(wide, 0)
        XCTAssertGreaterThan(height(360), wide)
    }

    @MainActor
    func testApplicationScenesFitTheNarrowPreviewAcrossAppearances() throws {
        _ = NSApplication.shared
        var theme = EControlTheme.standard
        theme.accent = .purple
        for appearance in [NSAppearance.Name.aqua, .darkAqua, .accessibilityHighContrastAqua, .accessibilityHighContrastDarkAqua] {
            let dark = appearance == .darkAqua || appearance == .accessibilityHighContrastDarkAqua
            let scene = EApplicationScenesPreview()
                .eControlTheme(theme)
                .environment(\.colorScheme, dark ? .dark : .light)
                .environment(\.locale, Locale(identifier: "zh-Hans"))
                .padding().frame(width: 380)
            let host = NSHostingView(rootView: scene)
            let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 380, height: 520),
                                  styleMask: [.titled], backing: .buffered, defer: false)
            window.appearance = try XCTUnwrap(NSAppearance(named: appearance))
            window.contentView = host
            host.layoutSubtreeIfNeeded()
            XCTAssertEqual(host.fittingSize.width, 380, accuracy: 1)
            XCTAssertLessThanOrEqual(host.fittingSize.height, 520)
            let rep = try XCTUnwrap(host.bitmapImageRepForCachingDisplay(in: host.bounds))
            host.cacheDisplay(in: host.bounds, to: rep)
            XCTAssertGreaterThan(rep.pixelsWide, 0)
            let data = try XCTUnwrap(rep.representation(using: .png, properties: [:]))
            let attachment = XCTAttachment(data: data, uniformTypeIdentifier: "public.png")
            attachment.name = "Application scenes \(appearance.rawValue)"
            attachment.lifetime = .keepAlways
            add(attachment)
        }
    }

    func testStableIdentitiesAndBilingualResourcesAreComplete() throws {
        let components = EPlaygroundComponent.allCases
        XCTAssertEqual(Set(components.map(\.id)).count, components.count)
        for component in components {
            XCTAssertTrue(component.id.hasPrefix("designkit.mac."))
            let english = try EPlaygroundCatalog.documentation(for: component, locale: Locale(identifier: "en"))
            let chinese = try EPlaygroundCatalog.documentation(for: component, locale: Locale(identifier: "zh-Hans"))
            XCTAssertEqual(english.swift, chinese.swift)
            XCTAssertTrue(english.swift.contains("struct \(component.fixtureName): View"))
            XCTAssertTrue(english.swift.contains("import EMacKit"))
            XCTAssertTrue(english.markdown.contains(component.exampleComponent.id))
            XCTAssertTrue(chinese.markdown.contains("## 用途"))
            XCTAssertTrue(english.markdown.contains("## Purpose"))
            XCTAssertNotEqual(english.markdown, chinese.markdown)
            XCTAssertFalse(english.summary.contains("\n"))
            XCTAssertFalse(chinese.summary.contains("##"))
            XCTAssertTrue(english.markdown.contains(english.summary))
            XCTAssertTrue(chinese.markdown.contains(chinese.summary))
        }
    }

    func testButtonSampleIncludesContentToolbarAndPersistentToggle() throws {
        let example = try EPlaygroundCatalog.documentation(for: .button, locale: Locale(identifier: "en"))
        XCTAssertTrue(example.swift.contains(".eControlPlacement(.contentToolbar)"))
        XCTAssertTrue(example.swift.contains(".toggleStyle(.button)"))
    }

    func testCopiedCodeMatchesCompiledFixtureExactly() throws {
        let root = repositoryRoot
        for component in EPlaygroundComponent.allCases {
            let source = root.appendingPathComponent("foundations/apple/packages/macOS/eplayground/Fixtures/\(component.fixtureName).swift")
            let actual = try String(contentsOf: source, encoding: .utf8)
            let document = try EPlaygroundCatalog.documentation(for: component, locale: Locale(identifier: "en"))
            XCTAssertEqual(document.swift, actual, component.id)
        }
    }

    func testProActionsCoverBothStatesAndEveryLockPlacement() throws {
        let component = EPlaygroundComponent.proActionButton
        XCTAssertTrue(component.matches("权益锁"))
        XCTAssertTrue(component.scenarios.contains(.busy))
        let source = try EPlaygroundCatalog.documentation(for: component, locale: Locale(identifier: "en")).swift
        for placement in ["icon", "tile", "row", "inline", "primary"] {
            XCTAssertTrue(source.contains("placement: .\(placement),"))
        }
        XCTAssertTrue(source.contains("preview(locked: true)"))
        XCTAssertTrue(source.contains("preview(locked: false)"))
        XCTAssertTrue(source.contains("EProActionButton("))
        XCTAssertTrue(source.contains("lockedHint: locked ? hint : nil"))
    }

    func testCatalogCoversEveryPublicMacVisualComponent() throws {
        let directory = repositoryRoot.appendingPathComponent("foundations/apple/packages/macOS/ekit/UI/Design")
        let regex = try NSRegularExpression(pattern: #"public struct (E\w+)(?:<[^\n]+>)?: View\b"#)
        // The list style has a visual fixture even though it is applied as a modifier.
        var symbols: Set<String> = ["EManagementListStyle"]
        for url in try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil) where url.pathExtension == "swift" {
            let source = try String(contentsOf: url, encoding: .utf8)
            let text = source as NSString
            for match in regex.matches(in: source, range: NSRange(location: 0, length: text.length)) {
                symbols.insert(text.substring(with: match.range(at: 1)))
            }
        }
        // 设置侧栏在 Business，不在 Design 目录的覆盖扫描里。
        symbols.insert("EBusinessSettingsPanel")
        XCTAssertEqual(Set(EPlaygroundComponent.allCases.map(\.symbol)), symbols)
        XCTAssertTrue(EPlaygroundComponent.badge.matches("角标"))
        XCTAssertTrue(EPlaygroundComponent.tag.matches("标签"))
    }

    func testEveryComponentListsStructuredCapabilitiesInBothLanguages() throws {
        for component in EPlaygroundComponent.allCases {
            for language in ["en", "zh-Hans"] {
                let document = try EPlaygroundCatalog.documentation(for: component, locale: Locale(identifier: language))
                XCTAssertGreaterThanOrEqual(document.capabilities.count, 2, "\(component.id) \(language)")
                for capability in document.capabilities {
                    XCTAssertFalse(capability.title.isEmpty, "\(component.id) \(language)")
                    XCTAssertFalse(capability.detail.isEmpty, "\(component.id) \(language)")
                }
            }
            let english = try EPlaygroundCatalog.documentation(for: component, locale: Locale(identifier: "en"))
            let chinese = try EPlaygroundCatalog.documentation(for: component, locale: Locale(identifier: "zh-Hans"))
            XCTAssertEqual(english.capabilities.count, chinese.capabilities.count, component.id)
        }
    }

    func testTokenValuesComeFromTheInjectedTheme() {
        var theme = EControlTheme()
        theme.spacing.group = 16
        theme.fieldRadius = 10
        theme.fieldHeight = 32
        XCTAssertEqual(EPlaygroundTokens.spacing(theme).first { $0.name == "group" }?.value, 16)
        XCTAssertEqual(EPlaygroundTokens.spacing(theme).count, 8)
        XCTAssertEqual(EPlaygroundTokens.radii(theme).first { $0.name == "fieldRadius" }?.value, 10)
        XCTAssertEqual(EPlaygroundTokens.controlSizes(theme).first { $0.name == "fieldHeight" }?.value, 32)
        theme.colors.border = .purple
        theme.colors.pressed = .indigo
        let colors = EPlaygroundTokens.colors(theme.colors)
        XCTAssertEqual(colors.count, 22)
        XCTAssertEqual(colors.first { $0.name == "warningFill" }?.color, theme.colors.warningFill)
        XCTAssertEqual(colors.first { $0.name == "warningSurface" }?.color, theme.colors.warningSurface)
        XCTAssertEqual(colors.first { $0.name == "pressed" }?.color, .indigo)
        XCTAssertEqual(colors.first { $0.name == "actionSurface" }?.color, theme.colors.actionSurface)
        XCTAssertEqual(colors.first { $0.name == "shadow" }?.color, theme.colors.shadow)
        XCTAssertEqual(colors.first { $0.name == "border" }?.color, .purple)
        XCTAssertEqual(ETextRole.allCases.count, 7)
    }

    @MainActor
    func testTokenColorsResolveForTheRequestedScheme() {
        let background = EControlTheme.standard.colors.background
        XCTAssertEqual(EPlaygroundTokens.hex(background, scheme: .light), "#F5F5F7")
        XCTAssertEqual(EPlaygroundTokens.hex(background, scheme: .dark), "#1E1E20")
        let colors = EControlTheme.standard.colors
        XCTAssertEqual(EPlaygroundTokens.hex(colors.pressed, scheme: .light), "#20262C 12%")
        XCTAssertEqual(EPlaygroundTokens.hex(colors.pressed, scheme: .dark),
                       EPlaygroundTokens.hex(colors.text.opacity(0.12), scheme: .dark))
        let probe = Color(nsColor: NSColor(name: nil) { $0.name == .darkAqua ? .black : .white })
        XCTAssertEqual(EPlaygroundTokens.hex(probe, scheme: .light), "#FFFFFF")
        XCTAssertEqual(EPlaygroundTokens.hex(probe, scheme: .dark), "#000000")
    }

    func testLaunchArgumentsSelectPageAppearanceScenarioAndLanguage() {
        let launch = EPlaygroundLaunch(arguments: ["app", "--page", "designkit.mac.button", "--appearance", "dark",
                                                   "--scenario", "Busy", "--language", "zh-Hans"])
        XCTAssertEqual(launch.component, .button)
        XCTAssertNil(launch.foundation)
        XCTAssertEqual(launch.options.appearance, 2)
        XCTAssertEqual(launch.options.language, 2)
        XCTAssertEqual(launch.scenario, .busy)
        XCTAssertEqual(EPlaygroundLaunch(arguments: ["--page", "tokens"]).foundation, .tokens)
        XCTAssertEqual(EPlaygroundLaunch(arguments: ["--page", "overview"]).foundation, .overview)
        XCTAssertEqual(EPlaygroundLaunch(arguments: ["--page", "motion"]).foundation, .motion)
        let unknown = EPlaygroundLaunch(arguments: ["--page", "nope", "--appearance", "sepia"])
        XCTAssertNil(unknown.component)
        XCTAssertNil(unknown.foundation)
        XCTAssertEqual(unknown.options, EPreviewOptions())
        XCTAssertNil(EPlaygroundLaunch(arguments: ["--page"]).component)
    }

    func testDropdownAndSettingsCatalogEntries() {
        XCTAssertEqual(EPlaygroundComponent.menu.symbol, "EDropdown")
        XCTAssertEqual(EPlaygroundComponent.picker.symbol, "ESegmented")
        XCTAssertEqual(EPlaygroundComponent.settingsRow.symbol, "ESettingsGroup")
        XCTAssertTrue(EPlaygroundComponent.settingsRow.matches("ESettingsRow"))
        XCTAssertTrue(EPlaygroundComponent.menu.matches("多选"))
        XCTAssertTrue(EPlaygroundComponent.menu.scenarios.contains(.empty))
        XCTAssertFalse(EPlaygroundComponent.picker.scenarios.contains(.empty))
    }

    func testSearchIncludesStableIDAndSymbol() {
        XCTAssertTrue(EPlaygroundComponent.helpButton.matches("帮助"))
        XCTAssertEqual(EPlaygroundComponent.progressView.category, .native)
        XCTAssertEqual(EPlaygroundComponent.inputView.category, .composition)
        XCTAssertTrue(EPlaygroundComponent.progressView.matches("全局加载"))
        XCTAssertEqual(EPlaygroundComponent.catalogComponents.filter { $0.matches("EProgress") }, [.progressView])
        XCTAssertTrue(EPlaygroundComponent.progressView.matches("局部加载"))
        XCTAssertEqual(EPlaygroundLaunch(arguments: ["--page", "progress-view"]).component, .progressView)
        XCTAssertNil(EPlaygroundComponent(rawValue: "loading"))
        XCTAssertNil(EPlaygroundComponent(rawValue: "progress"))
        XCTAssertTrue(EPlaygroundComponent.inputView.matches("secure"))
        XCTAssertEqual(EPlaygroundComponent.catalogComponents.filter { $0.matches("搜索") }, [.searchField, .managementPage])
        XCTAssertEqual(EPlaygroundComponent.searchField.category, .native)
        XCTAssertTrue(EPlaygroundComponent.comboBox.matches("designkit.mac.combo-box"))
        XCTAssertFalse(EPlaygroundComponent.button.matches("checkbox"))
    }

    func testSheetCloseButtonSearchAndLegacyLinksOpenTheSheetExample() throws {
        let closeButton = EPlaygroundComponent.sheetCloseButton
        XCTAssertEqual(EPlaygroundComponent.catalogComponents.filter { $0.matches(closeButton.symbol) }, [.sheet])
        XCTAssertEqual(EPlaygroundLaunch(arguments: ["--page", closeButton.id]).component, .sheet)
        XCTAssertEqual(EPlaygroundLaunch(arguments: ["--page", closeButton.rawValue]).component, .sheet)
        let document = try EPlaygroundCatalog.documentation(for: closeButton, locale: Locale(identifier: "en"))
        XCTAssertTrue(document.markdown.contains("ESheetCloseButton"))
        XCTAssertTrue(document.swift.contains("onClose:"))
    }

    func testPreviewSettingsInheritByDefaultAndResetWithoutChangingHostState() {
        var options = EPreviewOptions()
        let host = EControlTheme(accent: .purple)
        XCTAssertEqual(options.theme(host).accent, .purple)
        options.accent = .indigo
        XCTAssertEqual(options.theme(host).accent, Color(nsColor: .systemIndigo))
        XCTAssertEqual(options.theme(host).colors.danger, host.colors.danger)
        options.accent = .system
        XCTAssertEqual(options.theme(host).accent, Color(nsColor: .controlAccentColor))
        XCTAssertNil(options.scheme)
        XCTAssertNil(options.locale)
        XCTAssertNil(options.controlPlacement)
        options.appearance = 2
        options.language = 2
        options.textSize = .small
        XCTAssertEqual(options.theme(.standard).typography.nativeBodySize, 12)
        options.textSize = .large
        XCTAssertEqual(options.theme(.standard).typography.nativeBodySize, 15)
        options.placement = 3
        XCTAssertTrue(options.scheme == .dark)
        XCTAssertEqual(options.locale?.identifier, "zh-Hans")
        XCTAssertTrue(options.controlPlacement == .floating)
        options.placement = 4
        XCTAssertEqual(options.controlPlacement, .contentToolbar)
        options = EPreviewOptions()
        XCTAssertEqual(options.theme(host).accent, .purple)
        XCTAssertNil(options.scheme)
        XCTAssertNil(options.locale)
        XCTAssertNil(options.controlPlacement)
        XCTAssertEqual(options.textSize, .standard)
    }

    @MainActor
    func testEveryRenderedExampleHasReadableLayoutAtTwoWidths() {
        for width: CGFloat in [420, 700] {
            for component in EPlaygroundComponent.allCases {
                for scenario in component.scenarios {
                    // 设置面板自带 540 pt 最小宽度，窄于这个宽度会被截断。
                    let proposed = component == .settingsPanel ? max(width, 540) : width
                    let host = NSHostingView(rootView: EPlaygroundFixture(component: component, scenario: scenario).frame(width: proposed))
                    let size = host.fittingSize
                    XCTAssertGreaterThan(size.height, 0, "\(component.id) \(scenario)")
                    XCTAssertTrue(size.height.isFinite)
                    XCTAssertLessThanOrEqual(size.width, proposed + 1)
                }
            }
        }
    }

    @MainActor
    func testPublicPlaygroundAcceptsOptionalHostComposition() {
        let standalone = NSHostingView(rootView: EPlayground().frame(width: 1000, height: 700))
        let project = NSHostingView(rootView: EPlayground(projectTitle: Text("Project")) {
            Text("Host-owned composition")
        }.frame(width: 1000, height: 700))
        XCTAssertGreaterThan(standalone.fittingSize.width, 0)
        XCTAssertGreaterThan(project.fittingSize.height, 0)
    }

    private var repositoryRoot: URL {
        URL(fileURLWithPath: "../../../../", relativeTo: URL(fileURLWithPath: #filePath)).standardizedFileURL
    }
}
#endif
