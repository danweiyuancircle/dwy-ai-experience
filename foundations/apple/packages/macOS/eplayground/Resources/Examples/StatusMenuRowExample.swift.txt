#if os(macOS)
import SwiftUI
import EMacKit

struct StatusMenuRowExample: View {
    @Environment(\.eControlTheme) private var theme
    @State private var submenus = EStatusMenuSubmenus<String>()
    @State private var dark = false
    @State private var size = 16.0

    var body: some View {
        EStatusMenuRow(title: Text("Appearance", bundle: .module), systemImage: "circle.lefthalf.filled",
                       subtitle: dark ? Text("Dark", bundle: .module) : Text("Light", bundle: .module),
                       isSelected: submenus.selection == "appearance", showsSubmenu: true) {
            submenus.select("appearance")
        }
        .eStatusMenuSubmenu("appearance", in: submenus) {
            VStack(spacing: theme.spacing.controlGroup) {
                Text("Aa").font(.system(size: size))
                    .foregroundStyle(theme.colors.text)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .background(theme.colors.surface, in: RoundedRectangle(cornerRadius: theme.fieldRadius))
                    .environment(\.colorScheme, dark ? .dark : .light)
                Slider(value: $size, in: 12...32) { Text("Text size", bundle: .module) }
                choice(Text("Light", bundle: .module), symbol: "sun.max", dark: false)
                choice(Text("Dark", bundle: .module), symbol: "moon", dark: true)
            }
            .padding(theme.spacing.group).frame(width: 220)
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
