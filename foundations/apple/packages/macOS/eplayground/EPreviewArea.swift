#if os(macOS)
import SwiftUI
import AppKit
import EMacKit

/// 仅局部预览值；不写入 EThemeManager、ELocalizationManager 或 UserDefaults。
struct EPreviewOptions: Equatable {
    enum Accent { case inherit, system, indigo }
    var accent = Accent.inherit
    var appearance = 0
    var language = 0
    var density: EControlTheme.Density?
    var textSize = EBusinessTextSize.standard
    var placement = 0

    var scheme: ColorScheme? { appearance == 0 ? nil : appearance == 1 ? .light : .dark }
    var locale: Locale? { language == 0 ? nil : Locale(identifier: language == 1 ? "en" : "zh-Hans") }
    var controlPlacement: EControlPlacement? {
        switch placement {
        case 1: .content
        case 2: .toolbar
        case 3: .floating
        case 4: .contentToolbar
        default: nil
        }
    }
}

struct EPreviewControls: View {
    @Environment(\.eControlTheme) private var theme
    @Binding var options: EPreviewOptions
    @State private var showSystemInformation = false
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.colorScheme) private var inheritedScheme
    @Environment(\.locale) private var inheritedLocale

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Preview settings", bundle: .module).font(.headline)
            ESettingsGroup {
                ESettingsRow.picker(resource("Appearance"), selection: $options.appearance, options: [
                    EDropdownOption(0, Text("Inherit", bundle: .module)),
                    EDropdownOption(1, Text("Light", bundle: .module)),
                    EDropdownOption(2, Text("Dark", bundle: .module)),
                ]).accessibilityIdentifier("playground.preview.appearance")
                ESettingsRow.picker(resource("Accent color"), selection: $options.accent, options: [
                    EDropdownOption(EPreviewOptions.Accent.inherit, Text("Inherit", bundle: .module)),
                    EDropdownOption(EPreviewOptions.Accent.system, Text("System accent", bundle: .module)),
                    EDropdownOption(EPreviewOptions.Accent.indigo, Text("Indigo", bundle: .module)),
                ]).accessibilityIdentifier("playground.preview.accent")
                ESettingsRow.picker(resource("Language"), selection: $options.language, options: [
                    EDropdownOption(0, Text("Inherit", bundle: .module)),
                    EDropdownOption(1, Text("English", bundle: .module)),
                    EDropdownOption(2, Text("简体中文", bundle: .module)),
                ]).accessibilityIdentifier("playground.preview.locale")
                ESettingsRow.picker(resource("Density"), selection: $options.density, options: [
                    EDropdownOption<EControlTheme.Density?>(nil, Text("Inherit", bundle: .module)),
                    EDropdownOption<EControlTheme.Density?>(EControlTheme.Density.compact, Text("Compact", bundle: .module)),
                    EDropdownOption<EControlTheme.Density?>(EControlTheme.Density.standard, Text("Standard", bundle: .module)),
                    EDropdownOption<EControlTheme.Density?>(EControlTheme.Density.comfortable, Text("Comfortable", bundle: .module)),
                ]).accessibilityIdentifier("playground.preview.density")
                ESettingsRow.picker(resource("Text size"), selection: $options.textSize, options: [
                    EDropdownOption(EBusinessTextSize.small, Text("Small", bundle: .module)),
                    EDropdownOption(EBusinessTextSize.standard, Text("Standard", bundle: .module)),
                    EDropdownOption(EBusinessTextSize.large, Text("Large", bundle: .module)),
                ]).accessibilityIdentifier("playground.preview.large-text")
                ESettingsRow.picker(resource("Material placement"), selection: $options.placement, options: [
                    EDropdownOption(0, Text("Inherit", bundle: .module)),
                    EDropdownOption(1, Text("Content", bundle: .module)),
                    EDropdownOption(2, Text("Toolbar", bundle: .module)),
                    EDropdownOption(4, Text("Content toolbar", bundle: .module)),
                    EDropdownOption(3, Text("Floating", bundle: .module)),
                ]).accessibilityIdentifier("playground.preview.placement")
            }
            EButton(resource("Use host settings")) { options = EPreviewOptions() }
                .accessibilityIdentifier("playground.preview.reset")
            DisclosureGroup(isExpanded: $showSystemInformation) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(verbatim: ProcessInfo.processInfo.operatingSystemVersionString)
                    LabeledContent {
                        Text((options.scheme ?? inheritedScheme) == .dark ? LocalizedStringKey("Dark") : LocalizedStringKey("Light"), bundle: .module)
                    } label: { Text("Effective appearance", bundle: .module) }
                    LabeledContent {
                        Text(verbatim: (options.locale ?? inheritedLocale).identifier)
                    } label: { Text("Effective locale", bundle: .module) }
                    status("VoiceOver", enabled: voiceOver)
                    status("Reduce motion", enabled: reduceMotion)
                    status("Reduce transparency", enabled: reduceTransparency)
                    status("Increased contrast", enabled: contrast == .increased)
                    Text("Accessibility values are the actual system settings; change them in System Settings to verify behavior", bundle: .module)
                }
                .font(.caption).foregroundStyle(theme.colors.secondaryText).padding(.top, 8)
            } label: { Text("System and accessibility", bundle: .module) }
        }
    }

    private func status(_ title: LocalizedStringKey, enabled: Bool) -> some View {
        LabeledContent {
            Text(enabled ? LocalizedStringKey("On") : LocalizedStringKey("Off"), bundle: .module)
        } label: { Text(title, bundle: .module) }
    }

    private func resource(_ key: String.LocalizationValue) -> LocalizedStringResource {
        LocalizedStringResource(key, bundle: .atURL(Bundle.module.bundleURL))
    }
}

struct EPreviewArea<Content: View>: View {
    @Environment(\.eControlTheme) private var inheritedTheme
    @Environment(\.locale) private var inheritedLocale
    @Environment(\.colorScheme) private var inheritedScheme
    @Environment(\.eControlPlacement) private var inheritedPlacement
    @Environment(\.colorSchemeContrast) private var contrast
    let options: EPreviewOptions
    private let content: Content

    init(options: EPreviewOptions, @ViewBuilder content: () -> Content) {
        self.options = options
        self.content = content()
    }

    var body: some View {
        ELocalPreviewHost(scheme: options.scheme ?? inheritedScheme, increasedContrast: contrast == .increased) {
            content
                .eControlTheme(theme)
                .eControlPlacement(placement)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(16)
                .background(theme.colors.background, in: RoundedRectangle(cornerRadius: theme.cardRadius))
                .environment(\.locale, options.locale ?? inheritedLocale)
                .environment(\.colorScheme, options.scheme ?? inheritedScheme)
        }
        .frame(maxWidth: .infinity)
    }

    private var theme: EControlTheme {
        options.theme(inheritedTheme)
    }
    private var placement: EControlPlacement { options.controlPlacement ?? inheritedPlacement }
}

extension EPreviewOptions {
    func theme(_ inheritedTheme: EControlTheme) -> EControlTheme {
        var theme = density.map { inheritedTheme.applyingDensity($0) } ?? inheritedTheme
        switch accent {
        case .inherit: break
        case .system: theme.accent = Color(nsColor: .controlAccentColor)
        case .indigo: theme.accent = Color(nsColor: .systemIndigo)
        }
        return textSize.applying(to: theme)
    }
}

/// 独立 NSHostingView 让原生 AppKit 字段和动态 NSColor 也采用局部外观；禁止改祖先窗口。
private struct ELocalPreviewHost<Content: View>: NSViewRepresentable {
    let scheme: ColorScheme?
    let increasedContrast: Bool
    let content: Content

    init(scheme: ColorScheme?, increasedContrast: Bool, @ViewBuilder content: () -> Content) {
        self.scheme = scheme
        self.increasedContrast = increasedContrast
        self.content = content()
    }

    func makeNSView(context: Context) -> NSHostingView<EPreviewRoot<Content>> {
        let view = NSHostingView(rootView: EPreviewRoot(content: content))
        view.sizingOptions = [.intrinsicContentSize]
        return view
    }

    func updateNSView(_ view: NSHostingView<EPreviewRoot<Content>>, context: Context) {
        view.rootView = EPreviewRoot(content: content, width: view.rootView.width)
        if let scheme {
            let name: NSAppearance.Name = increasedContrast
                ? (scheme == .dark ? .accessibilityHighContrastDarkAqua : .accessibilityHighContrastAqua)
                : (scheme == .dark ? .darkAqua : .aqua)
            view.appearance = NSAppearance(named: name)
        } else {
            view.appearance = nil
        }
    }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView: NSHostingView<EPreviewRoot<Content>>, context: Context) -> CGSize? {
        // ScrollView 也会探测理想尺寸，只有实际可用宽度才参与换行和高度测量。
        guard let width = proposal.width, width.isFinite, width > 0 else { return nil }
        if nsView.rootView.width != width { nsView.rootView = EPreviewRoot(content: content, width: width) }
        return CGSize(width: width, height: nsView.fittingSize.height)
    }
}

private struct EPreviewRoot<Content: View>: View {
    let content: Content
    var width: CGFloat?
    var body: some View {
        // 试算宽度只用于测量换行高度，实际布局跟随宿主最终分配的宽度。
        content.frame(idealWidth: width, maxWidth: .infinity, alignment: .leading)
    }
}
#endif
