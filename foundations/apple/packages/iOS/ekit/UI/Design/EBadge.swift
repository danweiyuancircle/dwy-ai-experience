#if os(iOS)
import SwiftUI

/// 在单个图标右上角显示数字或圆点。作为按钮的自定义标签使用，避免放入固定尺寸的图标槽。
public struct EBadge<Content: View>: View {
    @Environment(\.self) private var environment
    private let content: Content
    private let tone: EStatusTone
    private let count: Int?
    private let visible: Bool
    let value: String?

    /// 非正数隐藏。max 为正数，仅限制显示值，辅助功能保留完整计数。
    public init(count: Int, max: Int = 99, tone: EStatusTone = .primary,
                @ViewBuilder content: () -> Content) {
        self.content = content()
        self.tone = tone
        self.count = count
        visible = count > 0
        value = count > max ? "\(max)+" : String(count)
    }

    /// 圆点仅作视觉提醒，宿主通过辅助功能标签说明提醒的业务含义。
    public init(dot: Bool, tone: EStatusTone = .error, @ViewBuilder content: () -> Content) {
        self.content = content()
        self.tone = tone
        count = nil
        visible = dot
        value = nil
    }

    public var body: some View {
        if !visible {
            content
        } else if let count {
            decorated
                .accessibilityElement(children: .combine)
                .accessibilityValue(Text(verbatim: String(count)))
        } else {
            decorated
        }
    }

    @ViewBuilder private var decorated: some View {
        if environment.eControlPlacement == .navigation {
            // 系统栏需要把悬浮部分计入布局，避免被裁切或盖住相邻操作。
            ZStack(alignment: .topTrailing) {
                content
                mark
            }
        } else {
            content.overlay(alignment: .topTrailing) { mark }
        }
    }

    private var mark: some View {
        let fill = tone == .warning ? environment.eControlTheme.colors.warningFill : tone.color(in: environment)
        let accent = environment.eControlTheme.accentPair(scheme: environment.colorScheme,
                                                           contrast: environment.colorSchemeContrast)
        return Group {
            if let value {
                Text(verbatim: value)
                    .font(.system(size: 10, weight: .semibold).monospacedDigit())
                    .foregroundStyle(tone == .primary ? accent.foreground : fill.ink(in: environment))
                    .padding(.horizontal, 3)
                    .frame(minWidth: 16, minHeight: 16)
                    .background(fill, in: Capsule())
            } else {
                Circle().fill(fill).frame(width: 8, height: 8)
            }
        }
        .fixedSize()
        .alignmentGuide(.trailing) { min(3, $0.width * 0.3) }
        .alignmentGuide(.top) { $0.height * 0.5 }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// 非交互属性或状态标签。图标可选，状态含义应由标题完整表达。
public struct ETag: View {
    @Environment(\.self) private var environment
    private let title: Text
    private let tone: EStatusTone
    private let icon: String?

    /// 使用本地化标题，icon 为 Lucide 名称。
    public init(_ title: LocalizedStringResource, tone: EStatusTone = .neutral, icon: String? = nil) {
        self.init(Text(title), tone: tone, icon: icon)
    }

    /// 使用外部构造的文字，省略 icon 时只显示文字。
    public init(_ title: Text, tone: EStatusTone = .neutral, icon: String? = nil) {
        self.title = title
        self.tone = tone
        self.icon = icon
    }

    public var body: some View {
        let theme = environment.eControlTheme
        let color = tone.color(in: environment)
        return HStack(spacing: theme.spacing.inline) {
            if let icon {
                Image(lucide: icon).resizable().scaledToFit().frame(width: 14, height: 14)
                    .accessibilityHidden(true)
            }
            title
        }
        .font(theme.typography.caption)
        .foregroundStyle(tone == .warning ? color : color.mix(with: theme.colors.primary, by: environment.colorScheme == .light ? 0.45 : 0.15))
        .padding(.horizontal, theme.spacing.controlGroup)
        .padding(.vertical, theme.spacing.inline)
        .background(tone == .warning ? theme.colors.warningSurface : color.opacity(0.1), in: RoundedRectangle(cornerRadius: theme.radius.tag, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

private extension Color {
    // 非品牌色没有固定的前景色对，按当前外观的线性 sRGB 亮度选择对比度较高的一侧。
    func ink(in environment: EnvironmentValues) -> Color {
        let rgb = resolve(in: environment)
        let luminance = 0.2126 * rgb.linearRed + 0.7152 * rgb.linearGreen + 0.0722 * rgb.linearBlue
        return luminance > 0.179 ? .black : .white
    }
}
#endif
