#if os(iOS)
import SwiftUI


/// 带权益锁标的专业操作；锁标不阻止点击，权益检查和购买引导由宿主执行。
public struct EProActionButton<ELabel: View>: View {
    private let label: ELabel
    private let role: ButtonRole?
    private let emphasis: EButtonEmphasis
    private let isLocked: Bool
    private let lockedHint: ETextContent
    private let isBusy: Bool
    private let action: () -> Void

    /// 自定义标签保留原生 Button 的名称推导；busy 标签仍需包含真实操作名称，role 原样传给基础按钮以保留危险操作语义。
    public init(emphasis: EButtonEmphasis = .primary, role: ButtonRole? = nil, isLocked: Bool, lockedHint: ETextContent,
                isBusy: Bool = false, action: @escaping () -> Void, @ViewBuilder label: () -> ELabel) {
        self.label = label()
        self.role = role
        self.emphasis = emphasis
        self.isLocked = isLocked
        self.lockedHint = lockedHint
        self.isBusy = isBusy
        self.action = action
    }

    /// Text 保留本地化或 verbatim 语义；busy 禁止重复启动，仍保留操作名称。
    public init(_ title: ETextContent, isLocked: Bool, lockedHint: ETextContent, isBusy: Bool = false,
                emphasis: EButtonEmphasis = .primary, action: @escaping () -> Void) where ELabel == ETextContent {
        self.init(emphasis: emphasis, isLocked: isLocked, lockedHint: lockedHint, isBusy: isBusy,
                  action: action) { title }
    }

    /// 资源携带消费方 bundle，不在项目组件内推断 App 的本地化来源。
    public init(_ title: LocalizedStringResource, isLocked: Bool, lockedHint: LocalizedStringResource,
                isBusy: Bool = false, emphasis: EButtonEmphasis = .primary,
                action: @escaping () -> Void) where ELabel == ETextContent {
        self.init(ETextContent(title), isLocked: isLocked, lockedHint: ETextContent(lockedHint), isBusy: isBusy,
                  emphasis: emphasis, action: action)
    }

    public var body: some View {
        EButton(emphasis: emphasis, role: role, isBusy: isBusy, action: action) {
            label.eProLock(isLocked, placement: emphasis == .primary ? .primary : .inline, hint: lockedHint)
        }
        .accessibilityHint(isLocked ? lockedHint : ETextContent(verbatim: ""))
    }
}

/// 主次文字按钮、整行、工具卡片及纯图标各有固定位置。只装饰最终操作，不改变授权状态。
public enum EProLockPlacement: Sendable {
    case primary, inline, row, tile, icon

    var side: CGFloat {
        switch self {
        case .primary, .inline: 13
        case .row, .tile: 12
        case .icon: 11
        }
    }
}

private struct EProLock: View {
    @Environment(\.eControlTheme) private var theme
    @ScaledMetric(relativeTo: .body) private var scale: CGFloat = 1
    let placement: EProLockPlacement

    var body: some View {
        let side = placement.side * min(scale, 1.4)
        Image(lucide: "lock")
            .resizable().scaledToFit()
            .frame(width: side, height: side)
            .foregroundStyle(placement == .primary ? AnyShapeStyle(.foreground) : AnyShapeStyle(theme.colors.secondary))
            .accessibilityHidden(true)
            .allowsHitTesting(false)
    }
}

public extension View {
    /// 传入当前权益和本地化提示。挂在按钮或标签上，点击和权限检查仍由宿主负责。
    func eProLock(_ locked: Bool, placement: EProLockPlacement, hint: Text) -> some View {
        modifier(EProLockModifier(locked: locked, placement: placement, hint: hint))
    }
}

private struct EProLockModifier: ViewModifier {
    @Environment(\.eControlTheme) private var theme
    let locked: Bool
    let placement: EProLockPlacement
    let hint: Text

    func body(content: Content) -> some View {
        decorated(content).accessibilityHint(locked ? hint : Text(verbatim: ""))
    }

    @ViewBuilder private func decorated(_ content: Content) -> some View {
        switch placement {
        case .inline, .primary, .row:
            HStack(spacing: theme.spacing.inline) {
                content
                if placement == .row { Spacer(minLength: 0) }
                if locked { EProLock(placement: placement) }
            }
        case .icon:
            content.overlay(alignment: .topTrailing) {
                if locked {
                    EProLock(placement: placement)
                        .offset(x: placement.side * 0.55, y: -placement.side * 0.55)
                }
            }
        case .tile:
            content.overlay(alignment: .topTrailing) {
                if locked {
                    EProLock(placement: placement)
                        .padding(8)
                }
            }
        }
    }
}
#endif
