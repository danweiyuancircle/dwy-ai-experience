#if os(macOS)
import SwiftUI
import EMacKit

/// 示例只记录选择，不连接设备或启动应用。
struct CardGridExample: View {
    private let bundle: Bundle
    @State private var selection: String?

    init(bundle: Bundle = .main) {
        self.bundle = bundle
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Devices", bundle: bundle).font(.headline)
            ECardGrid(.summary, minimumColumnWidth: 280) {
                ForEach(["Mi TV", "Pixel 9"], id: \.self) { name in
                    ECardItem(title: Text(verbatim: name), detail: Text("Online", bundle: bundle),
                              action: { selection = name }) {
                        EIcon(name == "Mi TV" ? "tv" : "smartphone")
                    }
                    .eActionSelected(selection == name)
                }
            }

            Text("Applications", bundle: bundle).font(.headline)
            ECardGrid(.tile) {
                app("Camera", icon: "camera")
                app("Calendar", icon: "calendar")
                app("Settings", icon: "settings")
            }
            ELabelValue(Text("Selection", bundle: bundle),
                        value: selection.map { Text(verbatim: $0) } ?? Text("No selection", bundle: bundle))
        }
    }

    private func app(_ name: String.LocalizationValue, icon: String) -> some View {
        let title = String(localized: name, bundle: bundle)
        return ECardItem(title: Text(verbatim: title), action: { selection = title }) {
            EIcon(icon)
        }
        .eActionSelected(selection == title)
    }
}
#endif
