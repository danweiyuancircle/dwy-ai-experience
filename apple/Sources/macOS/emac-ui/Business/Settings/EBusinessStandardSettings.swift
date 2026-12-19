#if os(macOS)
import SwiftUI

func settingsText(_ key: LocalizedStringKey) -> Text {
    Text(key, tableName: "Settings", bundle: .module)
}

/// 共享设置的固定分类。使用稳定 ID 保持侧栏选择与自动化标识。
public enum EBusinessSettingsCategory: String, CaseIterable {
    case general, hotkeys, unlock, developer, helpFeedback, about

    var label: (LocalizedStringKey, String) {
        switch self {
        case .general: ("General", "slider.horizontal.3")
        case .hotkeys: ("Shortcuts", "command")
        case .unlock: ("Unlock", "star.fill")
        case .developer: ("Developer Options", "hammer.fill")
        case .helpFeedback: ("Help and Feedback", "questionmark.bubble")
        case .about: ("About", "info.circle.fill")
        }
    }
}

/// 标准分类、顺序及图标由库提供。额外业务分类插在通用之后。
@MainActor
public struct EBusinessStandardSettings {
    let sections: [EBusinessSettingsSection]

    /// 使用库内默认偏好和快捷键存储的应用可直接装配整张设置表单。
    public init(
        preferences: EBusinessPreferences, shortcuts: EBusinessShortcutStore,
        unlock: EBusinessUnlockSettings, developer: EBusinessDeveloperSettings,
        help: EBusinessHelpSettings<some View>, about: EBusinessAboutSettings,
        customSections: [EBusinessSettingsSection] = []
    ) {
        self.init(customSections: customSections, general: { EBusinessGeneralSettings(preferences: preferences) },
                  shortcuts: { EBusinessShortcutsView(store: shortcuts) }, unlock: { unlock },
                  developer: developer, help: { help }, about: { about })
    }

    public init(
        customSections: [EBusinessSettingsSection] = [],
        title: (EBusinessSettingsCategory) -> Text? = { _ in nil },
        @ViewBuilder general: @escaping () -> some View,
        @ViewBuilder shortcuts: @escaping () -> some View,
        @ViewBuilder unlock: @escaping () -> some View,
        developer: EBusinessDeveloperSettings,
        @ViewBuilder help: @escaping () -> some View,
        @ViewBuilder about: @escaping () -> some View
    ) {
        func section<Content: View>(_ category: EBusinessSettingsCategory,
                                    @ViewBuilder content: @escaping () -> Content) -> EBusinessSettingsSection {
            let (label, icon) = category.label
            return EBusinessSettingsSection(id: category.rawValue, title: title(category) ?? settingsText(label),
                                           systemImage: icon, content: content)
        }
        var result = [section(.general, content: general)] + customSections
        result.append(section(.hotkeys, content: shortcuts))
        result.append(section(.unlock, content: unlock))
        #if DEBUG
        result.append(section(.developer) { developer })
        #endif
        result.append(section(.helpFeedback, content: help))
        result.append(section(.about, content: about))
        sections = result
    }
}

/// Debug 开发者选项。传 nil 时只展示应用自定义内容，Release 不编译控件及回调。
public struct EBusinessDeveloperSettings: View {
    #if DEBUG
    @Environment(\.eControlTheme) private var theme
    private let unlockAll: Binding<Bool>?
    private let title: Text
    private let detail: Text
    private let extra: () -> AnyView

    /// 宿主只改变调试态，不得写入真实购买权益。附加选项显示在同一页。
    public init(unlockAll: Binding<Bool>?, title: Text? = nil, detail: Text? = nil,
                @ViewBuilder additionalOptions: @escaping () -> some View = { EmptyView() }) {
        self.unlockAll = unlockAll
        self.title = title ?? settingsText("Unlock all features")
        self.detail = detail ?? settingsText("Turn on for lifetime access. Turn off to use actual entitlements.")
        extra = { AnyView(additionalOptions()) }
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: theme.spacing.section) {
            if let unlockAll {
                EBusinessSettingsGroup {
                    ESettingsRow(title, systemImage: "lock.open.fill", detail: detail, isOn: unlockAll)
                }
            }
            extra()
        }
    }
    #else
    public init() {}
    public var body: some View { EmptyView() }
    #endif
}

/// 宿主提供已本地化的文字与动作；标准页决定行样式、图标与顺序。
public struct EBusinessSettingsAction {
    let title: Text
    let detail: Text?
    let perform: () -> Void

    public init(_ title: Text, detail: Text? = nil, perform: @escaping () -> Void) {
        self.title = title
        self.detail = detail
        self.perform = perform
    }

    @MainActor func row(_ image: String) -> some View {
        ESettingsRow(title, systemImage: image, detail: detail, action: perform)
    }
}

/// 根据真实权益选择可购买行或已购状态。可选的订阅管理和买断升级由宿主按商品目录提供。
public struct EBusinessUnlockSettings: View {
    private let title: Text
    private let status: Text
    private let openUpgrade: (() -> Void)?
    private let manageSubscription: EBusinessSettingsAction?
    private let lifetimeUpgrade: EBusinessSettingsAction?
    private let restore: EBusinessSettingsAction

    public init(title: Text? = nil, status: Text, openUpgrade: (() -> Void)?,
                manageSubscription: EBusinessSettingsAction? = nil, lifetimeUpgrade: EBusinessSettingsAction? = nil,
                restore: EBusinessSettingsAction) {
        self.title = title ?? settingsText("Unlock")
        self.status = status
        self.openUpgrade = openUpgrade
        self.manageSubscription = manageSubscription
        self.lifetimeUpgrade = lifetimeUpgrade
        self.restore = restore
    }

    public var body: some View {
        EBusinessSettingsGroup {
            if let openUpgrade {
                ESettingsRow(title, systemImage: "star.fill", detail: status, action: openUpgrade)
            } else {
                ESettingsRow(title, systemImage: "star.fill", value: status)
            }
            if let manageSubscription { manageSubscription.row("calendar") }
            if let lifetimeUpgrade { lifetimeUpgrade.row("star.circle") }
            restore.row("arrow.clockwise")
        }
    }
}

/// 帮助、项目文档、联系反馈及隐私的统一位置。未配置渠道时隐藏反馈行。
public struct EBusinessHelpSettings<Extra: View>: View {
    @Environment(\.eControlTheme) private var theme
    private let help: EBusinessSettingsAction?
    private let contacts: [EFeedbackContact]
    private let privacy: EBusinessSettingsAction
    private let extra: Extra

    /// 反馈渠道按传入顺序展示，额外设置行放在帮助与反馈之间。
    public init(help: EBusinessSettingsAction? = nil, contacts: [EFeedbackContact] = [], privacy: EBusinessSettingsAction,
                @ViewBuilder additionalRows: () -> Extra = { EmptyView() }) {
        self.help = help
        self.contacts = contacts
        self.privacy = privacy
        extra = additionalRows()
    }

    public var body: some View {
        EBusinessSettingsGroup {
            if let help { help.row("questionmark.circle").accessibilityIdentifier("help.open") }
            extra
            if contacts.contains(where: \.isConfigured) {
                EFeedbackCenter(contacts: contacts) {
                    ESettingsRow(feedbackText("Contact us"), systemImage: "ellipsis.message.fill") {
                        Image(systemName: "chevron.forward").font(theme.typography.secondary)
                            .foregroundStyle(theme.colors.secondaryText).accessibilityHidden(true)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("feedback.open")
            }
            privacy.row("hand.raised.fill")
        }
    }
}
#endif
