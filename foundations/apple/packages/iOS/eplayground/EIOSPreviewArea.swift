#if os(iOS)
import SwiftUI
import EIosKit

/// 把预览选项只应用到子树；不调用 EThemeManager，不写用户偏好。
/// 系统弹框（alert）由 UIKit 承载，不跟随子树明暗覆盖，需要验证深色弹框时请切换系统外观。
struct EIOSPreviewArea<Content: View>: View {
    let options: IOSPreviewOptions
    @ViewBuilder let content: Content

    @Environment(\.eControlTheme) private var inherited
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.eControlPlacement) private var placement

    var body: some View {
        let theme = options.resolvedTheme(inherited)
        let size: DynamicTypeSize = switch options.scale {
        case .small: EBusinessTextSize.small.applying(to: typeSize)
        case .standard: typeSize
        case .large: EBusinessTextSize.large.applying(to: typeSize)
        case .accessibility: .accessibility2
        }
        content
            .padding(theme.spacing.group)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(theme.colors.background, in: RoundedRectangle(cornerRadius: theme.radius.card, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: theme.radius.card, style: .continuous)
                    .strokeBorder(theme.colors.border, lineWidth: theme.borderWidth)
            }
            .eControlTheme(theme)
            .environment(\.locale, options.language == .inherit ? locale : Locale(identifier: options.language == .chinese ? "zh-Hans" : "en"))
            .eControlPlacement(options.material == .inherit ? placement : options.floatingPlacement ? .floating : .content)
            .dynamicTypeSize(size)
            .modifier(ESchemeOverride(appearance: options.appearance))
    }

}

extension IOSPreviewOptions {
    func resolvedTheme(_ inherited: EControlTheme) -> EControlTheme {
        if brand == .standard { return .standard }
        guard alternateBrand else { return inherited }
        var theme = inherited
        theme.accent = EAccentColors(
            light: .indigo, onLight: .white, dark: .cyan, onDark: .black,
            highContrastLight: .black, onHighContrastLight: .white,
            highContrastDark: .white, onHighContrastDark: .black
        )
        return theme
    }
}

/// system 不覆盖，继承宿主环境。
private struct ESchemeOverride: ViewModifier {
    let appearance: IOSPreviewOptions.Appearance

    func body(content: Content) -> some View {
        switch appearance {
        case .system: content
        case .light: content.environment(\.colorScheme, .light)
        case .dark: content.environment(\.colorScheme, .dark)
        }
    }
}

/// 预览设置面板：切换组件时保留，关闭 Playground 后不保存。
struct EIOSPreviewControls: View {
    @Binding var options: IOSPreviewOptions
    @Environment(\.locale) private var locale
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var systemScheme
    @Environment(\.dynamicTypeSize) private var systemTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        let text = IOSPlaygroundChrome(locale: locale)
        NavigationStack {
            Form {
                Section {
                    ESettingsGroup {
                        ESettingsRow.picker(Text(text("Appearance", "外观")), selection: $options.appearance,
                                            options: IOSPreviewOptions.Appearance.allCases.map { item in
                            EDropdownOption(item, Text(verbatim: item.title.resolve(locale)))
                        })
                        .accessibilityIdentifier("playground.preview.appearance")
                        ESettingsRow.picker(Text(text("Language", "语言")), selection: $options.language, options: [
                            EDropdownOption(IOSPreviewOptions.Language.inherit, Text(text("Inherit", "跟随宿主"))),
                            EDropdownOption(IOSPreviewOptions.Language.chinese, Text("简体中文")),
                            EDropdownOption(IOSPreviewOptions.Language.english, Text("English")),
                        ])
                        ESettingsRow.picker(Text(text("Text size", "字号")), selection: $options.scale, options: [
                            EDropdownOption(IOSPreviewOptions.TextScale.small, Text(text("Small", "小号"))),
                            EDropdownOption(IOSPreviewOptions.TextScale.standard, Text(text("Standard", "标准"))),
                            EDropdownOption(IOSPreviewOptions.TextScale.large, Text(text("Large", "大号"))),
                            EDropdownOption(IOSPreviewOptions.TextScale.accessibility, Text(text("Accessibility", "辅助字号"))),
                        ]).accessibilityIdentifier("playground.preview.large-text")
                        ESettingsRow.picker(Text(text("Accent", "主题色")), selection: $options.brand, options: [
                            EDropdownOption(IOSPreviewOptions.Brand.inherit, Text(text("Inherit", "跟随宿主"))),
                            EDropdownOption(IOSPreviewOptions.Brand.standard, Text(text("Default", "默认蓝"))),
                            EDropdownOption(IOSPreviewOptions.Brand.alternate, Text(text("Indigo / Cyan", "靛蓝 / 青色"))),
                        ]).accessibilityIdentifier("playground.preview.brand")
                        ESettingsRow.picker(Text(text("Material", "材质")), selection: $options.material, options: [
                            EDropdownOption(IOSPreviewOptions.Material.inherit, Text(text("Automatic", "自动"))),
                            EDropdownOption(IOSPreviewOptions.Material.content, Text(text("Content", "普通"))),
                            EDropdownOption(IOSPreviewOptions.Material.floating, Text(text("Floating", "浮动"))),
                        ]).accessibilityIdentifier("playground.preview.placement")
                    }
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                } footer: {
                    Text(verbatim: text("These values only affect the preview area and are not saved.",
                                        "这些值只影响预览区域，不会保存。"))
                }
                Section {
                    Button(text("Use host settings", "恢复宿主设置")) { options.reset() }
                        .disabled(options.isDefault)
                        .accessibilityIdentifier("playground.preview.reset")
                }
                Section(text("System and accessibility", "系统与辅助功能")) {
                    status(text("Effective appearance", "实际外观"), systemScheme == .dark ? text("Dark", "深色") : text("Light", "浅色"))
                    status(text("Effective locale", "实际语言"), locale.identifier)
                    status("Dynamic Type", String(describing: systemTypeSize))
                    status("VoiceOver", voiceOver ? text("On", "开") : text("Off", "关"))
                    status(text("Reduce motion", "减弱动态效果"), reduceMotion ? text("On", "开") : text("Off", "关"))
                    status(text("Reduce transparency", "降低透明度"), reduceTransparency ? text("On", "开") : text("Off", "关"))
                    status(text("Increased contrast", "增强对比度"), contrast == .increased ? text("On", "开") : text("Off", "关"))
                }
            }
            .navigationTitle(text("Preview settings", "预览设置"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(text("Done", "完成")) { dismiss() }
                }
            }
        }
    }

    private func status(_ title: String, _ value: String) -> some View {
        LabeledContent {
            Text(verbatim: value)
        } label: {
            Text(verbatim: title)
        }
    }
}
#endif
