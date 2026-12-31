#if os(macOS)
import Foundation

/// 稳定组件身份，不随标题、语言或目录位置变化。辅助值类型随所属组件说明。
public enum EPlaygroundComponent: String, CaseIterable, Identifiable, Sendable {
    case button = "button"
    case proActionButton = "pro-action-button"
    case icon = "icon"
    case image = "image"
    case sheet = "sheet"
    case popover = "popover"
    case helpButton = "help-button"
    /// Keeps the original link to the close-button example now hosted on the sheet page.
    case sheetCloseButton = "sheet-close-button"
    case copyAction = "copy-action"
    case shareLink = "share-link"
    case menu = "menu"
    case action = "action"
    case statusMenuLayout = "status-menu-layout"
    case statusMenuRow = "status-menu-row"
    case actionGroup = "action-group"
    case tabBar = "tab-bar"
    case picker = "picker"
    case underlineTabs = "underline-tabs"
    case toggle = "toggle"
    case inputView = "input-view"
    case searchField = "search-field"
    case comboBox = "combo-box"
    case field = "field"
    case card = "card"
    case cardGrid = "card-grid"
    case cardItem = "card-item"
    case settingsRow = "settings-row"
    case labelValue = "label-value"
    case text = "text"
    case badge = "badge"
    case tag = "tag"
    case stateView = "state-view"
    case toast = "toast"
    case progressView = "progress-view"
    case form = "form"
    case pageHeader = "page-header"
    case managementPage = "management-page"
    case editorPage = "editor-page"
    case settingsPage = "settings-page"
    case settingsPanel = "settings-panel"
    case itemGroup = "item-group"
    case itemRow = "item-row"
    case sidebarItem = "sidebar-item"
    case applicationIcon = "application-icon"
    case reorderableList = "reorderable-list"
    case managementListStyle = "management-list-style"

    public var id: String { "designkit.mac." + rawValue }
    public var module: String { "EMacKit" }
    public var minimumOS: String { "macOS 26.0" }

    public var symbol: String {
        switch self {
        case .button: "EButton"
        case .proActionButton: "EProActionButton"
        case .icon: "EIcon"
        case .image: "EImage"
        case .sheet: "ESheet"
        case .popover: "EPopover"
        case .helpButton: "EHelpButton"
        case .sheetCloseButton: "ESheetCloseButton"
        case .copyAction: "ECopyButton"
        case .shareLink: "EShareButton"
        case .menu: "EDropdown"
        case .action: "EAction"
        case .statusMenuLayout: "EStatusMenuLayout"
        case .statusMenuRow: "EStatusMenuRow"
        case .actionGroup: "EActionGroup"
        case .tabBar: "ETabs"
        case .picker: "ESegmented"
        case .underlineTabs: "EUnderlineTabs"
        case .toggle: "EToggle"
        case .inputView: "EInput"
        case .searchField: "ESearchField"
        case .comboBox: "EComboBox"
        case .field: "EField"
        case .card: "ECard"
        case .cardGrid: "ECardGrid"
        case .cardItem: "ECardItem"
        case .settingsRow: "ESettingsGroup"
        case .labelValue: "ELabelValue"
        case .text: "EText"
        case .badge: "EBadge"
        case .tag: "ETag"
        case .stateView: "EStateView"
        case .toast: "EToast"
        case .progressView: "EProgress"
        case .form: "EForm"
        case .pageHeader: "EPageHeader"
        case .managementPage: "EManagementPage"
        case .editorPage: "EEditorPage"
        case .settingsPage: "ESettingsPage"
        case .settingsPanel: "EBusinessSettingsPanel"
        case .itemGroup: "EItemGroup"
        case .itemRow: "EItemRow"
        case .sidebarItem: "ESidebarItem"
        case .applicationIcon: "EApplicationIcon"
        case .reorderableList: "EReorderableList"
        case .managementListStyle: "EManagementListStyle"
        }
    }

    var exampleComponent: Self { self == .sheetCloseButton ? .sheet : self }

    static let catalogComponents = allCases.filter { $0.exampleComponent == $0 }

    var fixtureName: String {
        switch self {
        case .button: "ButtonExample"
        case .proActionButton: "ProActionButtonExample"
        case .icon: "IconExample"
        case .image: "ImageExample"
        case .sheet: "SheetExample"
        case .popover: "PopoverExample"
        case .helpButton: "HelpButtonExample"
        case .sheetCloseButton: Self.sheet.fixtureName
        case .copyAction: "CopyButtonExample"
        case .shareLink: "ShareButtonExample"
        case .menu: "DropdownExample"
        case .action: "ActionExample"
        case .statusMenuLayout: "StatusMenuLayoutExample"
        case .statusMenuRow: "StatusMenuRowExample"
        case .actionGroup: "ActionGroupExample"
        case .tabBar: "TabsExample"
        case .picker: "SegmentedExample"
        case .underlineTabs: "UnderlineTabsExample"
        case .toggle: "ToggleExample"
        case .inputView: "InputExample"
        case .searchField: "SearchFieldExample"
        case .comboBox: "ComboBoxExample"
        case .field: "FieldExample"
        case .card: "CardExample"
        case .cardGrid: "CardGridExample"
        case .cardItem: "CardItemExample"
        case .settingsRow: "SettingsGroupExample"
        case .labelValue: "LabelValueExample"
        case .text: "TextExample"
        case .badge: "BadgeExample"
        case .tag: "TagExample"
        case .stateView: "StateViewExample"
        case .toast: "ToastExample"
        case .progressView: "ProgressExample"
        case .form: "FormExample"
        case .pageHeader: "PageHeaderExample"
        case .managementPage: "ManagementPageExample"
        case .editorPage: "EditorPageExample"
        case .settingsPage: "SettingsPageExample"
        case .settingsPanel: "BusinessSettingsPanelExample"
        case .itemGroup: "ItemGroupExample"
        case .itemRow: "ItemRowExample"
        case .sidebarItem: "SidebarItemExample"
        case .applicationIcon: "ApplicationIconExample"
        case .reorderableList: "ReorderableListExample"
        case .managementListStyle: "ManagementListStyleExample"
        }
    }

    var category: EPlaygroundCategory {
        switch self {
        case .button, .icon, .image, .sheet, .popover, .shareLink, .menu, .picker, .underlineTabs, .toggle, .searchField, .comboBox, .text, .progressView, .form:
            .native
        case .proActionButton, .sheetCloseButton, .copyAction, .statusMenuLayout, .statusMenuRow, .action, .actionGroup, .inputView,
             .field, .card, .cardGrid, .cardItem, .settingsRow, .labelValue, .badge, .tag, .stateView, .toast, .pageHeader,
             .managementPage, .editorPage,
             .settingsPage, .settingsPanel, .itemGroup, .itemRow, .sidebarItem, .applicationIcon, .reorderableList,
             .managementListStyle, .helpButton, .tabBar:
            .composition
        }
    }

    func matches(_ query: String) -> Bool {
        if self == .proActionButton, "eProLock 权益锁 专业操作按钮".localizedStandardContains(query) { return true }
        if self == .managementPage, "管理页面 设备管理 搜索 筛选 网格 列表".localizedStandardContains(query) { return true }
        if self == .editorPage, "编辑页面 编辑表单 保存 取消".localizedStandardContains(query) { return true }
        if self == .settingsPage, "设置页面 偏好设置".localizedStandardContains(query) { return true }
        if self == .stateView, "状态页面 空白 失败 重试".localizedStandardContains(query) { return true }
        if self == .cardGrid, "ECardGridLayout summary tile 卡片网格 设备网格 应用网格 自适应".localizedStandardContains(query) { return true }
        if self == .cardItem, "hover actions 卡片项 摘要卡 设备卡片 图标卡 悬停操作".localizedStandardContains(query) { return true }
        if self == .badge, "数字角标 圆点 未读".localizedStandardContains(query) { return true }
        if self == .tag, "分类标签 状态标签".localizedStandardContains(query) { return true }
        if self == .settingsPanel, "EBusinessStandardSettings logs feedback 日志 反馈 帮助与反馈".localizedStandardContains(query) { return true }
        if self == .itemGroup, "EItemGroup 分组列表 摘要行".localizedStandardContains(query) { return true }
        if self == .settingsRow, "ESettingsRow 设置分组 设置行".localizedStandardContains(query) { return true }
        if self == .menu, "EDropdownOption 下拉 菜单 单选 多选".localizedStandardContains(query) { return true }
        if self == .picker, "分段 单选 切换".localizedStandardContains(query) { return true }
        if self == .underlineTabs, "下划线 二级标签 分类".localizedStandardContains(query) { return true }
        if self == .image, "图片 资源".localizedStandardContains(query) { return true }
        if self == .icon, "icon symbol 图标 符号".localizedStandardContains(query) { return true }
        if self == .shareLink, "分享".localizedStandardContains(query) { return true }
        if self == .searchField, "搜索 筛选 查找".localizedStandardContains(query) { return true }
        if self == .inputView, "secure password clear textfield 密码 清空 输入 明文".localizedStandardContains(query) { return true }
        if self == .helpButton, "上下文帮助按钮".localizedStandardContains(query) { return true }
        if self == .progressView, "loading spinner 进度 进度条 通用加载 行内加载 局部加载 窗口加载 窗口全局加载".localizedStandardContains(query) { return true }
        let components = self == .sheet ? [self, .sheetCloseButton] : [self]
        return query.isEmpty || components.contains {
            $0.symbol.localizedStandardContains(query) || $0.id.localizedStandardContains(query)
        }
    }
}

enum EPlaygroundCategory: String, CaseIterable, Identifiable {
    case native = "Native controls"
    case composition = "Reusable compositions"
    var id: String { rawValue }
}

/// 包资源与展示/复制共用，缺失时抛错，不静默跳到其他组件。
public enum EPlaygroundCatalog {
    public static let version = "5.2.0"

    public struct Documentation: Sendable {
        public let markdown: String
        public let swift: String
        public let summary: String
        public let capabilities: [Capability]
    }

    /// 来自说明文档“Capabilities / 能力”节的单条能力；展示和测试共用，避免只靠整段 Markdown 阅读。
    public struct Capability: Sendable, Hashable {
        public let title: String
        public let detail: String
    }

    public enum ResourceError: Error, LocalizedError {
        case missing(String)
        case invalidDocumentation(String)
        case missingCapabilities(String)
        public var errorDescription: String? {
            switch self {
            case .missing(let path): "Missing Playground resource: \(path)"
            case .invalidDocumentation(let id): "Missing Playground purpose: \(id)"
            case .missingCapabilities(let id): "Missing Playground capabilities: \(id)"
            }
        }
    }

    /// 简体中文和英语分别有资源；其他语言使用英语说明，示例 locale 仍保持真实值。
    public static func documentation(for component: EPlaygroundComponent, locale: Locale) throws -> Documentation {
        let component = component.exampleComponent
        let language = locale.language.languageCode?.identifier == "zh" ? "zh-Hans" : "en"
        let markdown = try resource(component.rawValue, extension: "md", directory: "Documentation/\(language)")
        let lines = markdown.components(separatedBy: .newlines)
        guard let heading = lines.firstIndex(where: { $0 == "## Purpose" || $0 == "## 用途" }),
              let summary = lines.dropFirst(heading + 1).first(where: { !$0.isEmpty && !$0.hasPrefix("#") }) else {
            throw ResourceError.invalidDocumentation(component.id)
        }
        let capabilities = Self.capabilities(in: lines)
        guard !capabilities.isEmpty else { throw ResourceError.missingCapabilities(component.id) }
        return try Documentation(markdown: markdown,
                                 swift: resource(component.fixtureName + ".swift", extension: "txt", directory: "Examples"),
                                 summary: summary, capabilities: capabilities)
    }

    // 每条写作 "- 标题 — 说明"，不用表格，保证 Markdown 原文和结构化展示读到同一份内容。
    private static func capabilities(in lines: [String]) -> [Capability] {
        guard let heading = lines.firstIndex(where: { $0 == "## Capabilities" || $0 == "## 能力" }) else { return [] }
        return lines.dropFirst(heading + 1).prefix(while: { !$0.hasPrefix("## ") }).compactMap { line in
            guard line.hasPrefix("- "), let separator = line.range(of: " — ") else { return nil }
            return Capability(title: String(line[line.index(line.startIndex, offsetBy: 2)..<separator.lowerBound]),
                              detail: String(line[separator.upperBound...]))
        }
    }

    private static func resource(_ name: String, extension suffix: String, directory: String) throws -> String {
        guard let url = Bundle.module.url(forResource: name, withExtension: suffix, subdirectory: directory) else {
            throw ResourceError.missing(directory + "/" + name + "." + suffix)
        }
        return try String(contentsOf: url, encoding: .utf8)
    }
}
#endif
