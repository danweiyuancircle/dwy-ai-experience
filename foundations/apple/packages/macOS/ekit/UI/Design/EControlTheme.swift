#if os(macOS)
import SwiftUI
import AppKit

/// Mac 内容区的明暗配色。原生窗口材质、选中态和焦点由系统控件处理。
public struct ESemanticColors: Sendable {
    public var background: Color
    public var surface: Color
    public var elevatedSurface: Color
    /// 内容区次要操作的底色，独立于卡片与系统工具栏。
    public var actionSurface: Color
    public var text: Color
    public var secondaryText: Color
    public var tertiaryText: Color
    public var canvas: Color
    public var sidebarSurface: Color
    /// 未选中内容的指针反馈；宿主可独立覆盖，不随品牌色变化。
    public var hover = Color.primary.opacity(0.07)
    private var pressedOverride: Color?
    /// 按下背景默认跟随当前文字色的 12% 不透明度。显式覆盖后独立于文字色。
    public var pressed: Color {
        get { pressedOverride ?? text.opacity(0.12) }
        set { pressedOverride = newValue }
    }

    func buttonFeedback(hovering: Bool, focused: Bool = false, pressed: Bool) -> Color {
        if pressed { return self.pressed }
        return hovering || focused ? hover : .clear
    }

    /// 自绘浮层阴影，原生窗口阴影由系统管理。
    public var shadow = Color.black.opacity(0.07)
    public var separator: Color
    /// 自绘控件描边色，独立于普通分隔线。
    public var border: Color
    /// 使用不透明强调色。替换后按当前外观推导前景色，如需品牌指定的前景色请随后设置 onAccent。
    public var accent: Color {
        didSet {
            guard oldValue != accent else { return }
            onAccent = Color(nsColor: NSColor(name: nil) { [accent] appearance in
                var foreground = NSColor.labelColor
                appearance.performAsCurrentDrawingAppearance {
                    if let rgb = NSColor(accent).usingColorSpace(.sRGB) {
                        foreground = Self.foreground(for: rgb)
                    }
                }
                return foreground
            })
        }
    }
    public var onAccent: Color
    public var success: Color
    /// 警告文字和图标，避免用作角标底色。
    public var warning: Color
    /// 警告徽标的实色背景，数字颜色由 EBadge 根据亮度选择。
    public var warningFill: Color
    /// 承载警告文字的浅色背景，深色模式使用暗色表面。
    public var warningSurface: Color
    public var danger: Color
    public var selection: Color
    private static let standard = ESemanticColors(appearance: nil)

    /// 普通浅色使用冷白主题，深色和增加对比度时随系统外观解析。
    public init() { self = Self.standard }

    private static func foreground(for color: NSColor) -> NSColor {
        luminance(color) > 0.179 ? .black : .white
    }

    private static func luminance(_ color: NSColor) -> CGFloat {
        func linear(_ component: CGFloat) -> CGFloat {
            component <= 0.04045 ? component / 12.92 : pow((component + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear(color.redComponent)
            + 0.7152 * linear(color.greenComponent) + 0.0722 * linear(color.blueComponent)
    }

    // 原色图片创建后不能切换为模板，须在宿主和弹出菜单可能使用的外观下都可读。
    static func supportsMenuTint(_ tint: Color) -> Bool {
        let appearances: [NSAppearance.Name] = [.aqua, .darkAqua, .accessibilityHighContrastAqua, .accessibilityHighContrastDarkAqua]
        return appearances.allSatisfy { name in
            var readable = false
            NSAppearance(named: name)?.performAsCurrentDrawingAppearance {
                readable = hasMenuContrast(tint)
            }
            return readable
        }
    }

    // 原色图标高亮时不会自动反色，普通和选中背景都要满足图标 3:1 的对比度。
    private static func hasMenuContrast(_ tint: Color) -> Bool {
        guard let rgb = NSColor(tint).usingColorSpace(.sRGB), rgb.alphaComponent == 1 else { return false }
        let icon = luminance(rgb) + 0.05
        return [NSColor.windowBackgroundColor, .selectedContentBackgroundColor, .controlAccentColor].allSatisfy { background in
            guard let color = background.usingColorSpace(.sRGB) else { return false }
            let surface = luminance(color) + 0.05
            return max(icon, surface) >= 3 * min(icon, surface)
        }
    }

    // AppKit 按系统设置选择有效外观，传入名称可独立检验各套色值。
    init(appearance: NSAppearance.Name?) {
        @Sendable func rgb(_ value: UInt32) -> NSColor {
            NSColor(srgbRed: Double((value >> 16) & 255) / 255,
                    green: Double((value >> 8) & 255) / 255,
                    blue: Double(value & 255) / 255, alpha: 1)
        }

        func adaptive(light: UInt32, dark: UInt32, highLight: UInt32? = nil, highDark: UInt32? = nil,
                      systemAccentForeground: Bool? = nil) -> Color {
            // 深色沿用系统蓝，按亮度选黑白前景。
            @Sendable func systemAccent(_ name: NSAppearance.Name, foreground: Bool) -> NSColor {
                var color = NSColor.systemBlue
                NSAppearance(named: name)?.performAsCurrentDrawingAppearance {
                    color = NSColor.systemBlue.usingColorSpace(.sRGB)!
                }
                return foreground ? Self.foreground(for: color) : color
            }
            @Sendable func color(_ name: NSAppearance.Name) -> NSColor {
                let value: UInt32
                switch name {
                case .darkAqua, .vibrantDark:
                    if let systemAccentForeground { return systemAccent(name, foreground: systemAccentForeground) }
                    value = dark
                case .accessibilityHighContrastAqua, .accessibilityHighContrastVibrantLight: value = highLight ?? light
                case .accessibilityHighContrastDarkAqua, .accessibilityHighContrastVibrantDark: value = highDark ?? dark
                default: value = light
                }
                return rgb(value)
            }

            if let appearance { return Color(nsColor: color(appearance)) }
            return Color(nsColor: NSColor(name: nil) { color($0.name) })
        }

        func system(_ color: NSColor, light: UInt32? = nil, dark: UInt32? = nil, alpha: CGFloat? = nil, increased: CGFloat? = nil) -> Color {
            // 先在目标外观中解析，再设置透明度，避免初始化时锁定另一套外观的文字色。
            @Sendable func resolve(_ traits: NSAppearance) -> NSColor {
                var resolved = color
                traits.performAsCurrentDrawingAppearance {
                    // 系统未打开增加对比度时，AppKit 会将传入的高对比外观名称归一化。
                    switch appearance ?? traits.name {
                    case .aqua, .vibrantLight:
                        if let light {
                            resolved = rgb(light)
                            return
                        }
                    case .darkAqua, .vibrantDark:
                        if let dark {
                            resolved = rgb(dark)
                            return
                        }
                    case .accessibilityHighContrastAqua, .accessibilityHighContrastDarkAqua,
                         .accessibilityHighContrastVibrantLight, .accessibilityHighContrastVibrantDark:
                        if let increased {
                            resolved = NSColor.labelColor.usingColorSpace(.sRGB)!.withAlphaComponent(increased)
                            return
                        }
                    default: break
                    }
                    resolved = color.usingColorSpace(.sRGB)!
                    if let alpha { resolved = resolved.withAlphaComponent(alpha) }
                }
                return resolved
            }
            if let appearance, let traits = NSAppearance(named: appearance) { return Color(nsColor: resolve(traits)) }
            guard light != nil || dark != nil || increased != nil else { return Color(nsColor: color) }
            return Color(nsColor: NSColor(name: nil, dynamicProvider: resolve))
        }

        background = system(.windowBackgroundColor, light: 0xF5F5F7, dark: 0x1E1E20)
        surface = system(.textBackgroundColor, light: 0xFFFFFF, dark: 0x2C2C2E)
        actionSurface = system(.controlColor, light: 0xE6E7EB, dark: 0x39393C)
        elevatedSurface = system(.controlBackgroundColor, light: 0xFFFFFF)
        sidebarSurface = system(.labelColor, light: 0xF0F4F8, alpha: 0.025)
        selection = system(.selectedContentBackgroundColor, light: 0x3282E6)
        text = system(.labelColor, light: 0x20262C)
        // 两个说明文字角色都可承载正文，避免半透明次级标签在分组背景上对比不足。
        secondaryText = system(.labelColor, light: 0x64707B, alpha: 0.68, increased: 0.82)
        tertiaryText = secondaryText
        canvas = background
        separator = system(.separatorColor, light: 0xE8EBEF, increased: 0.62)
        border = system(.separatorColor, increased: 0.62)
        accent = adaptive(light: 0x076BE3, dark: 0x93C5FD, highLight: 0x1E40AF, systemAccentForeground: false)
        onAccent = adaptive(light: 0xFFFFFF, dark: 0x0A1A33, systemAccentForeground: true)
        success = adaptive(light: 0x047857, dark: 0x4ADE80, highLight: 0x064E3B, highDark: 0x86EFAC)
        warning = adaptive(light: 0xB45309, dark: 0xFBBF24, highLight: 0x654000, highDark: 0xFFE082)
        warningFill = adaptive(light: 0xFF9500, dark: 0xFF9F0A, highLight: 0xFF9500, highDark: 0xFFB340)
        warningSurface = adaptive(light: 0xFFF3E0, dark: 0x402B12, highLight: 0xFFFFFF, highDark: 0x201505)
        danger = adaptive(light: 0xC3313E, dark: 0xFF6C78, highLight: 0x991B1B, highDark: 0xFDA4AF)
    }
}

/// 默认使用 macOS 语义字体，AppKit 编辑器从系统正文读取相同字号。
public struct ETypography: Sendable {
    /// AppKit 编辑器使用的正文字号。应用单独改 `body` 时应同步此值。
    public var nativeBodySize: CGFloat
    public var title: Font
    public var pageTitle: Font = .title2.bold()
    public var sectionTitle: Font
    public var body: Font
    public var secondary: Font
    public var caption: Font
    public var monospaced: Font

    /// 使用标准字号初始化各字体角色。
    public init() {
        nativeBodySize = NSFont.preferredFont(forTextStyle: .body).pointSize
        title = .title2.weight(.semibold)
        sectionTitle = .headline
        body = .body
        secondary = .subheadline
        caption = .caption
        monospaced = .body.monospaced()
    }

    /// 传入大于 2 pt 的正文字号，同时配置 SwiftUI 字体和原生编辑器。页面标题沿用系统样式。
    public init(bodySize: CGFloat) {
        nativeBodySize = bodySize
        title = .system(size: bodySize + 5, weight: .semibold)
        sectionTitle = .system(size: bodySize, weight: .semibold)
        body = .system(size: bodySize)
        secondary = .system(size: bodySize - 2)
        caption = secondary
        monospaced = .system(size: bodySize, design: .monospaced)
    }
}

/// Mac 标准密度的离散间距；业务页面引用角色而非复制数值。
public struct ESpacing: Sendable {
    public var inline: CGFloat = 4
    public var controlGroup: CGFloat = 8
    public var fieldLabel: CGFloat = 6
    public var formRow: CGFloat = 8
    public var group: CGFloat = 12
    public var section: CGFloat = 20
    public var pageInset: CGFloat = 20
    public var cardInset: CGFloat = 14
    public init() {}
}

/// Mac 控件主题是稳定的值配置，不持有服务、业务状态或回调。
public struct EControlTheme: Sendable {
    /// Environment 复用同一个值，避免默认读取时重复创建动态颜色提供器。
    public static let standard = EControlTheme()

    /// 布局密度独立于字号和原生工具栏尺寸。
    public enum Density: String, CaseIterable, Sendable { case compact, standard, comfortable }

    private var densityOffset: CGFloat = 0

    /// 按档位差调整宿主提供的布局，重复应用同一档位不改变尺寸。
    public func applyingDensity(_ density: Density) -> Self {
        var result = self
        result.densityOffset = switch density {
        case .compact: -4
        case .standard: 0
        case .comfortable: 4
        }
        let delta = result.densityOffset - densityOffset
        result.iconSide += delta
        result.menuRowHeight += delta
        result.menuDetailRowHeight += delta
        result.spacing.group += delta
        result.spacing.section += delta
        result.spacing.formRow += delta / 2
        result.spacing.pageInset += delta
        result.spacing.cardInset += delta
        return result
    }

    public var colors = ESemanticColors()
    public var typography = ETypography()
    public var spacing = ESpacing()
    public var accent: Color {
        get { colors.accent }
        set { colors.accent = newValue }
    }
    /// 标准密度下的尺寸。调整 action 可统一改变内容区控件的最小高度。
    public struct Size: Sendable {
        /// 内容区按钮、菜单和未单独覆盖的输入控件共用的最小高度。
        public var action: CGFloat = 36
    }
    public var size = Size()
    // 只保存显式覆盖的基准值，切换密度不会把继承值写成覆盖。
    private var fieldOverride: CGFloat?
    private var searchOverride: CGFloat?

    /// 未单独设置时跟随标准操作高度。写入的是当前密度下的实际高度。
    public var fieldHeight: CGFloat {
        get { (fieldOverride ?? size.action) + densityOffset }
        set { fieldOverride = newValue - densityOffset }
    }
    /// 搜索框独立覆盖，不影响普通输入框。
    public var searchHeight: CGFloat {
        get { (searchOverride ?? size.action) + densityOffset }
        set { searchOverride = newValue - densityOffset }
    }
    /// 标签与弹窗标题栏共用紧凑高度，跟随全局操作高度和密度。
    public var compactActionHeight: CGFloat { max(0, actionHeight - 4) }
    public var tabHeight: CGFloat { compactActionHeight }
    /// 标签新增图标比普通图标大一档，点击区域与标签等高。
    public var tabAddGlyph: CGFloat { iconGlyph + 2 }

    var sheetHeaderTheme: Self {
        var header = self
        header.actionHeight = compactActionHeight
        header.iconSide = compactActionHeight
        return header
    }
    /// 标签和反馈图标沿用标准 9 pt 控件对应的 10 pt 圆角。
    public var badgeRadius: CGFloat { fieldRadius * 10 / 9 }
    // 短标签比字段更紧凑，宿主改为直角时也应一起变化。
    var tagRadius: CGFloat { fieldRadius * 2 / 3 }
    /// 内容图标操作的最小布局空间；系统按钮底板由原生尺寸档决定。
    public var iconSide: CGFloat
    public var chromeIconSide: CGFloat
    /// 自定义菜单栏面板的单行和双行下限。系统 Menu 的行高交由 macOS 管理。
    public var menuRowHeight: CGFloat = 24
    public var menuDetailRowHeight: CGFloat = 42
    public var fieldRadius: CGFloat
    public var cardRadius: CGFloat = 12
    /// 自绘控件边框宽度，单位为 pt，与屏幕倍率无关。
    public var borderWidth: CGFloat = 1
    /// 设置值、输入和滑动控件共用的尾部宽度。
    public var settingsControlWidth: CGFloat = 128
    /// 行高跟随标准操作尺寸，给内容保留上下内边距。
    public var settingsRowHeight: CGFloat { actionHeight + spacing.inline * 2 }
    public var iconGlyph: CGFloat = 16
    public var iconWeight: Font.Weight = .semibold
    /// 内容区操作使用原生尺寸档。默认继承系统或宿主指定的 controlSize。
    public var actionControlSize: ControlSize?
    /// 内容按钮的最小高度，字体放大时允许随标签增高。
    public var actionHeight: CGFloat {
        get { size.action + densityOffset }
        set { size.action = newValue - densityOffset }
    }
    public var toolbarGlyph: CGFloat = 13

    func symbolFont(for placement: EControlPlacement) -> Font {
        .system(size: placement == .toolbar ? toolbarGlyph : iconGlyph, weight: iconWeight)
    }

    /// 默认使用系统蓝。自定义强调色会推导黑白前景，仍需验证明暗与高对比组合。
    public init(accent: Color = ESemanticColors().accent, fieldHeight: CGFloat? = nil,
                searchHeight: CGFloat? = nil, iconSide: CGFloat = 28,
                chromeIconSide: CGFloat = 26, fieldRadius: CGFloat = 9) {
        self.colors.accent = accent
        self.fieldOverride = fieldHeight
        self.searchOverride = searchHeight
        self.iconSide = iconSide
        self.chromeIconSide = chromeIconSide
        self.fieldRadius = fieldRadius
    }
}

/// 操作所在的区域。只有悬浮在内容上的操作使用玻璃。
public enum EControlPlacement: Sendable {
    case content, floating, toolbar
    /// 页内常驻操作栏，次要按钮无边框。窗口工具栏仍使用 toolbar。
    case contentToolbar
}

extension EnvironmentValues {
    @Entry public var eControlTheme = EControlTheme.standard
    @Entry var eIsSheetHeader = false
    @Entry private var requestedPlacement: EControlPlacement = .content

    /// 弹窗标题栏由容器统一布局，子视图的工具栏样式不能缩小操作区或移除悬停反馈。
    public var eControlPlacement: EControlPlacement {
        get { eIsSheetHeader ? .content : requestedPlacement }
        set { requestedPlacement = newValue }
    }
}

extension View {
    /// 每个独立 scene/NSHostingView 根单独装配主题，不推断另一窗口的环境。
    public func eControlTheme(_ theme: EControlTheme, textSize: EBusinessTextSize = .standard) -> some View {
        let resolved = textSize.applying(to: theme)
        return environment(\.eControlTheme, resolved).font(resolved.typography.body).tint(resolved.accent)
    }

    /// 只声明操作区域，不改变窗口、导航和业务路由。
    public func eControlPlacement(_ placement: EControlPlacement) -> some View {
        environment(\.eControlPlacement, placement)
    }
}
#endif
