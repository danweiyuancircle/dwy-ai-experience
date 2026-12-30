import Foundation

struct EIOSGuide: Decodable, Identifiable, Sendable {
    let source: String
    let title: String
    let file: String
    let group: String
    let text: String
    var id: String { source }
    var url: URL? { Bundle.module.url(forResource: file, withExtension: nil, subdirectory: "Guides") }

    static let catalog = Result {
        guard let index = Bundle.module.url(forResource: "index", withExtension: "json", subdirectory: "Guides")
        else { throw CocoaError(.fileNoSuchFile) }
        return try JSONDecoder().decode([Self].self, from: Data(contentsOf: index))
    }
}

enum EIOSDestination: Hashable {
    case tokens, motion, workspace, account, permissions, data, guides
    case component(IOSPlaygroundComponent)

    static let foundations: [Self] = [.tokens, .motion, .guides]
    static let scenes: [Self] = [.workspace, .account, .permissions, .data]

    var label: (en: String, zh: String, icon: String) {
        switch self {
        case .tokens: ("Theme and tokens", "主题与设计令牌", "palette")
        case .motion: ("Motion and glass", "交互动效与玻璃材质", "layers")
        case .workspace: ("Library", "资料库样板", "panels-top-left")
        case .account: ("Account and settings", "账户与设置", "circle-user-round")
        case .permissions: ("Notification permissions", "通知权限", "bell")
        case .data: ("Cache and formatting", "缓存与格式化", "hard-drive")
        case .guides: ("Integration guides", "集成指南与示例", "book")
        case .component(let item): (item.symbol, item.chineseName, "layout-grid")
        }
    }

    func matches(_ query: String) -> Bool {
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if term.isEmpty { return true }
        if case .component(let item) = self { return item.matches(term) }
        if self == .tokens && IOSPlaygroundDestination.tokens.matches(term) { return true }
        if self == .workspace && "管理列表 网格 详情 速览 List Grid Detail Preview".localizedStandardContains(term) { return true }
        return label.en.localizedStandardContains(term) || label.zh.contains(term)
    }
}

#if os(iOS)
import SwiftUI
import EIosKit
import WebKit

struct EIOSGuides: View {
    @Environment(\.locale) private var locale
    @State private var query = ""

    var body: some View {
        let t = IOSPlaygroundChrome(locale: locale)
        switch EIOSGuide.catalog {
        case .failure(let error):
            ContentUnavailableView {
                Label(t("Unavailable", "无法读取指南"), lucide: "book")
            } description: {
                Text(error.localizedDescription)
            }
        case .success(let guides):
            let results = guides.filter { query.isEmpty || $0.title.localizedStandardContains(query)
                || $0.source.localizedStandardContains(query) || $0.text.localizedStandardContains(query) }
            List {
                ForEach(["guides", "examples"], id: \.self) { group in
                    Section(group == "guides" ? t("Documentation", "开发文档") : t("Examples", "接入示例")) {
                        ForEach(results.filter { $0.group == group }) { guide in
                            NavigationLink {
                                if let url = guide.url {
                                    EIOSReader(url: url).navigationTitle(guide.title).navigationBarTitleDisplayMode(.inline)
                                } else {
                                    ContentUnavailableView { Label(t("Unavailable", "无法读取指南"), lucide: "book") }
                                }
                            } label: { Text(verbatim: guide.title) }
                        }
                    }
                }
            }
            .overlay { if results.isEmpty { ContentUnavailableView.search(text: query) } }
            .searchable(text: $query, prompt: t("Search full text", "搜索指南全文"))
        }
    }
}

private struct EIOSReader: UIViewRepresentable {
    let url: URL
    func makeUIView(context: Context) -> WKWebView {
        let view = WKWebView()
        view.allowsBackForwardNavigationGestures = true
        view.loadFileURL(url, allowingReadAccessTo: url.deletingLastPathComponent())
        return view
    }
    func updateUIView(_ view: WKWebView, context: Context) {}
}
#endif
