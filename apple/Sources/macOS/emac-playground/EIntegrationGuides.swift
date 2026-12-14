#if os(macOS)
import AppKit
import SwiftUI
import WebKit
import EMacUI

struct EIntegrationGuide: Decodable, Identifiable, Sendable {
    enum Group: String, Decodable { case guides, examples }

    let source: String
    let title: String
    let group: Group
    let file: String
    let text: String
    var id: String { source }

    static let catalog = Result<[Self], Error> {
        guard let url = Bundle.module.url(forResource: "index", withExtension: "json", subdirectory: "Guides") else {
            throw CocoaError(.fileNoSuchFile)
        }
        let guides = try JSONDecoder().decode([Self].self, from: Data(contentsOf: url))
        if let missing = guides.first(where: { $0.url == nil }) {
            throw CocoaError(.fileNoSuchFile, userInfo: [NSFilePathErrorKey: missing.file])
        }
        return guides
    }

    var url: URL? { Bundle.module.url(forResource: file, withExtension: nil, subdirectory: "Guides") }

    func matches(_ query: String) -> Bool {
        query.isEmpty || title.localizedStandardContains(query) || source.localizedStandardContains(query)
            || text.localizedStandardContains(query)
    }
}

/// 从随包资源浏览指南和真实接入示例；全文检索与相对链接均可离线使用。
struct EIntegrationGuides: View {
    @Environment(\.eControlTheme) private var theme
    @State private var query = ""
    @State private var history: [URL] = []

    var body: some View {
        switch EIntegrationGuide.catalog {
        case .success(let guides):
            if let url = history.last {
                VStack(alignment: .leading, spacing: 0) {
                    HStack {
                        Button { history.removeLast() } label: {
                            Label { Text("Back", bundle: .module) } icon: { Image(systemName: "chevron.backward") }
                        }
                        if history.count > 1 {
                            Button { history.removeAll() } label: { Text("Integration guides", bundle: .module) }
                        }
                    }
                    .padding(theme.spacing.group)
                    Divider()
                    EGuideReader(url: url, guides: guides, query: query, fontSize: theme.typography.nativeBodySize) {
                        history.append($0)
                    }
                }
            } else {
                catalog(guides)
            }
        case .failure(let error):
            ContentUnavailableView {
                Text("Guide unavailable", bundle: .module)
            } description: { Text(verbatim: error.localizedDescription) }
        }
    }

    private func catalog(_ guides: [EIntegrationGuide]) -> some View {
        let search = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let filtered = guides.filter { $0.matches(search) }
        return VStack(alignment: .leading, spacing: theme.spacing.group) {
            EPageHeader(title: Text("Integration guides", bundle: .module))
            ETextField(Text("Search guides and examples", bundle: .module), text: $query, type: .search,
                         clearTitle: Text("Clear search", bundle: .module))
            if filtered.isEmpty {
                ContentUnavailableView {
                    Text("No matching guides", bundle: .module)
                }
            } else {
                List {
                    section(Text("Integration guides", bundle: .module), guides: filtered.filter { $0.group == .guides })
                    section(Text("Integration examples", bundle: .module), guides: filtered.filter { $0.group == .examples })
                }
                .listStyle(.inset)
            }
        }
        .padding(theme.spacing.pageInset)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    @ViewBuilder private func section(_ title: Text, guides: [EIntegrationGuide]) -> some View {
        if !guides.isEmpty {
            Section {
                ForEach(guides) { guide in
                    Button {
                        if let url = guide.url { history.append(url) }
                    } label: {
                        VStack(alignment: .leading, spacing: theme.spacing.inline) {
                            Text(verbatim: guide.title).font(theme.typography.body)
                            Text(verbatim: guide.source).font(theme.typography.caption)
                                .foregroundStyle(theme.colors.secondaryText)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            } header: { title }
        }
    }
}

private struct EGuideReader: NSViewRepresentable {
    let url: URL
    let guides: [EIntegrationGuide]
    let query: String
    let fontSize: CGFloat
    let navigate: (URL) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(reader: self) }

    func makeNSView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.defaultWebpagePreferences.allowsContentJavaScript = false
        let view = WKWebView(frame: .zero, configuration: configuration)
        view.navigationDelegate = context.coordinator
        return view
    }

    func updateNSView(_ view: WKWebView, context: Context) {
        context.coordinator.reader = self
        view.pageZoom = fontSize / EControlTheme.standard.typography.nativeBodySize
        guard context.coordinator.loaded != url else { return }
        context.coordinator.loaded = url
        view.loadFileURL(url, allowingReadAccessTo: url.deletingLastPathComponent())
    }

    @MainActor final class Coordinator: NSObject, WKNavigationDelegate {
        var reader: EGuideReader
        var loaded: URL?
        init(reader: EGuideReader) { self.reader = reader }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            let term = reader.query.trimmingCharacters(in: .whitespacesAndNewlines)
            if !term.isEmpty, reader.url.fragment == nil {
                webView.find(term, configuration: WKFindConfiguration()) { _ in }
            }
        }

        func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction) async -> WKNavigationActionPolicy {
            guard let target = action.request.url else { return .cancel }
            if action.navigationType == .linkActivated {
                if target.isFileURL, reader.guides.contains(where: { $0.url?.path == target.path }) {
                    reader.navigate(target)
                } else if target.scheme == "https" || target.scheme == "http" {
                    NSWorkspace.shared.open(target)
                }
                return .cancel
            }
            return target.isFileURL ? .allow : .cancel
        }
    }
}
#endif
