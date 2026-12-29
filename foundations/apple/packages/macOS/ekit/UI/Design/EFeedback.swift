#if os(macOS)
import SwiftUI

/// 局部只阻止被修饰区域的交互，窗口级等待使用所属窗口的模态面板。
public enum EProgressScope { case local, window }

private struct EInlineProgress: View {
    @Environment(\.eControlTheme) private var theme
    private let title: Text?

    init(_ title: Text? = nil) { self.title = title }

    var body: some View {
        HStack(spacing: theme.spacing.controlGroup) {
            ProgressView().controlSize(.small).accessibilityHidden(title != nil)
            if let title { title.font(theme.typography.body) }
        }
        .accessibilityElement(children: .combine)
    }
}

public extension View {
    /// 任务阻止继续操作时使用，默认只覆盖局部。省略 progress 表示未知进度，宿主完成清理后再复位 isPresented。
    func eProgressView(_ isPresented: Bool, title: Text? = nil, scope: EProgressScope = .local,
                   progress: Double? = nil, phase: ETaskPhase = .running, onCancel: (() -> Void)? = nil) -> some View {
        modifier(EProgressModifier(isLoading: isPresented, scope: scope, title: title,
                                  progress: progress, phase: phase, onCancel: onCancel))
    }
}

private struct EProgressModifier: ViewModifier {
    let isLoading: Bool
    let scope: EProgressScope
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
        let shape = RoundedRectangle(cornerRadius: theme.fieldRadius, style: .continuous)
        return ZStack {
            theme.colors.background.opacity(reduceTransparency ? 1 : 0.68)
            indicator
                .background(theme.colors.surface, in: shape)
                .overlay { shape.strokeBorder(theme.colors.border, lineWidth: theme.borderWidth).allowsHitTesting(false) }
        }
    }

    private var indicator: some View {
        let fraction = progress.flatMap(EProgressValue.init)?.fraction
        let canCancel = onCancel != nil && phase == .running
        return HStack(spacing: theme.spacing.controlGroup) {
            if phase.isActive {
                ELocalProgressRing(fraction: fraction)
                    .accessibilityHidden(title != nil || fraction != nil)
            }
            title?.font(theme.typography.body.weight(.medium))
                .foregroundStyle(theme.colors.text).lineLimit(1).truncationMode(.middle)
            if phase.isActive, let fraction {
                Text(fraction, format: .percent.precision(.fractionLength(0)).rounded(rule: .down))
                    .monospacedDigit().foregroundStyle(theme.colors.secondaryText).fixedSize()
            }
            if let onCancel, phase == .running {
                Button(role: .cancel, action: {
                    cancellation.request(onCancel)
                }) {
                    EIcon("x")
                        .foregroundStyle(theme.colors.secondaryText)
                        .frame(width: theme.iconSide, height: theme.iconSide)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(cancellation.requested)
                .accessibilityLabel(Text("common.cancel", tableName: "Workflow", bundle: .module))
                .help(Text("common.cancel", tableName: "Workflow", bundle: .module))
            }
        }
        .padding(.leading, theme.spacing.group)
        .padding(.trailing, canCancel ? theme.spacing.controlGroup : theme.spacing.group)
        .padding(.vertical, theme.spacing.inline)
        .frame(minHeight: theme.actionHeight + theme.spacing.controlGroup)
    }
}

private struct ELocalProgressRing: View {
    @Environment(\.eControlTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let fraction: Double?

    var body: some View {
        let stroke = StrokeStyle(lineWidth: theme.iconGlyph / 8, lineCap: .round)
        let arc = Circle().trim(from: 0, to: fraction ?? 0.32)
            .stroke(theme.accent, style: stroke)
            .rotationEffect(.degrees(-90))
        Circle().stroke(theme.accent.opacity(0.16), style: stroke)
            .overlay {
                if fraction == nil && !reduceMotion {
                    arc.keyframeAnimator(initialValue: 0.0, repeating: true) { view, angle in
                        view.rotationEffect(.degrees(angle))
                    } keyframes: { _ in
                        LinearKeyframe(360.0, duration: 0.85)
                    }
                } else {
                    arc
                }
            }
            .frame(width: theme.iconGlyph, height: theme.iconGlyph)
            .accessibilityRepresentation { ProgressView(value: fraction) }
    }
}

/// 任务进度由宿主回写。无有效比例时显示不定进度，取消请求不结束任务。
public struct EProgress<Actions: View>: View {
    @Environment(\.eControlTheme) private var theme
    @State private var cancellation = ETaskCancellation()
    private let title: Text?
    private let progress: EProgressValue?
    private let phase: ETaskPhase
    private let hint: Text?
    private let onCancel: (() -> Void)?
    private let actions: Actions

    /// 行内等待省略 progress。任务有可量化的总量时传入 0...1 的完成比例。
    public init(_ title: LocalizedStringResource, progress: Double? = nil, phase: ETaskPhase = .running,
                hint: Text? = nil, @ViewBuilder actions: () -> Actions = { EmptyView() },
                onCancel: (() -> Void)? = nil) {
        self.init(Text(title), progress: progress, phase: phase, hint: hint, actions: actions, onCancel: onCancel)
    }

    /// 传入已本地化标题和说明。onCancel 只请求取消，宿主用 phase 和实际任务状态驱动界面。
    public init(_ title: Text? = nil, progress: Double? = nil, phase: ETaskPhase = .running,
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
                title.foregroundStyle(theme.colors.text)
            } else if let progress {
                HStack {
                    title.foregroundStyle(theme.colors.text)
                    Spacer(minLength: theme.spacing.controlGroup)
                    Text(progress.fraction, format: .percent.precision(.fractionLength(0)).rounded(rule: .down))
                        .monospacedDigit().foregroundStyle(theme.colors.secondaryText).fixedSize()
                }
                ProgressView(value: progress.fraction)
                    .progressViewStyle(.linear)
                    .controlSize(.small)
                    .accessibilityLabel(title ?? Text("common.loading", tableName: "Workflow", bundle: .module))
            } else {
                EInlineProgress(title)
            }
            hint?.font(theme.typography.secondary).foregroundStyle(theme.colors.secondaryText)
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
                let shape = RoundedRectangle(cornerRadius: theme.cardRadius, style: .continuous)
                HStack(spacing: theme.spacing.controlGroup) {
                    Image(lucide: message.systemImage)
                        .foregroundStyle(message.tone.color(theme.colors))
                        .accessibilityHidden(true)
                    message.title.text(locale: locale)
                        .foregroundStyle(theme.colors.text)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .font(theme.typography.body)
                .padding(.horizontal, theme.spacing.group)
                .padding(.vertical, theme.spacing.controlGroup)
                .background {
                    shape.fill(theme.colors.elevatedSurface)
                        .shadow(color: theme.colors.shadow, radius: 4, y: 1)
                }
                .overlay { shape.strokeBorder(theme.colors.border, lineWidth: theme.borderWidth) }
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
                .padding(.horizontal)
                .padding(.bottom, 100)
        }
    }
}

#endif
