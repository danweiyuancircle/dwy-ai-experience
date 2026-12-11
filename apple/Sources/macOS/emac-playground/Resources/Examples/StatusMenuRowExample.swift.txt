#if os(macOS)
import SwiftUI
import EMacUI

struct StatusMenuRowExample: View {
    @State private var submenus = EStatusMenuSubmenus<String>()
    @State private var dark = false

    var body: some View {
        EStatusMenuRow(title: Text("Appearance", bundle: .module), systemImage: "circle.lefthalf.filled",
                       subtitle: dark ? Text("Dark", bundle: .module) : Text("Light", bundle: .module),
                       isSelected: submenus.selection == "appearance", showsSubmenu: true) {
            submenus.select("appearance")
        }
        .eStatusMenuSubmenu("appearance", in: submenus) {
            VStack(spacing: 2) {
                choice(Text("Light", bundle: .module), symbol: "sun.max", dark: false)
                choice(Text("Dark", bundle: .module), symbol: "moon", dark: true)
            }
            .padding(6).frame(width: 170)
        }
        .frame(width: 240)
        .onDisappear { submenus.select(nil) }
    }

    private func choice(_ title: Text, symbol: String, dark: Bool) -> some View {
        EStatusMenuRow(title: title, systemImage: symbol, isSelected: self.dark == dark) {
            self.dark = dark
            submenus.select(nil)
        }
    }
}
#endif
