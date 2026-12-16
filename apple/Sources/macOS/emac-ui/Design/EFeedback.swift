#if os(macOS)
import SwiftUI
import EDesignCore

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
            ProgressView().controlSize(.small).accessibilityHidden(title != nil)
            if let title { title.font(theme.typography.body) }
        }
        .accessibilityElement(children: .combine)
    }
}

public extension View {
    /// 不定时等待，取消后由宿主结束遮罩。
    func eLoading(_ isLoading: Bool, title: Text? = nil, scope: ELoading.Scope = .local,
                  onCancel: (() -> Void)? = nil) -> some View {
        modifier(ELoadingModifier(isLoading: isLoading, scope: scope, title: title,
                                  progress: nil, phase: .running, onCancel: onCancel))
    }

    /// 局部或所属窗口的任务进度，宿主在清理结束后复位 isPresented。
    func eProgress(_ isPresented: Bool, title: Text, scope: ELoading.Scope = .local,
                   progress: Double? = nil, phase: ETaskPhase = .running, onCancel: (() -> Void)? = nil) -> some View {
        modifier(ELoadingModifier(isLoading: isPresented, scope: scope, title: title,
                                  progress: progress, phase: phase, onCancel: onCancel))
    }
}

private struct ELoadingModifier: ViewModifier {
    let isLoading: Bool
    let scope: ELoading.Scope
    @Environment(\.eControlTheme) private var theme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    let title: Text?
    let progress: Double?
    let phase: ETaskPhase
    @State private var cancellation = ETaskCancellation()
    let onCancel: (() -> Void)?

    func body(content: Content) -> some View {
        switch scope {
        case .local:
            content.disabled(isLoading)
                .accessibilityHidden(isLoading)
                .overlay { if isLoading { localOverlay } }
                .onChange(of: isLoading && phase == .running) { cancellation = ETaskCancellation() }
        case .window:
            content.eSheet(isPresented: .constant(isLoading)) { windowContent }
        }
    }

    private var windowContent: some View {
        EProgress(title ?? Text("common.loading", tableName: "Workflow", bundle: .module),
                  progress: progress, phase: phase, onCancel: onCancel)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(theme.spacing.pageInset)
            .frame(width: 320)
            .interactiveDismissDisabled()
    }

    private var localOverlay: some View {
        ZStack {
            theme.colors.background.opacity(reduceTransparency ? 1 : 0.68)
            if reduceTransparency {
                indicator.background(theme.colors.elevatedSurface, in: Capsule())
                    .overlay { Capsule().strokeBorder(theme.colors.border, lineWidth: theme.borderWidth) }
            } else {
                indicator.glassEffect(.regular, in: Capsule())
            }
        }
    }

    private var indicator: some View {
        HStack(spacing: theme.spacing.controlGroup) {
            if !phase.isActive {
                title
            } else if let fraction = progress.flatMap(EProgressValue.init) {
                if let title { title.font(theme.typography.body).lineLimit(1).truncationMode(.middle) }
                Text(fraction.fraction, format: .percent.precision(.fractionLength(0)).rounded(rule: .down))
                    .monospacedDigit().fixedSize()
            } else {
                ELoading(title).lineLimit(1).truncationMode(.middle)
            }
            if let onCancel, phase == .running {
                Button(role: .cancel, action: {
                    cancellation.request(onCancel)
                }) {
                    Image(systemName: "xmark.circle.fill")
                        .symbolRenderingMode(.hierarchical)
                        .foregroundStyle(.secondary)
                        .frame(width: theme.iconSide, height: theme.iconSide)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .disabled(cancellation.requested)
                .accessibilityLabel(Text("common.cancel", tableName: "Workflow", bundle: .module))
                .help(Text("common.cancel", tableName: "Workflow", bundle: .module))
            }
        }
        .padding(.leading, theme.spacing.group)
        .padding(.trailing, onCancel == nil ? theme.spacing.group : theme.spacing.inline)
        .padding(.vertical, onCancel == nil ? theme.spacing.controlGroup : theme.spacing.inline)
    }
}

/// 任务进度由宿主回写。无有效比例时显示不定进度，取消请求不结束任务。
public struct EProgress<Actions: View>: View {
    @Environment(\.eControlTheme) private var theme
    @State private var cancellation = ETaskCancellation()
    private let title: Text
    private let progress: EProgressValue?
    private let phase: ETaskPhase
    private let hint: Text?
    private let onCancel: (() -> Void)?
    private let actions: Actions

    public init(_ title: LocalizedStringResource, progress: Double? = nil, phase: ETaskPhase = .running,
                hint: Text? = nil, @ViewBuilder actions: () -> Actions = { EmptyView() },
                onCancel: (() -> Void)? = nil) {
        self.init(Text(title), progress: progress, phase: phase, hint: hint, actions: actions, onCancel: onCancel)
    }

    public init(_ title: Text, progress: Double? = nil, phase: ETaskPhase = .running,
                hint: Text? = nil, @ViewBuilder actions: () -> Actions = { EmptyView() },
                onCancel: (() -> Void)? = nil) {
        self.title = title
        self.progress = progress.flatMap(EProgressValue.init)
        self.phase = phase
        self.hint = hint
        self.onCancel = onCancel
        self.actions = actions()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: theme.spacing.controlGroup) {
            if !phase.isActive {
                title
            } else if let progress {
                HStack {
                    title
                    Spacer(minLength: theme.spacing.controlGroup)
                    Text(progress.fraction, format: .percent.precision(.fractionLength(0)).rounded(rule: .down))
                        .monospacedDigit().foregroundStyle(.secondary).fixedSize()
                }
                ProgressView(value: progress.fraction)
                    .progressViewStyle(.linear)
                    .controlSize(.small)
                    .accessibilityLabel(title)
            } else {
                ELoading(title)
            }
            hint?.font(theme.typography.secondary).foregroundStyle(.secondary)
            if let onCancel, phase == .running {
                EButton(role: .cancel, action: {
                    cancellation.request(onCancel)
                }) { Text("common.cancel", tableName: "Workflow", bundle: .module) }
                .disabled(cancellation.requested)
                .keyboardShortcut(.cancelAction)
            }
            actions
        }
        .onChange(of: phase) { _, phase in
            if phase == .running { cancellation = ETaskCancellation() }
        }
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
                .overlay { shape.strokeBorder(theme.colors.border, lineWidth: theme.borderWidth) }
        } else {
            content.background {
                shape.fill(.regularMaterial)
                    .shadow(color: .black.opacity(0.07), radius: 4, y: 1)
            }
        }
    }
}
#endif
