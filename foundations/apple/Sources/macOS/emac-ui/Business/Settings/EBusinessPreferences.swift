#if os(macOS)
import ESharedCore
import EDesignCore
import SwiftUI

extension EBusinessTextSize {
    /// 保留应用原有的品牌和布局。较大字号从应用给定的正文基线派生。
    public func applying(to theme: EControlTheme) -> EControlTheme {
        let increase: CGFloat
        switch self {
        case .standard: return theme
        case .large: increase = 2
        case .small: increase = -1
        }
        var theme = theme
        theme.typography = ETypography(bodySize: theme.typography.nativeBodySize + increase)
        return theme
    }

    var title: Text {
        switch self {
        case .standard: Text("Standard", tableName: "Settings", bundle: .module)
        case .large: Text("Large", tableName: "Settings", bundle: .module)
        case .small: Text("Small", tableName: "Settings", bundle: .module)
        }
    }
}

/// 默认的通用设置。应用跨窗口共用一个实例，语言和外观沿用已有管理器。
@MainActor @Observable
public final class EBusinessPreferences {
    public let localization = ELocalizationManager.shared
    public let appearance = EThemeManager.shared
    private let defaults: UserDefaults
    private let textSizeKey: String

    /// 字号档写入后立即影响使用 `eBusinessPreferences(_:theme:)` 的视图。
    public var textSize: EBusinessTextSize {
        didSet { defaults.set(textSize.rawValue, forKey: textSizeKey) }
    }

    /// `defaults` 用于字号档。语言和外观由各自管理器持有。
    public init(
        defaults: UserDefaults = .standard,
        textSizeKey: String = "business.appearance.textSize"
    ) {
        self.defaults = defaults
        self.textSizeKey = textSizeKey
        let saved = defaults.string(forKey: textSizeKey)
        textSize = saved == "extraLarge" ? .large : saved.flatMap(EBusinessTextSize.init(rawValue:)) ?? .standard
    }

    /// 获取应用当前字号对应的共享主题。
    public func controlTheme(from base: EControlTheme) -> EControlTheme {
        textSize.applying(to: base)
    }
}

extension EnvironmentValues {
    /// 新窗口需要从未缩放的主题派生字号，避免复用父窗口计算后的字号再次放大。
    @Entry package var eBusinessBaseTheme: EControlTheme?
}

public extension View {
    /// 在每个独立 Scene 或 AppKit 宿主根节点注入同一个偏好实例和应用主题。
    @MainActor
    func eBusinessPreferences(_ preferences: EBusinessPreferences, theme: EControlTheme = .standard) -> some View {
        modifier(EBusinessPreferencesModifier(preferences: preferences, theme: theme))
    }
}

// NSHostingView 的根视图只安装一次，在 body 中读取偏好才能持续观察字号与外观变化。
private struct EBusinessPreferencesModifier: ViewModifier {
    let preferences: EBusinessPreferences
    let theme: EControlTheme

    func body(content: Content) -> some View {
        content.environment(\.locale, preferences.localization.locale)
            .environment(preferences)
            .environment(\.eBusinessBaseTheme, theme)
            .environment(preferences.localization)
            .environment(preferences.appearance)
            .eControlTheme(preferences.controlTheme(from: theme))
            .preferredColorScheme(preferences.appearance.preferredColorScheme)
            .onAppear { preferences.appearance.applyAppAppearance() }
    }
}
#endif
