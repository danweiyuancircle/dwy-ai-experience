#if os(macOS)
import SwiftUI
import EMacKit

/// 宿主维护查询词并决定如何筛选，清空查询时恢复全部内容。
struct SearchFieldExample: View {
    var bundle: Bundle = .main
    @Environment(\.eControlTheme) private var theme
    @State private var query = ""
    private let names = ["Studio Mac", "MacBook Air", "iPhone"]

    var body: some View {
        VStack(alignment: .leading, spacing: theme.spacing.group) {
            ESearchField(LocalizedStringResource("Search devices", bundle: .atURL(bundle.bundleURL)), text: $query)
            let matches = names.filter { query.isEmpty || $0.localizedStandardContains(query) }
            if matches.isEmpty {
                Text("No matching devices", bundle: bundle).foregroundStyle(theme.colors.secondaryText)
            }
            ForEach(matches, id: \.self) { name in Text(verbatim: name) }
        }
        .frame(maxWidth: 360, alignment: .leading)
    }
}
#endif
