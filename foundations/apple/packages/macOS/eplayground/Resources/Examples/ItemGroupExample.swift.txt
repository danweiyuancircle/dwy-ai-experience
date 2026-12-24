#if os(macOS)
import SwiftUI
import EMacKit

struct ItemGroupExample: View {
    @State private var selected = "Studio"

    var body: some View {
        EItemGroup(.summary, maxVisibleRows: 3) {
            ForEach(["Studio", "Office", "Home", "Lab"], id: \.self) { name in
                EItemRow(systemImage: "monitor", action: { selected = name }) {
                    Text(verbatim: name)
                    Spacer()
                    if selected == name { EImage(systemName: "check") }
                }
            }
        }
        EItemGroup(.compact) {
            EItemRow(systemImage: "wifi", action: { selected = "Home" }) {
                Text(verbatim: "Home")
                Spacer()
                EImage(systemName: "chevron-right")
            }
        }
    }
}
#endif
