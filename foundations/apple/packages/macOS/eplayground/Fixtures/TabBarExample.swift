#if os(macOS)
import SwiftUI
import EMacKit

struct TabBarExample: View {
    @Environment(\.eControlTheme) private var theme
    private struct Page: Identifiable {
        let id: Int
        let title: String
    }
    var bundle: Bundle = .main
    @State private var pages = [Page(id: 0, title: "Home"), Page(id: 1, title: "MagicBox_M22"),
                                Page(id: 2, title: "Pixel 9")]
    @State private var selected: Int? = 1
    @State private var number = 2

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ETabBar(items: $pages, selection: $selected, canClose: { $0.id != 0 }, onAdd: {
                number += 1
                return Page(id: number, title: "Tab \(number)")
            }, title: title) { page in
                if page.id == 0 {
                    Image(lucide: "house")
                } else {
                    Circle().fill(page.id == 2 ? theme.colors.secondaryText : theme.colors.success)
                        .frame(width: 7, height: 7)
                }
            }
            if let page = pages.first(where: { $0.id == selected }) {
                title(page).font(.headline)
            }
        }
    }

    private func title(_ page: Page) -> Text {
        page.id == 0 ? Text("Home", bundle: bundle) : Text(verbatim: page.title)
    }
}
#endif
