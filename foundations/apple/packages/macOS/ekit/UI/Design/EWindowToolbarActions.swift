#if os(macOS)
import SwiftUI

public extension View {
    /// 挂在占满窗口宽度的根视图。宽度低于 compactBelow（pt）时，前后操作按原顺序进入更多菜单。
    /// primary 用 EButton 承载始终可见的操作及弹层。两侧用带标题的 EAction，确保折叠菜单和辅助功能可读。
    func eWindowToolbarActions<Primary: View, Leading: View, Trailing: View>(
        compactBelow: CGFloat,
        moreTitle: Text,
        @ViewBuilder primary: () -> Primary,
        @ViewBuilder leading: () -> Leading,
        @ViewBuilder trailing: () -> Trailing
    ) -> some View {
        modifier(EWindowToolbarActions(compactBelow: compactBelow, moreTitle: moreTitle,
                                       primary: primary(), leading: leading(), trailing: trailing()))
    }

    /// 用在主按钮的 Label 上。零和负数不占位，超过 99 显示 99+，辅助功能保留实际值。
    /// 系统 badge 在组合工具栏项上会锚定整组的右边缘。
    @ViewBuilder
    func eToolbarBadge(_ count: Int) -> some View {
        if count > 0 {
            HStack(alignment: .top, spacing: 1) {
                self.frame(minHeight: 20)
                EToolbarCount(count: count)
            }
            .accessibilityElement(children: .combine)
            .accessibilityValue(Text(verbatim: String(count)))
        } else {
            self
        }
    }
}

private struct EToolbarCount: View {
    @Environment(\.eControlTheme) private var theme
    let count: Int

    var body: some View {
        Text(verbatim: count > 99 ? "99+" : String(count))
            .font(.system(size: 10, weight: .semibold).monospacedDigit())
            .foregroundStyle(theme.colors.onAccent)
            .padding(.horizontal, 3)
            .frame(minWidth: 16, minHeight: 16)
            .background(theme.colors.accent, in: Capsule())
            .accessibilityHidden(true)
    }
}

private struct EWindowToolbarActions<Primary: View, Leading: View, Trailing: View>: ViewModifier {
    let compactBelow: CGFloat
    let moreTitle: Text
    let primary: Primary
    let leading: Leading
    let trailing: Trailing
    @State private var compact = false

    func body(content: Content) -> some View {
        content
            .onGeometryChange(for: Bool.self) { [compactBelow] in $0.size.width < compactBelow } action: { compact = $0 }
            .toolbar {
                // 一个系统工具栏项承载混排按钮，避免系统按文字和图标拆成两块玻璃。
                ToolbarItem(placement: .primaryAction) {
                    HStack(spacing: 0) {
                        if !compact { leading }
                        primary
                        if compact {
                            Group(subviews: Group {
                                leading
                                trailing
                            }) { actions in
                                if !actions.isEmpty {
                                    Menu {
                                        ForEach(actions) { $0.labelStyle(.titleAndIcon) }
                                    } label: {
                                        Label { moreTitle } icon: { Image(lucide: "ellipsis") }
                                    }
                                    .menuIndicator(.hidden)
                                    .help(moreTitle)
                                }
                            }
                        } else {
                            trailing
                        }
                    }
                    .labelStyle(.iconOnly)
                    .eControlPlacement(.toolbar)
                    .buttonStyle(EWindowToolbarButtonStyle())
                    .padding(.horizontal, 2)
                    .fixedSize()
                }
            }
    }
}

private struct EWindowToolbarButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        EWindowToolbarLabel(configuration: configuration)
    }
}

private struct EWindowToolbarLabel: View {
    @Environment(\.isEnabled) private var enabled
    @Environment(\.eControlTheme) private var theme
    @State private var hovering = false
    let configuration: ButtonStyleConfiguration

    var body: some View {
        configuration.label
            .padding(.horizontal, 6)
            .frame(minWidth: 30, minHeight: 24)
            .contentShape(Rectangle())
            .background(configuration.isPressed ? theme.colors.text.opacity(0.12)
                        : hovering && enabled ? theme.colors.hover : .clear, in: Capsule())
            .onHover { hovering = $0 }
            .opacity(enabled ? 1 : 0.5)
    }
}
#endif
