#if os(iOS)
import SwiftUI
import EIosKit

/// 菜单项保留原生角色、分组和禁用语义。
struct DropdownExample: View {
    var isEmpty = false
    @State private var count = 0
    @State private var selected: Int?
    @State private var marked: Set<Int> = [0]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            EDropdown("Choose an option", selection: $selected, options: isEmpty ? [] : [
                EDropdownOption<Int?>(nil, "No selection"),
                EDropdownOption<Int?>(1, "First option", systemImage: "star"),
                EDropdownOption<Int?>(2, "Disabled option", disabled: true),
                EDropdownOption<Int?>(3, "Third option"),
            ])
            EDropdown("Multiple selection", selection: $marked, options: isEmpty ? [] : [
                EDropdownOption(0, "First"),
                EDropdownOption(1, "Second"),
            ])
            EDropdown {
                EAction("First action") { count += 1 }
                EAction("Disabled action") {}.disabled(true)
                Divider()
                EAction("Dangerous action", role: .destructive) { count += 1 }
            } label: {
                Label("More actions", lucide: "circle-ellipsis")
            }
            Text("Action count: \(count)")
        }
    }
}
#endif
