import XCTest
@testable import EIOSPlayground

/// 目录、搜索、文档与示例源码一致性均为平台无关逻辑，可在 macOS 上用 `swift test` 执行。
/// 视图本身仅 iOS 编译，这里不覆盖渲染。
final class IOSPlaygroundCatalogTests: XCTestCase {
    func testUnifiedPlaygroundSearchAndResources() throws {
        XCTAssertTrue(IOSPlaygroundComponent.button.matches("按钮"))
        XCTAssertTrue(IOSPlaygroundComponent.progress.matches("进度"))
        XCTAssertTrue(IOSPlaygroundComponent.loading.matches("通用加载"))
        XCTAssertEqual(IOSPlaygroundComponent.loading.category, .feedback)
        XCTAssertTrue(try EIOSPlaygroundCatalog.exampleSource(for: .loading).contains(".eLoading("))
        XCTAssertTrue(EIOSDestination.motion.matches("动效"))
        XCTAssertTrue(EIOSDestination.permissions.matches("通知"))
        let guides = try EIOSGuide.catalog.get()
        XCTAssertTrue(guides.contains { $0.source.hasSuffix("IOS_DESIGN_SYSTEM.md") })
        XCTAssertTrue(guides.contains { $0.source.hasSuffix("EmailPasswordAuthApp.swift") })
        XCTAssertTrue(guides.allSatisfy { $0.url != nil })
    }

    func testStableIdentitiesAreUniqueAndNamespaced() {
        let components = IOSPlaygroundComponent.allCases
        XCTAssertEqual(Set(components.map(\.id)).count, components.count)
        XCTAssertEqual(Set(components.map(\.symbol)).count, components.count)
        for component in components {
            XCTAssertTrue(component.id.hasPrefix("designkit.ios."), component.id)
            XCTAssertEqual(component.module, "EIosKit")
            XCTAssertEqual(component.minimumOS, "iOS 26.0")
            XCTAssertTrue(component.symbol.hasPrefix("E") || component.symbol == "eAlert")
            XCTAssertEqual(component.fixtureName, String(component.symbol.dropFirst()) + "Example")
        }
    }

    func testProActionsCoverBothStatesAndEveryLockPlacement() throws {
        let component = IOSPlaygroundComponent.proActionButton
        XCTAssertTrue(component.matches("权益锁"))
        XCTAssertTrue(component.scenarios.contains(.busy))
        let source = try EIOSPlaygroundCatalog.exampleSource(for: component)
        for placement in ["icon", "tile", "row", "inline", "primary"] {
            XCTAssertTrue(source.contains("placement: .\(placement),"))
        }
        XCTAssertTrue(source.contains("preview(locked: true)"))
        XCTAssertTrue(source.contains("preview(locked: false)"))
        XCTAssertTrue(source.contains("EProActionButton("))
        XCTAssertTrue(source.contains("lockedHint: locked ? hint : nil"))
    }

    func testCatalogCoversEveryPublicIOSVisualComponent() throws {
        let views = try NSRegularExpression(pattern: #"public struct (E\w+)(?:<[^\n]+>)?: (?:View|ViewModifier)\b"#)
        var symbols: Set<String> = []
        for source in try publicSources() {
            let text = source as NSString
            for match in views.matches(in: source, range: NSRange(location: 0, length: text.length)) {
                symbols.insert(text.substring(with: match.range(at: 1)))
            }
        }
        XCTAssertFalse(symbols.isEmpty)
        XCTAssertEqual(Set(IOSPlaygroundComponent.allCases.map(\.symbol)), symbols.union(["eAlert"]))
        XCTAssertTrue(IOSPlaygroundComponent.badge.matches("角标"))
        XCTAssertTrue(IOSPlaygroundComponent.tag.matches("标签"))
    }

    func testEveryComponentBelongsToExactlyOneNonEmptyCategory() {
        var seen: [String] = []
        for category in IOSPlaygroundCategory.allCases {
            let members = IOSPlaygroundComponent.allCases.filter { $0.category == category }
            XCTAssertFalse(members.isEmpty, category.rawValue)
            seen += members.map(\.id)
            XCTAssertFalse(category.title.en.isEmpty)
            XCTAssertNotEqual(category.title.en, category.title.zh)
        }
        XCTAssertEqual(Set(seen), Set(IOSPlaygroundComponent.allCases.map(\.id)))
        XCTAssertEqual(seen.count, IOSPlaygroundComponent.allCases.count)
    }

    func testDocumentationIsBilingualAndListsCapabilities() {
        for component in IOSPlaygroundComponent.allCases {
            let doc = component.documentation
            for text in [doc.summary] + doc.capabilities + doc.constraints {
                XCTAssertFalse(text.en.isEmpty, component.id)
                XCTAssertFalse(text.zh.isEmpty, component.id)
                XCTAssertNotEqual(text.en, text.zh, component.id)
                XCTAssertFalse(text.en.contains("\n") || text.zh.contains("\n"), component.id)
            }
            XCTAssertGreaterThanOrEqual(doc.capabilities.count, 3, component.id)
            XCTAssertGreaterThanOrEqual(doc.constraints.count, 1, component.id)
        }
    }

    func testTextResolvesChineseOnlyForChineseLocales() {
        let text = IOSPlaygroundText(en: "Reset", zh: "重置")
        XCTAssertEqual(text.resolve(Locale(identifier: "zh-Hans")), "重置")
        XCTAssertEqual(text.resolve(Locale(identifier: "zh_CN")), "重置")
        XCTAssertEqual(text.resolve(Locale(identifier: "en")), "Reset")
        XCTAssertEqual(text.resolve(Locale(identifier: "fr")), "Reset")
    }

    func testDropdownAndSettingsCatalogEntries() {
        XCTAssertEqual(IOSPlaygroundComponent.menu.symbol, "EDropdown")
        XCTAssertEqual(IOSPlaygroundComponent.picker.symbol, "ESegmented")
        XCTAssertEqual(IOSPlaygroundComponent.settingsRow.symbol, "ESettingsGroup")
        XCTAssertTrue(IOSPlaygroundComponent.settingsRow.matches("ESettingsRow"))
        XCTAssertTrue(IOSPlaygroundComponent.menu.matches("多选"))
        XCTAssertTrue(IOSPlaygroundComponent.menu.scenarios.contains(.empty))
        XCTAssertFalse(IOSPlaygroundComponent.picker.scenarios.contains(.empty))
    }

    func testSearchMatchesSymbolAndStableIDCaseInsensitively() {
        XCTAssertTrue(IOSPlaygroundComponent.textField.matches("secure"))
        XCTAssertTrue(IOSPlaygroundComponent.textField.matches("PASSWORD"))
        XCTAssertTrue(IOSPlaygroundComponent.toast.matches("designkit.ios.toast"))
        XCTAssertTrue(IOSPlaygroundComponent.button.matches(""))
        XCTAssertTrue(IOSPlaygroundComponent.button.matches("  "))
        XCTAssertFalse(IOSPlaygroundComponent.button.matches("picker"))
        XCTAssertEqual(IOSPlaygroundComponent.allCases.filter { $0.matches("zzz-none") }.count, 0)
    }

    func testTokensDestinationIsSearchableByThemeKeywords() {
        XCTAssertTrue(IOSPlaygroundDestination.tokens.matches(""))
        XCTAssertTrue(IOSPlaygroundDestination.tokens.matches("theme"))
        XCTAssertTrue(IOSPlaygroundDestination.tokens.matches("令牌"))
        XCTAssertTrue(EIOSDestination.tokens.matches("卡片与列表"))
        XCTAssertTrue(EIOSDestination.tokens.matches("Cards and list"))
        XCTAssertFalse(IOSPlaygroundDestination.tokens.matches("button"))
        XCTAssertTrue(IOSPlaygroundDestination.component(.button).matches("EButton"))
        XCTAssertFalse(IOSPlaygroundDestination.component(.button).matches("theme"))
    }

    func testChromeAndAppearanceTitlesAreBilingual() {
        XCTAssertEqual(IOSPlaygroundChrome(locale: Locale(identifier: "zh-Hans"))("Done", "完成"), "完成")
        XCTAssertEqual(IOSPlaygroundChrome(locale: Locale(identifier: "en"))("Done", "完成"), "Done")
        for appearance in IOSPreviewOptions.Appearance.allCases {
            XCTAssertNotEqual(appearance.title.en, appearance.title.zh)
        }
    }

    func testScenariosAlwaysStartNormalAndMatchFixtureParameters() {
        for component in IOSPlaygroundComponent.allCases {
            XCTAssertEqual(component.scenarios.first, .normal, component.id)
            XCTAssertTrue(component.scenarios.contains(.disabled), component.id)
            XCTAssertEqual(Set(component.scenarios).count, component.scenarios.count, component.id)
        }
        XCTAssertTrue(IOSPlaygroundComponent.button.scenarios.contains(.busy))
        XCTAssertTrue(IOSPlaygroundComponent.field.scenarios.contains(.invalid))
        XCTAssertTrue(IOSPlaygroundComponent.menu.scenarios.contains(.empty))
        XCTAssertEqual(Set(IOSPlaygroundComponent.form.scenarios), [.normal, .disabled, .busy, .invalid])
    }

    func testSettingsExampleKeepsAllPreferencesOnOnePage() throws {
        XCTAssertTrue(IOSPlaygroundComponent.settingsRow.matches("单页设置"))
        let source = try EIOSPlaygroundCatalog.exampleSource(for: .settingsRow)
        XCTAssertEqual(source.components(separatedBy: "ESettingsGroup {").count - 1, 3)
        XCTAssertEqual(source.components(separatedBy: "ESettingsRow.picker(").count - 1, 4)
        XCTAssertEqual(source.components(separatedBy: "ESettingsRow.toggle(").count - 1, 4)
        XCTAssertFalse(source.contains("ESegmented"))
        XCTAssertFalse(source.contains("ESettingsRow.navigation"))
    }

    func testFormAndSheetShowValidationBeforeCommittingDrafts() throws {
        for component in [IOSPlaygroundComponent.form, .sheet] {
            let source = try EIOSPlaygroundCatalog.exampleSource(for: component)
            XCTAssertTrue(source.contains("EField("))
            XCTAssertTrue(source.contains("trimmingCharacters(in: .whitespacesAndNewlines)"))
            XCTAssertTrue(source.contains("isInvalid: error != nil"))
            XCTAssertTrue(source.contains(".disabled(error != nil ||"))
        }
        let form = try EIOSPlaygroundCatalog.exampleSource(for: .form)
        XCTAssertTrue(form.contains("draft = saved"))
        XCTAssertTrue(form.contains("saved = editedName"))
        XCTAssertTrue(form.contains(".disabled(isBusy)"))
    }

    func testBundledExampleMatchesCompiledFixtureWithoutPlatformGuard() throws {
        let directory = playgroundDirectory.appendingPathComponent("Fixtures")
        for component in IOSPlaygroundComponent.allCases {
            let fixture = try String(
                contentsOf: directory.appendingPathComponent(component.fixtureName + ".swift"), encoding: .utf8)
            let example = try EIOSPlaygroundCatalog.exampleSource(for: component)
            XCTAssertEqual(example, EIOSPlaygroundCatalog.strippingPlatformGuard(fixture), component.id)
            XCTAssertTrue(example.contains("struct \(component.fixtureName): View"), component.id)
            XCTAssertTrue(example.contains("import EIosKit"), component.id)
            XCTAssertFalse(example.contains("#if os(iOS)"), component.id)
        }
    }

    func testGuardStrippingOnlyRemovesOutermostWrapper() {
        let source = "#if os(iOS)\nimport SwiftUI\n#if DEBUG\nlet a = 1\n#endif\n#endif\n"
        XCTAssertEqual(EIOSPlaygroundCatalog.strippingPlatformGuard(source), "import SwiftUI\n#if DEBUG\nlet a = 1\n#endif\n")
        XCTAssertEqual(EIOSPlaygroundCatalog.strippingPlatformGuard("let b = 2\n"), "let b = 2\n")
    }

    /// 没有 iOS SDK 时不能编译 fixture；至少保证示例引用的 E* 符号都是 EIosKit 真实公开的类型。
    func testFixturesReferenceOnlyPublicEIosKitSymbols() throws {
        let declaration = try NSRegularExpression(pattern: #"public (?:struct|enum|final class|class|typealias) (E\w+)"#)
        var publicSymbols: Set<String> = []
        for source in try publicSources(includeDesign: true) {
            let text = source as NSString
            for match in declaration.matches(in: source, range: NSRange(location: 0, length: text.length)) {
                publicSymbols.insert(text.substring(with: match.range(at: 1)))
            }
        }
        let usage = try NSRegularExpression(pattern: #"\bE[A-Z]\w*"#)
        let allowedLocal: Set<String> = ["EIosKit"] // `import EIosKit` 本身匹配 E* 正则
        for component in IOSPlaygroundComponent.allCases {
            let example = try EIOSPlaygroundCatalog.exampleSource(for: component)
            let text = example as NSString
            let used = Set(usage.matches(in: example, range: NSRange(location: 0, length: text.length))
                .map { text.substring(with: $0.range) })
            let demonstratesComponent = used.contains(component.symbol)
                || (component == .alert && example.contains(".eAlert("))
                || (component == .toast && example.contains(".eToast("))
            XCTAssertTrue(demonstratesComponent, "\(component.id) must demonstrate \(component.symbol)")
            XCTAssertTrue(used.subtracting(allowedLocal).isSubset(of: publicSymbols),
                          "\(component.id): \(used.subtracting(allowedLocal).subtracting(publicSymbols))")
        }
    }

    func testPreviewOptionsInheritByDefaultAndResetRestoresDefaults() {
        var options = IOSPreviewOptions()
        XCTAssertTrue(options.isDefault)
        XCTAssertEqual(options.appearance, .system)
        XCTAssertFalse(options.largeText)
        XCTAssertFalse(options.alternateBrand)
        XCTAssertFalse(options.floatingPlacement)
        options.appearance = .dark
        XCTAssertEqual(options.scale, .standard)
        options.scale = .small
        XCTAssertFalse(options.largeText)
        options.largeText = false
        XCTAssertEqual(options.scale, .standard)
        XCTAssertEqual(options.material, .inherit)
        XCTAssertEqual(options.brand, .inherit)
        options.language = .chinese
        options.largeText = true
        options.alternateBrand = true
        options.floatingPlacement = true
        XCTAssertFalse(options.isDefault)
        options.reset()
        XCTAssertEqual(options, IOSPreviewOptions())
    }

    private var playgroundDirectory: URL {
        repositoryRoot.appendingPathComponent("foundations/apple/packages/iOS/eplayground")
    }

    private func publicSources(includeDesign: Bool = false) throws -> [String] {
        // EIosKit 再导出 ESharedKit，示例可直接使用其中的共享类型（如 ESharedFile）。
        var directories = ["foundations/apple/packages/iOS/ekit/UI/Design", "foundations/apple/packages/Shared/eshared-kit/Share"]
        if includeDesign { directories.append("foundations/apple/packages/iOS/ekit/Design") }
        return try directories.flatMap { path in
            try FileManager.default.contentsOfDirectory(at: repositoryRoot.appendingPathComponent(path), includingPropertiesForKeys: nil)
                .filter { $0.pathExtension == "swift" }
                .map { try String(contentsOf: $0, encoding: .utf8) }
        }
    }

    func testLibraryDetailModes() {
        let items = EIOSLibraryItem.samples(IOSPlaygroundChrome(locale: Locale(identifier: "zh-Hans")))
        XCTAssertEqual(Set(items.map(\.id)).count, items.count)
        XCTAssertEqual(items.filter(\.separatesAttributes).map(\.title), ["项目文件"])
        XCTAssertTrue(items.contains { $0.title == "旅行手记" && !$0.separatesAttributes })
    }

    func testLibraryIsDiscoverableByLayout() {
        for query in ["管理列表", "网格", "List", "Grid", "详情", "速览", "Detail", "Preview"] {
            XCTAssertTrue(EIOSDestination.workspace.matches(query), query)
        }
        XCTAssertFalse(EIOSDestination.account.matches("网格"))
    }

    private var repositoryRoot: URL {
        URL(fileURLWithPath: "../../../../", relativeTo: URL(fileURLWithPath: #filePath)).standardizedFileURL
    }
}
