#if os(macOS)
import SwiftUI
import EDesignCore

/// 外部进度先通过此边界校验；无效数值由业务转成错误，UI 不截断或伪造百分比。
public struct EProgressFraction: Equatable, Sendable {
    public let value: Double
    public init?(_ value: Double) {
        guard value.isFinite, (0...1).contains(value) else { return nil }
        self.value = value
    }
}

/// 行内使用 ELoading()，局部或窗口独占任务使用 eLoading 修饰符。
public struct ELoading: View {
    /// 默认只锁定宿主区域，window 使用所属窗口的原生模态面板。
    public enum Scope { case local, window }

    @Environment(\.eControlTheme) private var theme
    private let title: Text?

    /// 行内加载可省略本地化标题。
    public init(_ title: Text? = nil) { self.title = title }

    public var body: some View {
        HStack(spacing: theme.spacing.controlGroup) {
            EProgressView().controlSize(.small).accessibilityHidden(title != nil)
            if let title { title.font(theme.typography.body) }
        }
        .accessibilityElement(children: .combine)
    }
}

public extension View {
    /// progress 为 0...1 的完成比例，缺失或无效时显示不定进度。取消清理完成后由宿主复位状态。
    func eLoading(_ isLoading: Bool, title: Text? = nil, scope: ELoading.Scope = .local,
                  progress: Double? = nil, onCancel: (() -> Void)? = nil) -> some View {
        modifier(ELoadingModifier(isLoading: isLoading, scope: scope, title: title,
                                  fraction: progress.flatMap(EProgressFraction.init), onCancel: onCancel))
    }
}

private struct ELoadingModifier: ViewModifier {
    let isLoading: Bool
    let scope: ELoading.Scope
    @Environment(\.eControlTheme) private var theme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    let title: Text?
    let fraction: EProgressFraction?
    let onCancel: (() -> Void)?

    func body(content: Content) -> some View {
        switch scope {
        case .local:
            content.disabled(isLoading)
                .accessibilityHidden(isLoading)
                .overlay { if isLoading { localOverlay } }
        case .window:
            content.eSheet(isPresented: .constant(isLoading)) { windowContent }
        }
    }

    private var windowContent: some View {
        VStack(spacing: 0) {
            ETaskProgress(title ?? Text("common.loading", tableName: "Workflow", bundle: .module), fraction: fraction) { EmptyView() }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(theme.spacing.pageInset)
            if let onCancel {
                Divider()
                EButton(role: .cancel, action: onCancel) {
                    Text("common.cancel", tableName: "Workflow", bundle: .module)
                }
                .keyboardShortcut(.cancelAction)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.horizontal, theme.spacing.pageInset)
                .padding(.vertical, theme.spacing.group)
            }
        }
        .frame(width: 320)
        .interactiveDismissDisabled()
    }

    private var localOverlay: some View {
        ZStack {
            theme.colors.background.opacity(reduceTransparency ? 1 : 0.68)
            if reduceTransparency {
                indicator.background(theme.colors.elevatedSurface, in: Capsule())
                    .overlay { Capsule().strokeBorder(theme.colors.separator) }
            } else {
                indicator.glassEffect(.regular, in: Capsule())
            }
        }
    }

    private var indicator: some View {
        HStack(spacing: theme.spacing.controlGroup) {
            if let fraction {
                if let title { title.font(theme.typography.body).lineLimit(1).truncationMode(.middle) }
                Text(fraction.value, format: .percent.precision(.fractionLength(0)).rounded(rule: .down))
                    .monospacedDigit().fixedSize()
            } else {
                ELoading(title).lineLimit(1).truncationMode(.middle)
            }
            if let onCancel {
                Button(role: .cancel, action: onCancel) {
                    Image(systemName: "xmark.circle.fill")
                        .symbolRenderingMode(.hierarchical)
                        .foregroundStyle(.secondary)
                        .frame(width: theme.iconSide, height: theme.iconSide)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("common.cancel", tableName: "Workflow", bundle: .module))
                .help(Text("common.cancel", tableName: "Workflow", bundle: .module))
            }
        }
        .padding(.leading, theme.spacing.group)
        .padding(.trailing, onCancel == nil ? theme.spacing.group : theme.spacing.inline)
        .padding(.vertical, onCancel == nil ? theme.spacing.controlGroup : theme.spacing.inline)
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
                VStack(alignment: .leading, spacing: theme.spacing.fieldLabel) {
                    HStack {
                        title.font(theme.typography.body)
                        Spacer(minLength: theme.spacing.controlGroup)
                        Text(fraction.value, format: .percent.precision(.fractionLength(0)).rounded(rule: .down))
                            .monospacedDigit().foregroundStyle(.secondary).fixedSize()
                    }
                    EProgressView(value: fraction.value)
                        .progressViewStyle(.linear)
                        .controlSize(.small)
                        .accessibilityLabel(title)
                }
            } else {
                ELoading(title)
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

/// 无操作的短反馈。由 .eToast 挂在页面根部，或在自定义位置直接放置。
public struct EToast: View {
    @Environment(\.eControlTheme) private var theme
    @Environment(\.locale) private var locale
    private let center: EToastCenter

    /// 与调用 show 的页面共用同一实例。
    public init(_ center: EToastCenter) { self.center = center }

    public var body: some View {
        ZStack {
            if let message = center.message {
                HStack(spacing: theme.spacing.controlGroup) {
                    Image(systemName: message.systemImage)
                        .foregroundStyle(message.tone.color(theme.colors)).accessibilityHidden(true)
                    message.title.text(locale: locale)
                        .foregroundStyle(theme.colors.text)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .font(theme.typography.body)
                .padding(.horizontal, theme.spacing.group)
                .padding(.vertical, theme.spacing.controlGroup)
                .modifier(EFeedbackSurface())
                .modifier(EToastPresentation(center, message: message))
            }
        }
        .eMotion(.feedback, value: center.message != nil)
    }
}

public extension View {
    /// 在底部安全区域内显示一条提示，不改变宿主尺寸。
    func eToast(_ center: EToastCenter) -> some View {
        overlay(alignment: .bottom) {
            EToast(center)
                .frame(maxWidth: 360)
                .padding(.horizontal, 16)
                .padding(.bottom, 44)
        }
    }
}

private struct EFeedbackSurface: ViewModifier {
    @Environment(\.eControlTheme) private var theme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: theme.cardRadius)
        if reduceTransparency {
            content.background(theme.colors.elevatedSurface, in: shape)
                .overlay { shape.strokeBorder(theme.colors.separator) }
        } else {
            content.background {
                shape.fill(.regularMaterial)
                    .shadow(color: .black.opacity(0.07), radius: 4, y: 1)
            }
        }
    }
}
#endif
