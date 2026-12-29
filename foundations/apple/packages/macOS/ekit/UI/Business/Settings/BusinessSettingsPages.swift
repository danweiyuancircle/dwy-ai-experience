#if os(macOS)
import AppKit
import ESharedKit
import SwiftUI

/// 通用设置页内容。默认本机保存，也可绑定应用的云端设置入口。
public struct EBusinessGeneralSettings<Language: Hashable & Identifiable>: View {
    @Binding private var language: Language
    @Binding private var appearance: ThemeMode
    @Binding private var textSize: EBusinessTextSize
    private let languages: [Language]
    private let languageTitle: Text
    private let appearanceTitle: Text
    private let languageName: (Language) -> Text
    private let appearanceName: (ThemeMode) -> Text
    private let sizeTitle: Text
    private let sizeName: (EBusinessTextSize) -> Text
    private let grouped: (Self) -> AnyView

    /// 使用默认语言、外观及字号能力，设置改动立即通知应用。
    public init(preferences: EBusinessPreferences) where Language == AppLanguage {
        @Bindable var localization = preferences.localization
        @Bindable var theme = preferences.appearance
        @Bindable var preferences = preferences
        self.init(languages: localization.supportedLanguages, language: $localization.language,
                  appearance: $theme.mode, textSize: $preferences.textSize)
    }

    /// 自有存储使用绑定提供当前已生效值，并在写入时调用既有保存流程。
    public init(
        languages: [AppLanguage],
        language: Binding<AppLanguage>,
        appearance: Binding<ThemeMode>,
        textSize: Binding<EBusinessTextSize>
    ) where Language == AppLanguage {
        self.init(
            languages: languages,
            language: language,
            appearance: appearance,
            textSize: textSize,
            languageTitle: Text("Language", tableName: "Settings", bundle: .module),
            appearanceTitle: Text("Appearance", tableName: "Settings", bundle: .module),
            languageName: Self.standardLanguageName,
            appearanceName: Self.standardAppearanceName
        )
    }

    /// 已有语言模型与译文的应用可保留原来的区域代码、资源标签及保存行为。
    public init(
        languages: [Language],
        language: Binding<Language>,
        appearance: Binding<ThemeMode>,
        textSize: Binding<EBusinessTextSize>,
        languageTitle: Text,
        appearanceTitle: Text,
        languageName: @escaping (Language) -> Text,
        appearanceName: @escaping (ThemeMode) -> Text,
        sizeTitle: Text? = nil,
        sizeName: ((EBusinessTextSize) -> Text)? = nil,
        @ViewBuilder additionalRows: @escaping () -> some View = { EmptyView() }
    ) {
        self.languages = languages
        _language = language
        _appearance = appearance
        _textSize = textSize
        self.languageTitle = languageTitle
        self.appearanceTitle = appearanceTitle
        self.languageName = languageName
        self.appearanceName = appearanceName
        self.sizeTitle = sizeTitle ?? settingsText("Text Size")
        self.sizeName = sizeName ?? { $0.title }
        // 在分组外擦除类型，让空行、条件行和 ForEach 都能参与分隔线布局。
        self.grouped = { AnyView($0.group(additionalRows)) }
    }

    public var body: some View { grouped(self) }

    private func group(_ additionalRows: () -> some View) -> some View {
        ESettingsGroup {
            ESettingsRow.picker(appearanceTitle, systemImage: "contrast", selection: $appearance,
                                options: ThemeMode.allCases.map { EDropdownOption($0, appearanceName($0)) })
            ESettingsRow.picker(languageTitle, systemImage: "globe", selection: $language,
                                options: languages.map { EDropdownOption($0, languageName($0)) })
            ESettingsRow.picker(sizeTitle, systemImage: "type", selection: $textSize,
                                options: EBusinessTextSize.allCases.map { EDropdownOption($0, sizeName($0)) })
            additionalRows()
        }
    }

    private static func standardLanguageName(_ candidate: AppLanguage) -> Text {
        candidate == .system ? Text("Use System Setting", tableName: "Settings", bundle: .module)
            : Text(verbatim: candidate.displayName)
    }

    private static func standardAppearanceName(_ mode: ThemeMode) -> Text {
        switch mode {
        case .system: Text("Use System Setting", tableName: "Settings", bundle: .module)
        case .light: Text("Light", tableName: "Settings", bundle: .module)
        case .dark: Text("Dark", tableName: "Settings", bundle: .module)
        }
    }
}

/// 关于页统一展示宿主图标、应用名和版本。调用方只配置评分或产品链接。
public struct EBusinessAboutSettings: View {
    @Environment(\.eControlTheme) private var theme
    private let bundle: Bundle
    private let privacyURL: URL?
    private let supportURL: URL?
    private let versionTitle: Text
    private let rating: EBusinessSettingsAction?

    /// 隐私和支持链接按宿主实际配置显示。
    public init(bundle: Bundle = .main, privacyURL: URL? = nil, supportURL: URL? = nil) {
        self.bundle = bundle
        self.privacyURL = privacyURL
        self.supportURL = supportURL
        versionTitle = settingsText("Version")
        rating = nil
    }

    /// 标准关于页展示应用版本和商店评分；隐私政策由帮助与反馈页展示。
    public init(bundle: Bundle = .main, versionTitle: Text? = nil, rating: EBusinessSettingsAction) {
        self.bundle = bundle
        self.versionTitle = versionTitle ?? settingsText("Version")
        self.rating = rating
        privacyURL = nil
        supportURL = nil
    }

    public var body: some View {
        VStack(spacing: theme.spacing.inline) {
            Image(nsImage: bundle == .main ? NSApp.applicationIconImage : NSWorkspace.shared.icon(forFile: bundle.bundlePath))
                .resizable()
                .scaledToFit()
                .frame(width: 80, height: 80)
                .accessibilityHidden(true)
            Text(verbatim: appName).font(theme.typography.pageTitle)
        }
        .frame(maxWidth: .infinity)
        ESettingsGroup {
            ESettingsRow.value(versionTitle, value: Text(verbatim: version))
            if let rating { rating.row("star") }
            if let privacyURL {
                Link(destination: privacyURL) {
                    Text("Privacy Policy", tableName: "Settings", bundle: .module)
                }
            }
            if let supportURL {
                Link(destination: supportURL) {
                    Text("Support", tableName: "Settings", bundle: .module)
                }
            }
        }
    }

    private var appName: String {
        for key in ["CFBundleDisplayName", "CFBundleName"] {
            if let name = bundle.object(forInfoDictionaryKey: key) as? String, !name.isEmpty { return name }
        }
        return ProcessInfo.processInfo.processName
    }

    private var version: String {
        let short = bundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
        let build = bundle.object(forInfoDictionaryKey: "CFBundleVersion") as? String
        if let short, let build, short != build { return "\(short) (\(build))" }
        return short ?? build ?? "—"
    }
}
#endif
