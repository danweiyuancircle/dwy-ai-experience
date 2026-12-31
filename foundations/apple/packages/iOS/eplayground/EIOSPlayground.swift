#if os(iOS)
import SwiftUI
import UIKit
import EIosKit

/// 可嵌入的 iOS 组件目录。宿主拥有窗口与 scene；本视图不修改 EThemeManager 或用户偏好。
/// 自带 NavigationSplitView：iPhone 折叠为单栏导航，iPad 横屏双栏。不要再嵌到另一个 NavigationStack 里。
public struct EIOSPlayground: View {
    @Environment(\.eControlTheme) private var theme
    @Environment(\.locale) private var locale
    @State private var selection: EIOSDestination?
    @State private var query = ""
    @State private var previewOptions = IOSPreviewOptions()
    @State private var showPreviewSettings = false
    @Environment(\.horizontalSizeClass) private var widthClass
    @State private var columnVisibility = NavigationSplitViewVisibility.all

    public init() {}

    public var body: some View {
        let text = IOSPlaygroundChrome(locale: locale)
        NavigationSplitView(columnVisibility: $columnVisibility) {
            catalog(text)
                .navigationTitle(Text(verbatim: "EIosKit"))
                .searchable(text: $query, prompt: Text(verbatim: text("Search components", "搜索组件")))
        } detail: {
            if selection == .workspace {
                NavigationStack { detail(text) }
            } else {
                detail(text)
            }
        }
        .navigationSplitViewStyle(.balanced)
        .onChange(of: widthClass, initial: true) { _, width in
            if width == .regular && selection == nil { selection = .tokens }
        }
        .sheet(isPresented: $showPreviewSettings) {
            EIOSPreviewControls(options: $previewOptions)
                .presentationDetents([.medium, .large])
        }
    }

    private func catalog(_ text: IOSPlaygroundChrome) -> some View {
        List(selection: $selection) {
            entries(EIOSDestination.foundations, title: text("Foundations", "设计基础"), text: text)
            entries(EIOSDestination.scenes, title: text("App examples", "应用场景"), text: text)
            ForEach(IOSPlaygroundCategory.allCases) { category in
                let components = IOSPlaygroundComponent.allCases.filter { $0.category == category && $0.matches(query) }
                if !components.isEmpty {
                    Section {
                        ForEach(components) { component in
                            NavigationLink(value: EIOSDestination.component(component)) {
                                HStack {
                                    Text(verbatim: component.symbol)
                                    if locale.language.languageCode?.identifier == "zh" {
                                        Spacer()
                                        Text(component.chineseName).font(.subheadline).foregroundStyle(theme.colors.secondary)
                                    }
                                }
                            }
                            .accessibilityIdentifier("playground.\(component.id).row")
                        }
                    } header: {
                        Text(verbatim: category.title.resolve(locale))
                    }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(theme.colors.background)
        .overlay {
            if !query.isEmpty, !(EIOSDestination.foundations + EIOSDestination.scenes).contains(where: { $0.matches(query) }),
               !IOSPlaygroundComponent.allCases.contains(where: { $0.matches(query) }) {
                ContentUnavailableView.search(text: query)
            }
        }
    }

    @ViewBuilder private func entries(_ items: [EIOSDestination], title: String, text: IOSPlaygroundChrome) -> some View {
        let visible = items.filter { $0.matches(query) }
        if !visible.isEmpty {
            Section(title) {
                ForEach(visible, id: \.self) { item in
                    NavigationLink(value: item) {
                        Label {
                            Text(text(item.label.en, item.label.zh))
                        } icon: {
                            Image(lucide: item.label.icon).foregroundStyle(.tint)
                        }
                    }
                    .accessibilityIdentifier("playground.\(String(describing: item)).row")
                }
            }
        }
    }

    @ViewBuilder private func detail(_ text: IOSPlaygroundChrome) -> some View {
        Group {
            switch selection {
            case .component(let component):
                EIOSPlaygroundDetail(component: component, options: previewOptions)
                    .id(component)
            case .tokens:
                EIOSPlaygroundTokens(options: previewOptions)
            case .guides:
                EIOSGuides().navigationTitle(text("Integration guides", "集成指南"))
            case .motion, .workspace, .account, .permissions, .data:
                if let selection {
                    ScrollView {
                        EIOSPreviewArea(options: previewOptions) {
                            EIOSScenes(page: selection, material: previewOptions.material).id(selection)
                        }.padding()
                    }
                    .navigationTitle(text(selection.label.en, selection.label.zh))
                    .navigationBarTitleDisplayMode(.inline)
                }
            case nil:
                ContentUnavailableView { Label(text("Select a component", "请选择组件"), lucide: "layout-grid") }
            }
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                if selection != .guides {
                    Button { showPreviewSettings = true } label: {
                        Label(text("Preview settings", "预览设置"), lucide: "sliders-horizontal")
                    }
                    .accessibilityIdentifier("playground.preview.settings")
                }
            }
        }
    }
}

private struct EIOSPlaygroundDetail: View {
    @Environment(\.eControlTheme) private var theme
    @Environment(\.locale) private var locale
    let component: IOSPlaygroundComponent
    let options: IOSPreviewOptions
    @State private var resetID = 0
    @State private var scenario = IOSPlaygroundScenario.normal
    @State private var copyResult: String?
    @State private var showSwift = false
    @State private var exampleSource: Result<String, Error>?

    var body: some View {
        let text = IOSPlaygroundChrome(locale: locale)
        let doc = component.documentation
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text(verbatim: "\(component.id) \u{00B7} \(component.module) \u{00B7} \(component.minimumOS)")
                    .font(.caption).foregroundStyle(theme.colors.secondary)
                EIOSPreviewArea(options: options) {
                    EIOSPlaygroundFixture(component: component, scenario: scenario)
                        .id(resetID)
                        .disabled(scenario == .disabled)
                }
                .accessibilityIdentifier("playground.\(component.id).preview")
                stateRow(text)
                Text(verbatim: doc.summary.resolve(locale)).foregroundStyle(theme.colors.secondary)
                DisclosureGroup(text("Capabilities and usage", "支持的能力与使用约束")) {
                    bulletSection(text("Supported capabilities", "支持的能力"), items: doc.capabilities,
                                  identifier: "playground.\(component.id).capabilities")
                    bulletSection(text("Usage and constraints", "用法与约束"), items: doc.constraints,
                                  identifier: "playground.\(component.id).constraints")
                }
                swiftSection(text)
                if let copyResult { Text(verbatim: copyResult).font(.caption).accessibilityIdentifier("playground.\(component.id).copy-result") }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .navigationTitle(Text(verbatim: component.symbol))
        .navigationBarTitleDisplayMode(.inline)
        .task(id: component) { exampleSource = Result { try EIOSPlaygroundCatalog.exampleSource(for: component) } }
    }

    private func stateRow(_ text: IOSPlaygroundChrome) -> some View {
        HStack {
            EDropdown(Text(text("Example state", "示例状态")), selection: $scenario, options: component.scenarios.map { item in
                EDropdownOption(item, Text(verbatim: item.title.resolve(locale)))
            })
            .accessibilityIdentifier("playground.\(component.id).state")
            Spacer()
            EButton {
                scenario = .normal
                resetID += 1
            } label: { Text(text("Reset example", "重置示例")) }
            .eControlPlacement(.floating)
            .accessibilityIdentifier("playground.\(component.id).reset")
        }
    }

    private func bulletSection(_ title: String, items: [IOSPlaygroundText], identifier: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(verbatim: title).font(.headline).accessibilityAddTraits(.isHeader)
            ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                Label {
                    Text(verbatim: item.resolve(locale))
                } icon: {
                    Image(lucide: "circle-check").foregroundStyle(theme.colors.secondary).accessibilityHidden(true)
                }
                .labelStyle(.titleAndIcon)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(identifier)
    }

    @ViewBuilder private func swiftSection(_ text: IOSPlaygroundChrome) -> some View {
        switch exampleSource {
        case .success(let source):
            EButton(emphasis: .primary) {
                UIPasteboard.general.string = source
                copyResult = text("Copied", "已复制")
            } label: { Text(text("Copy Swift example", "复制 Swift 示例")) }
            .eControlPlacement(.floating)
            .accessibilityIdentifier("playground.\(component.id).copy-swift")
            DisclosureGroup(isExpanded: $showSwift) {
                ScrollView(.horizontal) {
                    Text(verbatim: source).font(.footnote.monospaced()).textSelection(.enabled)
                        .accessibilityIdentifier("playground.\(component.id).source")
                }
            } label: {
                Text(verbatim: text("Swift example", "Swift 示例"))
            }
        case .failure(let error):
            Label {
                Text(verbatim: error.localizedDescription)
            } icon: {
                Image(lucide: "triangle-alert")
            }
            .foregroundStyle(theme.colors.danger)
        case nil:
            ProgressView().accessibilityHidden(true)
        }
    }
}

/// 令牌展示直接读取 EControlTheme 的实际值，不自己维护第二份数字表。
private struct EIOSPlaygroundTokens: View {
    @State private var itemCount = 3
    @Environment(\.eControlTheme) private var inherited
    @Environment(\.locale) private var locale
    let options: IOSPreviewOptions

    var body: some View {
        let text = IOSPlaygroundChrome(locale: locale)
        let theme = options.resolvedTheme(inherited)
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text(verbatim: text("Theme and design tokens", "主题与设计令牌")).font(.title2.bold())
                    .accessibilityAddTraits(.isHeader)
                Text(verbatim: text("Values come from EControlTheme and follow the preview settings.",
                                    "数值直接来自 EControlTheme，并跟随预览设置。"))
                    .foregroundStyle(theme.colors.secondary)
                EIOSPreviewArea(options: options) {
                    VStack(alignment: .leading, spacing: theme.spacing.section) {
                        EIOSLibraryPreview(actionPlacement: options.floatingPlacement ? .floating : .content, query: nil)
                        ECard {
                            VStack(alignment: .leading, spacing: theme.spacing.group) {
                                Label(text("Reading list · \(itemCount)", "阅读清单 · \(itemCount)"), lucide: "book")
                                    .font(.headline)
                                ViewThatFits(in: .horizontal) {
                                    HStack { actions(text) }
                                    VStack(alignment: .leading) { actions(text) }
                                }
                            }
                        }
                        group(text("Colors", "颜色"), swatches(theme))
                        group(text("Typography", "字体"), typography(theme))
                        group(text("Spacing", "间距"), numbers(theme.spacing.values))
                        group(text("Size", "尺寸"), numbers(theme.size.values))
                        group(text("Radius", "圆角"), numbers(theme.radius.values))
                    }
                }
                .accessibilityIdentifier("playground.tokens.preview")
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .navigationTitle(Text(verbatim: text("Theme and design tokens", "主题与设计令牌")))
        .navigationBarTitleDisplayMode(.inline)
    }

    @ViewBuilder private func actions(_ text: IOSPlaygroundChrome) -> some View {
        EButton(emphasis: .primary) { itemCount += 1 } label: {
            Label(text("Add", "添加"), lucide: "plus")
        }
        EButton(role: .destructive) { itemCount -= 1 } label: {
            Label(text("Remove", "移除"), lucide: "trash")
        }.disabled(itemCount == 0)
    }

    private func group(_ title: String, _ content: some View) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(verbatim: title).font(.headline)
            content
        }
    }

    private func swatches(_ theme: EControlTheme) -> some View {
        let entries: [(String, Color)] = [
            ("background", theme.colors.background), ("surface", theme.colors.surface),
            ("elevatedSurface", theme.colors.elevatedSurface), ("separator", theme.colors.separator),
            ("primary", theme.colors.primary), ("secondary", theme.colors.secondary),
            ("border", theme.colors.border), ("scrim", theme.colors.scrim),
            ("success", theme.colors.success), ("warning", theme.colors.warning),
            ("warningFill", theme.colors.warningFill), ("warningSurface", theme.colors.warningSurface),
            ("danger", theme.colors.danger),
            ("selection", theme.colors.selection),
            ("accent", theme.accent.light), ("onAccent", theme.accent.onLight),
            ("accent (dark)", theme.accent.dark), ("onAccent (dark)", theme.accent.onDark),
            ("accent (high contrast)", theme.accent.highContrastLight),
            ("onAccent (high contrast)", theme.accent.onHighContrastLight),
            ("accent (dark, high contrast)", theme.accent.highContrastDark),
            ("onAccent (dark, high contrast)", theme.accent.onHighContrastDark),
        ]
        return VStack(alignment: .leading, spacing: 8) {
            ForEach(entries, id: \.0) { name, color in
                HStack(spacing: 12) {
                    let shape = RoundedRectangle(cornerRadius: theme.radius.field / 2, style: .continuous)
                    shape.fill(color).frame(width: 44, height: 28)
                        .overlay { shape.strokeBorder(theme.colors.border, lineWidth: theme.borderWidth) }
                        .accessibilityHidden(true)
                    Text(verbatim: name).font(.callout.monospaced())
                }
            }
        }
    }

    private func typography(_ theme: EControlTheme) -> some View {
        let entries: [(String, Font)] = [
            ("title", theme.typography.title), ("sectionTitle", theme.typography.sectionTitle),
            ("body", theme.typography.body), ("secondary", theme.typography.secondary),
            ("caption", theme.typography.caption), ("monospaced", theme.typography.monospaced),
        ]
        return VStack(alignment: .leading, spacing: 6) {
            ForEach(entries, id: \.0) { name, font in
                Text(verbatim: name).font(font)
            }
        }
    }

    private func numbers(_ values: [(String, CGFloat)]) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(values, id: \.0) { name, value in
                LabeledContent {
                    Text(verbatim: value.formatted())
                } label: {
                    Text(verbatim: name).font(.callout.monospaced())
                }
            }
        }
    }
}

/// 仅用于令牌展示的列表化；公开令牌指标变化时这里需同步，否则新令牌不会出现在页面上。
private extension EControlTheme.Spacing {
    var values: [(String, CGFloat)] {
        [("inline", inline), ("fieldLabel", fieldLabel), ("controlGroup", controlGroup), ("formRow", formRow),
         ("group", group), ("section", section), ("cardInset", cardInset)]
    }
}

private extension EControlTheme.Size {
    var values: [(String, CGFloat)] {
        [("iconGlyph", iconGlyph), ("iconHit", iconHit), ("action", action), ("field", field),
         ("search", search), ("row", row), ("toolbarAction", toolbarAction)]
    }
}

private extension EControlTheme.Radius {
    var values: [(String, CGFloat)] { [("field", field), ("card", card), ("group", group)] }
}
#endif
