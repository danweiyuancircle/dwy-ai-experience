#if os(macOS)
import SwiftUI

extension EnvironmentValues {
    @Entry var eSettingsRowInset: CGFloat = 0
}

/// 设置分组卡片。行之间自动加缩进分隔线，条件行不显示时不会留下多余分隔线。
/// 原生 GroupBox 提供整组的背景和圆角，外层不再套卡片。
public struct EBusinessSettingsGroup<Content: View>: View {
    @Environment(\.eControlTheme) private var theme
    private let content: Content

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    public var body: some View {
        GroupBox {
            VStack(spacing: 0) {
                // 用 subviews 遍历而不是手写 Divider：if / ForEach 产生的行数在运行时才确定。
                Group(subviews: content) { subviews in
                    ForEach(subviews.indices, id: \.self) { index in
                        if index > 0 {
                            Divider().overlay(theme.colors.separator).padding(.horizontal, theme.spacing.group)
                        }
                        subviews[index]
                            .padding(.horizontal, theme.spacing.group)
                            .padding(.vertical, theme.spacing.formRow)
                    }
                }
            }
        }
        .environment(\.eSettingsRowInset, theme.spacing.formRow)
    }
}
#endif
