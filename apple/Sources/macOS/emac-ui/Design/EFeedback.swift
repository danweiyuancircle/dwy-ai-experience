#if os(macOS)
import SwiftUI
import AppKit

/// 外部进度先通过此边界校验；无效数值由业务转成错误，UI 不截断或伪造百分比。
public struct EProgressFraction: Equatable, Sendable {
    public let value: Double
    public init?(_ value: Double) {
        guard value.isFinite, (0...1).contains(value) else { return nil }
        self.value = value
    }
}

/// 外部任务进度；取消只请求业务取消，不代表任务已经结束。
public struct ETaskProgress<Actions: View>: View {
    @Environment(\.eControlTheme) private var theme
    private let title: Text
    private let fraction: EProgressFraction?
    private let actions: Actions

    /// fraction=nil 表示不定进度；取消或其他动作在 actions 中明确提供。
    public init(_ title: LocalizedStringResource, fraction: EProgressFraction? = nil,
                @ViewBuilder actions: () -> Actions) {
        self.init(Text(title), fraction: fraction, actions: actions)
    }

    public init(_ title: Text, fraction: EProgressFraction? = nil, @ViewBuilder actions: () -> Actions) {
        self.title = title
        self.fraction = fraction
        self.actions = actions()
    }

    public var body: some View {
        VStack(spacing: theme.spacing.group) {
            if let fraction {
                EProgressView(title, value: fraction.value)
            } else {
                EProgressView(title)
            }
            actions
        }
    }
}

extension ETaskProgress where Actions == EmptyView {
    public init(_ title: LocalizedStringResource, fraction: EProgressFraction? = nil) {
        self.init(title, fraction: fraction) { EmptyView() }
    }
}

/// 持久非模态通知。错误与需要操作的信息不自动消失，动作不禁用无关区域。
public struct ENotice<Actions: View>: View {
    @Environment(\.eControlTheme) private var theme
    @Environment(\.displayScale) private var displayScale
    private let title: Text
    private let tone: EStatusTone
    private let actions: Actions

    public init(_ title: LocalizedStringResource, tone: EStatusTone = .neutral,
                @ViewBuilder actions: () -> Actions) {
        self.init(Text(title), tone: tone, actions: actions)
    }

    public init(_ title: Text, tone: EStatusTone = .neutral, @ViewBuilder actions: () -> Actions) {
        self.title = title
        self.tone = tone
        self.actions = actions()
    }

    public var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: theme.spacing.controlGroup) {
                label
                Spacer(minLength: 0)
                actions.fixedSize(horizontal: true, vertical: false)
            }
            VStack(alignment: .leading, spacing: theme.spacing.controlGroup) {
                label
                actions.frame(maxWidth: .infinity, alignment: .trailing)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .font(theme.typography.secondary)
        .frame(minHeight: theme.fieldHeight)
        .padding(.leading, theme.spacing.group)
        .padding(.trailing, theme.spacing.inline)
        .padding(.vertical, theme.spacing.inline)
        .background(theme.colors.surface, in: RoundedRectangle(cornerRadius: theme.cardRadius))
        .overlay {
            RoundedRectangle(cornerRadius: theme.cardRadius)
                .strokeBorder(theme.colors.separator, lineWidth: 1 / displayScale)
        }
        .accessibilityElement(children: .contain)
    }

    private var label: some View {
        Label {
            title.foregroundStyle(theme.colors.text).fixedSize(horizontal: false, vertical: true)
        } icon: {
            Image(systemName: tone.symbol).foregroundStyle(tone.color(theme.colors)).accessibilityHidden(true)
        }
    }
}

extension ENotice where Actions == EmptyView {
    public init(_ title: LocalizedStringResource, tone: EStatusTone = .neutral) {
        self.init(title, tone: tone) { EmptyView() }
    }
}

/// 提示内容明确区分资源和原文；原文即使恰好等于翻译 key 也不经过资源解析。
public enum EToastTitle: Equatable {
    case localized(LocalizedStringResource)
    case verbatim(String)

    func text(locale: Locale) -> Text {
        switch self {
        case .localized(var resource):
            resource.locale = locale
            return Text(resource)
        case .verbatim(let value): return Text(verbatim: value)
        }
    }

    func resolve(locale: Locale) -> String {
        switch self {
        case .localized(var resource):
            resource.locale = locale
            return String(localized: resource)
        case .verbatim(let value): return value
        }
    }
}

/// 简短非关键提示；同文案再次通知使用新 id。需要持续阅读或操作的失败应使用 ENotice。
public struct EToastMessage: Identifiable, Equatable {
    public let id: UUID
    public let title: EToastTitle
    public let tone: EStatusTone

    /// 资源在渲染和公告时使用宿主 locale，保留消费方 bundle。
    public init(_ title: LocalizedStringResource, tone: EStatusTone = .success, id: UUID = UUID()) {
        self.id = id
        self.title = .localized(title)
        self.tone = tone
    }

    /// 已解析文案、用户原文或外部短消息不再作为本地化 key。
    public init(verbatim title: String, tone: EStatusTone = .success, id: UUID = UUID()) {
        self.id = id
        self.title = .verbatim(title)
        self.tone = tone
    }

    func announcement(locale: Locale) -> String { title.resolve(locale: locale) }
}

struct EToastLifetime: Equatable {
    let id: UUID?
    let hovering: Bool
    let focused: Bool
    let voiceOver: Bool

    var expiresAutomatically: Bool { id != nil && !hovering && !focused && !voiceOver }
}

/// 紧凑非模态轻提示，无可见关闭按钮；悬停、读屏或焦点期间保留，重要错误请用 ENotice。
public struct EToast: View {
    @Binding private var message: EToastMessage?
    @State private var hovering = false
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOverEnabled
    @Environment(\.locale) private var locale
    @Environment(\.eControlTheme) private var theme
    @Environment(\.displayScale) private var displayScale
    private let dismissTitle: Text
    private let dismissAfter: Duration
    @AccessibilityFocusState private var accessibilityFocused: Bool
    @FocusState private var keyboardFocused: Bool

    public init(message: Binding<EToastMessage?>, dismissTitle: LocalizedStringResource,
                dismissAfter: Duration = .seconds(2)) {
        self.init(message: message, dismissTitle: Text(dismissTitle), dismissAfter: dismissAfter)
    }

    /// dismissTitle 为辅助功能清除动作命名，不显示按钮；原文显式使用 Text(verbatim:)。
    public init(message: Binding<EToastMessage?>, dismissTitle: Text, dismissAfter: Duration = .seconds(2)) {
        self._message = message
        self.dismissTitle = dismissTitle
        self.dismissAfter = dismissAfter
    }

    public var body: some View {
        Group {
            if let message {
                Label {
                    message.title.text(locale: locale)
                        .foregroundStyle(theme.colors.text)
                        .fixedSize(horizontal: false, vertical: true)
                } icon: {
                    Image(systemName: message.tone.symbol)
                        .foregroundStyle(message.tone.color(theme.colors)).accessibilityHidden(true)
                }
                .font(theme.typography.body)
                .padding(.horizontal, theme.spacing.group)
                .padding(.vertical, theme.spacing.controlGroup)
                .background(theme.colors.elevatedSurface, in: RoundedRectangle(cornerRadius: theme.cardRadius))
                .overlay {
                    RoundedRectangle(cornerRadius: theme.cardRadius)
                        .strokeBorder(theme.colors.separator, lineWidth: 1 / displayScale)
                }
                .accessibilityElement(children: .combine)
                .accessibilityAction(named: dismissTitle) { self.message = nil }
                .accessibilityFocused($accessibilityFocused)
                .focusable()
                .focused($keyboardFocused)
                .onKeyPress(keys: [.escape, .return, .space]) { _ in
                    self.message = nil
                    return .handled
                }
                .onHover { hovering = $0 }
            }
        }
        .task(id: EToastLifetime(id: message?.id, hovering: hovering, focused: accessibilityFocused || keyboardFocused, voiceOver: voiceOverEnabled)) {
            guard let current = message, !hovering, !accessibilityFocused, !keyboardFocused else { return }
            if voiceOverEnabled {
                NSAccessibility.post(element: NSApp as Any, notification: .announcementRequested,
                                     userInfo: [.announcement: current.announcement(locale: locale),
                                                .priority: NSAccessibilityPriorityLevel.medium.rawValue])
                return
            }
            let lifetime = EToastLifetime(id: current.id, hovering: hovering, focused: accessibilityFocused || keyboardFocused,
                                            voiceOver: voiceOverEnabled)
            guard lifetime.expiresAutomatically else { return }
            do {
                try await Task.sleep(for: dismissAfter)
            } catch {
                // Task.sleep 的取消表示消息替换或宿主退出，不应清掉新消息。
                return
            }
            guard !Task.isCancelled, message?.id == current.id,
                  !hovering, !accessibilityFocused, !keyboardFocused, !voiceOverEnabled else { return }
            message = nil
        }
    }

}

extension View {
    /// 在窗口内容或独立面板的根视图显示底部轻提示。宿主负责消息，组件负责间距与消失时机。
    public func eToast(message: Binding<EToastMessage?>, dismissTitle: Text,
                       dismissAfter: Duration = .seconds(2)) -> some View {
        overlay(alignment: .bottom) {
            EToast(message: message, dismissTitle: dismissTitle, dismissAfter: dismissAfter)
                .frame(maxWidth: 360)
                .padding(.horizontal, 16)
                .padding(.bottom, 44)
        }
    }
}
#endif
