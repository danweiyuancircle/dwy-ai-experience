#if os(macOS)
import SwiftUI
import AppKit
import EMacKit

/// 可嵌入的 Mac 组件目录。宿主拥有窗口和项目组合；本视图不修改主题中心或用户偏好。
/// 项目内容不应再包含整页 ScrollView，详情区已提供滚动承载与局部环境。
public struct EPlayground<ProjectContent: View>: View {
    @Environment(\.eControlTheme) private var theme
    @Environment(\.locale) private var locale
    @Environment(\.colorScheme) private var scheme
    private var openSettings: (() -> Void)?
    @State private var selection: EPlaygroundSelection? = EPlaygroundLaunch.current.selection
    @State private var query = ""
    @State private var previewOptions = EPlaygroundLaunch.current.options
    @State private var showPreviewSettings = false
    private let projectTitle: Text?
    private let projectContent: ProjectContent

    public init(projectTitle: Text, @ViewBuilder projectContent: () -> ProjectContent) {
        self.projectTitle = projectTitle
        self.projectContent = projectContent()
    }

    public var body: some View {
        Group {
            if openSettings != nil {
                content.toolbar {
                    ToolbarItem(placement: .navigation) { guidesButton }
                    ToolbarItem(placement: .primaryAction) { previewButton }
                }
            } else {
                VStack(spacing: 0) {
                    HStack {
                        guidesButton
                        Spacer()
                        previewButton
                    }
                    .padding(.horizontal, 16).padding(.vertical, 8)
                    Divider()
                    content
                }
            }
        }
        .frame(minWidth: 640, minHeight: 500)
    }

    private var guidesButton: some View {
        Button { selection = .foundation(.guides) } label: {
            Label { Text("Integration guides", bundle: .module) } icon: { Image(lucide: "book") }
        }
        .help(Text("Integration guides", bundle: .module))
    }

    private var previewButton: some View {
        Button { showPreviewSettings.toggle() } label: {
            Label { Text("Preview settings", bundle: .module) } icon: {
                Image(lucide: "sliders-horizontal")
            }
        }
        .accessibilityIdentifier("playground.preview.settings")
        .popover(isPresented: $showPreviewSettings, arrowEdge: .bottom) {
            EPreviewControls(options: $previewOptions).padding(16).frame(width: 340)
        }
    }

    @State private var menu = EPlaygroundLaunch.current.selection.menu

    private var content: some View {
        NavigationSplitView {
            List(selection: $selection) {
                if menu == .basic && matches("Component overview") {
                    Label { Text("Component overview", bundle: .module) } icon: { Image(lucide: "layout-grid") }
                        .tag(EPlaygroundSelection.foundation(.overview))
                        .accessibilityIdentifier("playground.overview.row")
                }
                if menu == .basic {
                    let pages = EPageTemplate.allCases.filter {
                        matches("Page templates", table: "Pages") || $0.title(locale: locale).localizedStandardContains(query)
                            || $0.rawValue.localizedStandardContains(query)
                            || $0.source.symbol.localizedStandardContains(query)
                    }
                    if !pages.isEmpty {
                        Section {
                            ForEach(pages, id: \.self) { page in
                                Text(verbatim: page.title(locale: locale))
                                    .tag(EPlaygroundSelection.page(page))
                                    .accessibilityIdentifier("playground.pages.\(page.rawValue)")
                            }
                        } header: { Text("Page templates", tableName: "Pages", bundle: .module) }
                    }
                }
                if menu == .business {
                    if matches("Workspace") || matches("Business settings") || EPlaygroundComponent.settingsPanel.matches(query) {
                        Section {
                            if matches("Workspace") {
                                Label { Text("Workspace", bundle: .module) } icon: { Image(lucide: "app-window") }
                                    .tag(EPlaygroundSelection.foundation(.workspace))
                            }
                            if matches("Business settings") || EPlaygroundComponent.settingsPanel.matches(query) {
                                Label { Text("Business settings", bundle: .module) } icon: { Image(lucide: "settings") }
                                    .tag(EPlaygroundSelection.component(.settingsPanel))
                                    .accessibilityIdentifier("playground.\(EPlaygroundComponent.settingsPanel.id).row")
                            }
                        } header: { Text("App examples", bundle: .module) }
                    }
                } else {
                    ForEach(EPlaygroundCategory.allCases) { category in
                        let components = components(in: category)
                        if !components.isEmpty {
                            Section {
                                ForEach(components) { component in
                                    Text(verbatim: component.symbol)
                                        .tag(EPlaygroundSelection.component(component))
                                        .accessibilityIdentifier("playground.\(component.id).row")
                                }
                            } header: {
                                Text(LocalizedStringKey(category.rawValue), bundle: .module)
                            }
                        }
                    }
                }
                if !capabilities.isEmpty {
                    Section {
                        ForEach(capabilities) { item in
                            Label {
                                Text(item.title, tableName: "Capabilities", bundle: .module)
                            } icon: { Image(lucide: item.symbol) }
                            .tag(EPlaygroundSelection.capability(item))
                        }
                    } header: {
                        if menu == .basic { Text("System capabilities", bundle: .module) }
                        else { Text("Business workflows", bundle: .module) }
                    }
                }
                if menu == .basic && (matches("Theme and tokens") || matches("Interaction animations")) {
                    Section {
                        if matches("Theme and tokens") {
                            Text("Theme and tokens", bundle: .module)
                                .tag(EPlaygroundSelection.foundation(.tokens))
                                .accessibilityIdentifier("playground.tokens.row")
                        }
                        if matches("Interaction animations") {
                            Text("Interaction animations", bundle: .module)
                                .tag(EPlaygroundSelection.foundation(.motion))
                                .accessibilityIdentifier("playground.motion.row")
                        }
                    } header: { Text("Foundations", bundle: .module) }
                }
                if menu == .business, let projectTitle, query.isEmpty {
                    Section {
                        projectTitle.tag(EPlaygroundSelection.project)
                            .accessibilityIdentifier("playground.project.row")
                    } header: { Text("Project compositions", bundle: .module) }
                }
            }
            .listStyle(.sidebar)
            .safeAreaInset(edge: .top, spacing: 0) {
                ESegmented(Text("Components", bundle: .module), selection: $menu) {
                    Text("Basic components", bundle: .module).tag(EPlaygroundSelection.Menu.basic)
                    Text("Business components", bundle: .module).tag(EPlaygroundSelection.Menu.business)
                }
                .labelsHidden()
                .padding(theme.spacing.controlGroup)
                .onChange(of: menu) {
                    query = ""
                    selection = menu == .basic ? .foundation(.overview) : .component(.settingsPanel)
                }
            }
            .searchable(text: $query, placement: .sidebar, prompt: Text("Search components", bundle: .module))
            .navigationSplitViewColumnWidth(min: 235, ideal: 265, max: 340)
        } detail: {
            Group {
                switch selection {
                case .foundation(.overview):
                    EPlaygroundOverview(options: previewOptions) { selection = .component($0) }
                case .page(let page):
                    VStack(spacing: 0) {
                        page.preview
                            .id(page)
                            .eControlTheme(previewOptions.theme(theme))
                            .environment(\.locale, previewOptions.locale ?? locale)
                            .environment(\.colorScheme, previewOptions.scheme ?? scheme)
                        Divider()
                        HStack {
                            Text(verbatim: page.invocation).font(.caption.monospaced()).foregroundStyle(theme.colors.secondaryText)
                                .textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
                            Spacer()
                            Button {
                                query = ""
                                selection = .component(page.source)
                            } label: { Text("Usage and code", tableName: "Pages", bundle: .module) }
                        }
                        .padding(theme.spacing.controlGroup)
                    }
                case .component(let component):
                    EPlaygroundDetail(component: component, options: previewOptions).id(component)
                case .foundation(.workspace):
                    EWorkspacePreview {
                        if let openSettings { openSettings() } else { selection = .component(.settingsPanel) }
                    }
                    .eControlTheme(previewOptions.theme(theme))
                    .environment(\.locale, previewOptions.locale ?? locale)
                    .environment(\.colorScheme, previewOptions.scheme ?? scheme)
                case .foundation(.guides):
                    EIntegrationGuides()
                case .capability(let item):
                    ECapabilityPreview(item: item)
                        .eControlTheme(previewOptions.theme(theme))
                        .environment(\.locale, previewOptions.locale ?? locale)
                        .environment(\.colorScheme, previewOptions.scheme ?? scheme)
                case .foundation(.tokens):
                    EPlaygroundTokensDetail(options: previewOptions)
                case .foundation(.motion):
                    EPlaygroundMotion(options: previewOptions)
                case .project:
                    EPlaygroundProjectDetail(title: projectTitle, content: projectContent, options: previewOptions)
                case nil:
                    Text("Select a component", bundle: .module).frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .frame(minWidth: 420, maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func matches(_ key: String, table: String? = nil) -> Bool {
        query.isEmpty || key.localizedStandardContains(query)
            || Bundle.module.localizedString(forKey: key, value: nil, table: table).localizedStandardContains(query)
    }

    private var capabilities: [ECapabilityItem] {
        ECapabilityItem.allCases.filter {
            EPlaygroundSelection.capability($0).menu == menu && matches($0.id, table: "Capabilities")
        }
    }

    private func components(in category: EPlaygroundCategory) -> [EPlaygroundComponent] {
        EPlaygroundComponent.catalogComponents.filter {
            $0.category == category && EPlaygroundSelection.component($0).menu == menu && $0.matches(query)
        }
    }
}

public extension EPlayground where ProjectContent == EmptyView {
    /// 仅展示库内组件；不会创建空的项目业务模块。
    init() {
        projectTitle = nil
        projectContent = EmptyView()
    }

    /// 独立窗口将预览操作放入原生工具栏，宿主负责展示附属设置面板。
    init(openSettings: @escaping () -> Void) {
        self.init()
        self.openSettings = openSettings
    }
}

enum EPlaygroundSelection: Hashable {
    enum Menu { case basic, business }

    var menu: Menu {
        switch self {
        case .component(.settingsPanel), .foundation(.workspace), .project: .business
        case .capability(let item):
            switch item {
            case .account, .purchase, .help, .review, .sync, .shortcuts: .business
            case .permissions, .files, .windows, .logs, .cache, .formatting: .basic
            }
        case .component, .foundation, .page: .basic
        }
    }

    case component(EPlaygroundComponent)
    case page(EPageTemplate)
    case foundation(EPlaygroundLaunch.FoundationPage)
    case capability(ECapabilityItem)
    case project
}

extension EPlaygroundLaunch {
    var selection: EPlaygroundSelection {
        if let template { return .page(template) }
        if let capability { return .capability(capability) }
        if let component { return .component(component) }
        return .foundation(foundation ?? .overview)
    }
}

private struct EPlaygroundDetail: View {
    @Environment(\.eControlTheme) private var theme
    @Environment(\.locale) private var locale
    let component: EPlaygroundComponent
    let options: EPreviewOptions
    @State private var resetID = 0
    @State private var scenario: EPlaygroundScenario
    @State private var copyResult: LocalizedStringResource?
    @State private var showDocumentation = false
    @State private var showSwift = false

    init(component: EPlaygroundComponent, options: EPreviewOptions) {
        self.component = component
        self.options = options
        _scenario = State(initialValue: EPlaygroundLaunch.current.initialScenario(for: component))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 16) {
                        heading
                        Spacer(minLength: 0)
                        controls
                    }
                    VStack(alignment: .leading, spacing: 10) {
                        heading
                        controls
                    }
                }
                EPreviewArea(options: options) {
                    EPlaygroundFixture(component: component, scenario: scenario)
                        .id(resetID)
                        .disabled(scenario == .disabled)
                }
                documentation
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var heading: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(verbatim: component.symbol).font(.title2).accessibilityAddTraits(.isHeader)
            Text(verbatim: "\(component.id) · \(component.module) · \(component.minimumOS)")
                .font(.caption).foregroundStyle(theme.colors.secondaryText).textSelection(.enabled)
        }
    }

    private var controls: some View {
        EActionGroup {
            EDropdown(resource("Example state"), selection: $scenario, options: component.scenarios.map { item in
                EDropdownOption(item, Text(LocalizedStringKey(item.rawValue), bundle: .module))
            })
            .fixedSize()
            .accessibilityIdentifier("playground.\(component.id).state")
            EButton(resource("Reset example")) { resetID += 1 }
                .accessibilityIdentifier("playground.\(component.id).reset")
        }
    }

    @ViewBuilder private var documentation: some View {
        switch Result(catching: {
            try EPlaygroundCatalog.documentation(for: component, locale: options.locale ?? locale)
        }) {
        case .success(let document):
            VStack(alignment: .leading, spacing: 12) {
                Text(verbatim: document.summary).textSelection(.enabled)
                    .foregroundStyle(theme.colors.secondaryText)
                EActionGroup {
                    EButton(resource("Copy Swift example")) { copy(document.swift) }
                        .accessibilityIdentifier("playground.\(component.id).copy-swift")
                    EButton(resource("Copy Markdown")) { copy(document.markdown) }
                        .accessibilityIdentifier("playground.\(component.id).copy-markdown")
                }
                if let copyResult { Text(copyResult).font(.caption) }
                Divider()
                DisclosureGroup {
                    capabilityList(document.capabilities).padding(.top, 8)
                } label: {
                    Text("Supported capabilities", bundle: .module)
                }
                DisclosureGroup(isExpanded: $showDocumentation) {
                    Text(verbatim: document.markdown).textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityIdentifier("playground.\(component.id).documentation")
                } label: {
                    Text("Usage and constraints", bundle: .module)
                }
                DisclosureGroup(isExpanded: $showSwift) {
                    ScrollView(.horizontal) {
                        Text(verbatim: document.swift).font(.body.monospaced()).textSelection(.enabled)
                            .accessibilityIdentifier("playground.\(component.id).source")
                    }
                } label: {
                    Text("Swift example", bundle: .module)
                }
            }
        case .failure(let error):
            EText(verbatim: error.localizedDescription, tone: .error)
        }
    }

    private func capabilityList(_ capabilities: [EPlaygroundCatalog.Capability]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(capabilities, id: \.self) { capability in
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Image(lucide: "circle-check").foregroundStyle(theme.colors.success).accessibilityHidden(true)
                    (Text(verbatim: capability.title).bold() + Text(verbatim: " — " + capability.detail))
                        .textSelection(.enabled)
                }
            }
        }
        .accessibilityIdentifier("playground.\(component.id).capabilities")
    }

    private func copy(_ text: String) {
        NSPasteboard.general.clearContents()
        copyResult = NSPasteboard.general.setString(text, forType: .string)
            ? resource("Copied") : resource("Could not write to the clipboard")
    }

    private func resource(_ key: String.LocalizationValue) -> LocalizedStringResource {
        LocalizedStringResource(key, bundle: .atURL(Bundle.module.bundleURL))
    }
}

private struct EPlaygroundProjectDetail<Content: View>: View {
    @Environment(\.eControlTheme) private var theme
    let title: Text?
    let content: Content
    let options: EPreviewOptions
    @State private var resetID = 0

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        if let title { title.font(.title2).accessibilityAddTraits(.isHeader) }
                        Text("Project examples are supplied and documented by the host", bundle: .module)
                            .font(.caption).foregroundStyle(theme.colors.secondaryText)
                    }
                    Spacer()
                    EButton(LocalizedStringResource("Reset example", bundle: .atURL(Bundle.module.bundleURL))) { resetID += 1 }
                        .accessibilityIdentifier("playground.project.reset")
                }
                EPreviewArea(options: options) { content.id(resetID) }
            }
            .padding(20)
        }
    }
}

enum EPlaygroundScenario: String, CaseIterable, Identifiable {
    case normal = "Normal"
    case disabled = "Disabled"
    case busy = "Busy"
    case invalid = "Invalid"
    case empty = "Empty"
    var id: String { rawValue }
}

extension EPlaygroundLaunch {
    /// 启动参数的状态只对目标组件生效，且必须是该组件支持的状态。
    func initialScenario(for component: EPlaygroundComponent) -> EPlaygroundScenario {
        self.component == component && component.scenarios.contains(scenario) ? scenario : .normal
    }
}

extension EPlaygroundComponent {
    var scenarios: [EPlaygroundScenario] {
        switch self {
        case .button, .proActionButton, .actionGroup: [.normal, .disabled, .busy]
        case .field: [.normal, .disabled, .invalid]
        case .form: [.normal, .disabled, .busy, .invalid]
        case .menu, .comboBox: [.normal, .disabled, .empty]
        default: [.normal, .disabled]
        }
    }
}

struct EPlaygroundFixture: View {
    let component: EPlaygroundComponent
    var scenario = EPlaygroundScenario.normal

    var body: some View {
        example
    }

    @ViewBuilder private var example: some View {
        switch component {
        case .button: ButtonExample(bundle: .module, isBusy: scenario == .busy)
        case .proActionButton: ProActionButtonExample(bundle: .module, isBusy: scenario == .busy)
        case .tabBar: TabsExample(bundle: .module)
        case .icon: IconExample(bundle: .module)
        case .image: ImageExample()
        case .sheet, .sheetCloseButton: SheetExample(bundle: .module)
        case .popover: PopoverExample(bundle: .module)
        case .helpButton: HelpButtonExample(bundle: .module)
        case .copyAction: CopyButtonExample(bundle: .module)
        case .shareLink: ShareButtonExample(bundle: .module)
        case .menu: DropdownExample(bundle: .module, isEmpty: scenario == .empty)
        case .action: ActionExample(bundle: .module)
        case .statusMenuLayout: StatusMenuLayoutExample()
        case .statusMenuRow: StatusMenuRowExample()
        case .actionGroup: ActionGroupExample(bundle: .module, isBusy: scenario == .busy)
        case .picker: SegmentedExample(bundle: .module)
        case .underlineTabs: UnderlineTabsExample(bundle: .module)
        case .toggle: ToggleExample(bundle: .module)
        case .inputView: InputExample(bundle: .module)
        case .searchField: SearchFieldExample(bundle: .module)
        case .comboBox: ComboBoxExample(bundle: .module, isEmpty: scenario == .empty)
        case .field: FieldExample(bundle: .module, isInvalid: scenario == .invalid)
        case .card: CardExample(bundle: .module)
        case .cardGrid: CardGridExample(bundle: .module)
        case .cardItem: CardItemExample(bundle: .module)
        case .settingsRow: SettingsGroupExample(bundle: .module)
        case .labelValue: LabelValueExample(bundle: .module)
        case .text: TextExample(bundle: .module)
        case .badge: BadgeExample(bundle: .module)
        case .tag: TagExample(bundle: .module)
        case .stateView: StateViewExample(bundle: .module).frame(height: 320)
        case .toast: ToastExample(bundle: .module)
        case .progressView: ProgressExample(bundle: .module)
        case .form: FormExample(bundle: .module, isBusy: scenario == .busy, isInvalid: scenario == .invalid)
        case .pageHeader: PageHeaderExample()
        case .managementPage: ManagementPageExample(bundle: .module).frame(height: 380)
        case .editorPage: EditorPageExample(bundle: .module).frame(height: 300)
        case .settingsPage: SettingsPageExample(bundle: .module).frame(height: 280)
        case .settingsPanel: BusinessSettingsPanelExample()
        case .itemGroup: ItemGroupExample()
        case .itemRow: ItemRowExample()
        case .sidebarItem: SidebarItemExample()
        case .applicationIcon: ApplicationIconExample()
        case .reorderableList: ReorderableListExample()
        case .managementListStyle: ManagementListStyleExample()
        }
    }
}
#endif
