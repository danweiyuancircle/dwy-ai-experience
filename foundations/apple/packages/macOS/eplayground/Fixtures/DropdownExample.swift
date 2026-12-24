#if os(macOS)
import SwiftUI
import EMacKit

/// 独立可复制示例；默认使用应用 bundle，Playground 显式注入其资源 bundle。
struct DropdownExample: View {
    @Environment(\.eControlTheme) private var theme
    private let bundle: Bundle
    @State private var count = 0
    @State private var enabled = false
    @State private var dark = false
    @State private var selected: String?
    @State private var marked: Set<Int> = [0]
    @State private var includeOption = true
    private let isEmpty: Bool

    init(bundle: Bundle = .main, isEmpty: Bool = false) {
        self.isEmpty = isEmpty
        self.bundle = bundle
    }

    private var options: [EDropdownOption<String?>] {
        if isEmpty { return [] }
        var choices: [EDropdownOption<String?>] = [
            EDropdownOption(nil, resource("No selection")),
            EDropdownOption("first", resource("First option"), systemImage: "star"),
            EDropdownOption("disabled", resource("Disabled option"), systemImage: "lock", disabled: true),
        ]
        if includeOption { choices.append(EDropdownOption("dynamic", resource("Dynamic option"))) }
        return choices
    }

    var body: some View {
        VStack(alignment: .leading, spacing: theme.spacing.group) {
            EDropdown(resource("Choose an option"), selection: $selected, options: options)
                .accessibilityIdentifier("playground.designkit.mac.menu.single")
            EToggle(resource("Include dynamic option"), isOn: $includeOption, style: .checkbox)
                .disabled(isEmpty)
            Text(verbatim: selected ?? "nil").accessibilityIdentifier("playground.designkit.mac.menu.selection")
            EDropdown(resource("Multiple selection"), selection: $marked, options: isEmpty ? [] : [
                EDropdownOption(0, resource("First")),
                EDropdownOption(1, resource("Second")),
            ])
            EActionGroup {
                EDropdown(resource("Actions"), systemImage: "sliders-horizontal") {
                    EAction(resource("Run action")) { count += 1 }
                }.accessibilityIdentifier("playground.designkit.mac.menu.icon-trigger")
                EDropdown(resource("Run action"), systemImage: "camera", primaryAction: { count += 1 }) {
                    EAction(resource("Save")) { count += 2 }
                }.accessibilityIdentifier("playground.designkit.mac.menu.split-trigger")
            }
            .controlSize(.small)
            EDropdown(resource("Text-only menu")) {
                EAction(resource("Run action")) { count += 1 }
                EAction(resource("Disabled action")) {}.disabled(true)
            }.accessibilityIdentifier("playground.designkit.mac.menu.text-only")
            EDropdown(resource("Icon menu")) {
                EAction(resource("Run action"), systemImage: "play") { count += 1 }
                EAction(resource("Disabled action"), systemImage: "eye-off") {}.disabled(true)
                EAction(resource("Destructive action"), systemImage: "trash", role: .destructive) { count += 1 }
            }.accessibilityIdentifier("playground.designkit.mac.menu.with-icons")
            EDropdown {
                Section {
                    EAction(resource("Run action")) { count += 1 }
                    EAction(resource("Save"), systemImage: "download") { count += 1 }
                    EAction(resource("Disabled action")) {}.disabled(true)
                } header: { Text("Actions", bundle: bundle) }
                Toggle(isOn: $enabled) {
                    Label { Text("Enabled", bundle: bundle) } icon: { Image(lucide: "bell") }
                }
                EDropdown {
                    EAction(resource("Retry"), systemImage: "refresh-cw") { count += 1 }
                    EDropdown(resource("Appearance")) {
                        Toggle(isOn: $dark) {
                            Label { Text("Dark", bundle: bundle) } icon: { Image(lucide: "moon") }
                        }
                    }
                } label: {
                    Label { Text("More actions", bundle: bundle) } icon: { Image(lucide: "folder") }
                }
                Divider()
                EAction(resource("Destructive action"), role: .destructive) { count += 1 }
            } label: {
                Label { Text("Mixed menu", bundle: bundle) } icon: { Image(lucide: "circle-ellipsis") }
            }.accessibilityIdentifier("playground.designkit.mac.menu.trigger")
            Text("Action count: \(count)", bundle: bundle).accessibilityIdentifier("playground.designkit.mac.menu.result")
            Text(dark ? LocalizedStringKey("Dark") : LocalizedStringKey("Light"), bundle: bundle)
            Text(enabled ? LocalizedStringKey("On") : LocalizedStringKey("Off"), bundle: bundle)
        }
    }

    private func resource(_ value: String.LocalizationValue) -> LocalizedStringResource {
        LocalizedStringResource(value, bundle: .atURL(bundle.bundleURL))
    }
}
#endif
