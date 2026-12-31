#if os(iOS)
import SwiftUI
import UIKit

/// 产品可替换的强调色对。四种环境均须提供匹配前景，正文和危险色不随品牌改变。
public struct EAccentColors: Sendable {
    public let light: Color
    public let onLight: Color
    public let dark: Color
    public let onDark: Color
    public let highContrastLight: Color
    public let onHighContrastLight: Color
    public let highContrastDark: Color
    public let onHighContrastDark: Color

    public init(
        light: Color, onLight: Color, dark: Color, onDark: Color,
        highContrastLight: Color, onHighContrastLight: Color,
        highContrastDark: Color, onHighContrastDark: Color
    ) {
        self.light = light
        self.onLight = onLight
        self.dark = dark
        self.onDark = onDark
        self.highContrastLight = highContrastLight
        self.onHighContrastLight = onHighContrastLight
        self.highContrastDark = highContrastDark
        self.onHighContrastDark = onHighContrastDark
    }

    /// 浅色使用冷白主题蓝，深色保留系统蓝，增强对比时沿用独立色对。
    public static let standard = Self(
        light: Color(red: 7 / 255, green: 107 / 255, blue: 227 / 255), onLight: .white,
        dark: Color(uiColor: .systemBlue), onDark: .black,
        highContrastLight: Color(red: 30 / 255, green: 64 / 255, blue: 175 / 255),
        onHighContrastLight: .white,
        highContrastDark: Color(red: 147 / 255, green: 197 / 255, blue: 253 / 255),
        onHighContrastDark: Color(red: 10 / 255, green: 26 / 255, blue: 51 / 255)
    )
}

/// 本端唯一默认设计来源；仅包含值，不持有任务、服务、回调或持久化偏好。
public struct EControlTheme: Sendable {
    public var accent: EAccentColors
    public var colors = Colors.standard
    public var typography = Typography()
    public var spacing = Spacing()
    public var size = Size() {
        didSet { size.enforceTouchMinimum() }
    }
    public var radius = Radius()

    public init(accent: EAccentColors = .standard) {
        self.accent = accent
    }

    public static let standard = Self()

    /// 根据系统外观和增加对比度解析品牌；不改变系统文本及状态色。
    public func accentPair(scheme: ColorScheme, contrast: ColorSchemeContrast) -> (accent: Color, foreground: Color) {
        switch (scheme, contrast) {
        case (.dark, .increased): (accent.highContrastDark, accent.onHighContrastDark)
        case (.dark, _): (accent.dark, accent.onDark)
        case (_, .increased): (accent.highContrastLight, accent.onHighContrastLight)
        default: (accent.light, accent.onLight)
        }
    }

    /// 自绘控件边框宽度，单位为 pt，与屏幕倍率无关。
    public var borderWidth: CGFloat = 1
    /// 设置值、输入和滑动控件共用的尾部宽度。
    public var settingsControlWidth: CGFloat = 128
    /// 行高跟随标准操作尺寸，给内容保留上下内边距。
    public var settingsRowHeight: CGFloat { max(size.row, size.actionHeight) + spacing.inline * 2 }

    /// 普通外观使用主题色，增强对比度和未指定的深色交给 UIKit。
    public struct Colors: Sendable {
        fileprivate static let standard = Colors()

        private static func adaptive(_ rgb: UInt32, dark: UInt32? = nil, system: UIColor) -> Color {
            func color(_ value: UInt32) -> UIColor {
                UIColor(red: CGFloat(value >> 16) / 255, green: CGFloat(value >> 8 & 255) / 255,
                        blue: CGFloat(value & 255) / 255, alpha: 1)
            }
            let light = color(rgb)
            let night = dark.map(color)
            return Color(uiColor: UIColor { traits in
                if traits.accessibilityContrast != .high {
                    if traits.userInterfaceStyle == .light { return light }
                    if traits.userInterfaceStyle == .dark, let night { return night }
                }
                return system.resolvedColor(with: traits)
            })
        }

        public var background = adaptive(0xF5F5F7, dark: 0x1E1E20, system: .systemGroupedBackground)
        public var surface = adaptive(0xFFFFFF, dark: 0x2C2C2E, system: .secondarySystemGroupedBackground)
        public var elevatedSurface = Color(uiColor: .tertiarySystemGroupedBackground)
        /// 任务阻断遮罩。由当前外观决定透明度，不改变浮层本身的材质。
        public var scrim = Color(uiColor: UIColor { traits in
            UIColor.black.withAlphaComponent(traits.userInterfaceStyle == .dark ? 0.22 : 0.08)
        })
        public var primary = adaptive(0x20262C, system: .label)
        public var secondary = adaptive(0x64707B, system: .secondaryLabel)
        public var separator = adaptive(0xE8EBEF, system: .separator)
        /// 控件描边独立于分隔线，增强对比度时使用系统不透明分隔色。
        public var border = Color(uiColor: UIColor { traits in
            if traits.accessibilityContrast == .high { return .opaqueSeparator }
            return traits.userInterfaceStyle == .dark
                ? UIColor(red: 58 / 255, green: 58 / 255, blue: 64 / 255, alpha: 1)
                : UIColor(red: 222 / 255, green: 222 / 255, blue: 227 / 255, alpha: 1)
        })
        public var success = Color(uiColor: .systemGreen)
        /// 警告文字和图标，避免用作角标底色。
        public var warning = adaptive(0xB45309, dark: 0xFBBF24, system: .label)
        /// 警告徽标的实色背景，数字颜色由 EBadge 根据亮度选择。
        public var warningFill = adaptive(0xFF9500, dark: 0xFF9F0A, system: .systemOrange)
        /// 承载警告文字的浅色背景，深色模式使用暗色表面。
        public var warningSurface = adaptive(0xFFF3E0, dark: 0x402B12, system: .systemBackground)
        public var danger = adaptive(0xC3313E, dark: 0xFF6C78, system: .systemRed)
        public var selection = adaptive(0xF1F4F7, system: .tertiarySystemFill)
    }

    /// 语义字体保留 Dynamic Type，不暴露另一份固定字号表。
    public struct Typography: Sendable {
        public var title = Font.title2
        public var sectionTitle = Font.headline
        public var body = Font.body
        public var secondary = Font.subheadline
        public var caption = Font.caption
        public var monospaced = Font.body.monospaced()
        public var iconWeight: Font.Weight = .regular
    }

    /// 用于平台组件内部的标准间距；产品不逐页重填像素。
    public struct Spacing: Sendable {
        public var inline: CGFloat = 4
        public var controlGroup: CGFloat = 8
        public var fieldLabel: CGFloat = 6
        public var formRow: CGFloat = 12
        public var group: CGFloat = 16
        public var section: CGFloat = 24
        public var cardInset: CGFloat = 16
        public var compactPageInset: CGFloat = 16
        public var regularPageInset: CGFloat = 24
        public func pageInset(horizontalSizeClass: UserInterfaceSizeClass?) -> CGFloat {
            horizontalSizeClass == .regular ? regularPageInset : compactPageInset
        }
    }

    /// 外壳/触点下限，内容和辅助字号可继续撑高。
    public struct Size: Sendable {
        public var iconGlyph: CGFloat = 20
        public var iconHit: CGFloat = 44
        /// 标准操作高度。按钮、菜单和未单独设置的输入框、搜索框共享此值。
        public var action: CGFloat = 44
        private var fieldOverride: CGFloat?
        private var searchOverride: CGFloat?
        /// 默认跟随按钮的实际触控下限。显式赋值只影响普通输入框。
        public var field: CGFloat {
            get { fieldOverride ?? actionHeight }
            set { fieldOverride = max(44, newValue) }
        }
        /// 搜索框可单独设置，不改变普通输入框高度。
        public var search: CGFloat {
            get { searchOverride ?? actionHeight }
            set { searchOverride = max(44, newValue) }
        }
        public var row: CGFloat = 44
        public var toolbarAction: CGFloat = 44

        var actionHeight: CGFloat { max(action, iconHit) }

        // 主题在写入尺寸时统一保留触控下限，字段、搜索清除和自定义消费方可直接用 token。
        fileprivate mutating func enforceTouchMinimum() {
            iconHit = max(44, iconHit)
            action = max(44, action)
            row = max(44, row)
            toolbarAction = max(44, toolbarAction)
        }
    }

    /// 仅用于自绘内容。原生按钮和系统呈现保留平台圆角。
    public struct Radius: Sendable {
        public var field: CGFloat = 12
        public var card: CGFloat = 16
        private var groupOverride: CGFloat?
        /// 分组默认沿用内容卡的圆角，允许单独设置。
        public var group: CGFloat {
            get { groupOverride ?? card }
            set { groupOverride = newValue }
        }

        // 保持标准主题下的图标与浮层比例，圆角归零时所有自绘表面同步变直。
        var badge: CGFloat { field * 5 / 6 }
        var tag: CGFloat { field / 2 }
        var overlay: CGFloat { card * 1.5 }
        var compactOverlay: CGFloat { field }
    }
}

/// 默认按操作层级选择材质。密集内容可指定 content，系统栏内指定 navigation 避免重复绘制。
public enum EControlPlacement: Sendable {
    case automatic
    case content
    case navigation
    case floating

    // 正文中即使整卡可点，也不能继承普通按钮的自动玻璃材质。
    func usesCardGlass(hasAction: Bool, reduceTransparency: Bool) -> Bool {
        self == .floating && hasAction && !reduceTransparency
    }

    func usesGlass(for emphasis: EButtonEmphasis) -> Bool {
        switch self {
        case .automatic, .floating: emphasis != .plain
        case .content, .navigation: false
        }
    }
}

private struct EControlThemeKey: EnvironmentKey {
    static let defaultValue = EControlTheme.standard
}

private struct EControlPlacementKey: EnvironmentKey {
    static let defaultValue = EControlPlacement.automatic
}

public extension EnvironmentValues {
    var eControlTheme: EControlTheme {
        get { self[EControlThemeKey.self] }
        set { self[EControlThemeKey.self] = newValue }
    }

    var eControlPlacement: EControlPlacement {
        get { self[EControlPlacementKey.self] }
        set { self[EControlPlacementKey.self] = newValue }
    }
}

extension EBusinessTextSize {
    /// 相对系统字号调整一档。保留辅助字号，避免应用偏好削弱系统可访问性。
    public func applying(to size: DynamicTypeSize) -> DynamicTypeSize {
        guard self != .standard, !size.isAccessibilitySize else { return size }
        let sizes = DynamicTypeSize.allCases
        guard let index = sizes.firstIndex(of: size) else { return size }
        let target = index + (self == .small ? -1 : 1)
        return sizes.indices.contains(target) ? sizes[target] : size
    }
}

public extension View {
    /// 对当前 scene/子树注入值主题，不申请权限或写入用户偏好。
    func eControlTheme(_ theme: EControlTheme, textSize: EBusinessTextSize = .standard) -> some View {
        modifier(EControlThemeModifier(theme: theme, textSize: textSize))
    }

    /// 明确材质场景；不改变系统导航或弹层的所有权。
    func eControlPlacement(_ placement: EControlPlacement) -> some View {
        environment(\.eControlPlacement, placement)
    }
}

private struct EControlThemeModifier: ViewModifier {
    let theme: EControlTheme
    let textSize: EBusinessTextSize
    @Environment(\.dynamicTypeSize) private var size
    @Environment(\.colorScheme) private var scheme
    @Environment(\.colorSchemeContrast) private var contrast

    func body(content: Content) -> some View {
        content.environment(\.eControlTheme, theme)
            .font(theme.typography.body)
            .dynamicTypeSize(textSize.applying(to: size))
            .tint(theme.accentPair(scheme: scheme, contrast: contrast).accent)
    }
}

#endif
