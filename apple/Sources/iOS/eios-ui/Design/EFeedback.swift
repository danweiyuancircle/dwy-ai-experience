#if os(iOS)
import SwiftUI
import UIKit
import ESharedCore
import EDesignCore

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
                let label = HStack(spacing: theme.spacing.controlGroup) {
                    Image(systemName: message.systemImage)
                        .foregroundStyle(message.tone.color(in: theme)).accessibilityHidden(true)
                    message.title.text(locale: locale)
                        .foregroundStyle(theme.colors.primary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .font(theme.typography.secondary)
                .padding(.horizontal, theme.spacing.group)
                .padding(.vertical, 10)
                // 长文案换行后收小圆角，避免胶囊两端侵入首尾行。
                ViewThatFits(in: .horizontal) {
                    label.modifier(EFeedbackSurface(shape: Capsule()))
                    label.modifier(EFeedbackSurface(shape: RoundedRectangle(cornerRadius: theme.radius.card)))
                }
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
                .padding(.bottom, 16)
        }
    }
}

/// 不定时长的行内加载指示器。省略标题时仅显示系统转圈。
public struct ELoading: View {
    @Environment(\.eControlTheme) private var theme
    private let title: Text?

    /// 标题由宿主本地化，任务生命周期由调用方管理。
    public init(_ title: Text? = nil) { self.title = title }

    public var body: some View {
        HStack(spacing: theme.spacing.controlGroup) {
            ProgressView().accessibilityHidden(title != nil)
            if let title {
                title.font(theme.typography.secondary.weight(.medium))
                    .foregroundStyle(theme.colors.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

public extension View {
    /// 阻止宿主范围内的操作并显示加载面板。覆盖整页时挂在导航容器外层。
    /// 取消只发送请求，宿主在任务结束或清理完成后将 isLoading 置为 false。
    func eLoading(_ isLoading: Bool, title: Text? = nil, onCancel: (() -> Void)? = nil) -> some View {
        disabled(isLoading)
            .accessibilityHidden(isLoading)
            .overlay {
                if isLoading { ELoadingOverlay(title: title, onCancel: onCancel) }
            }
    }
}

private struct ELoadingOverlay: View {
    @State private var cancellation = ETaskCancellation()

    @Environment(\.eControlTheme) private var theme
    let title: Text?
    let onCancel: (() -> Void)?

    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        ZStack {
            Color.black.opacity(scheme == .dark ? 0.22 : 0.08).ignoresSafeArea(.container)
            ViewThatFits(in: .vertical) {
                if title != nil {
                    panel.padding(.vertical, theme.spacing.section)
                }
                compact
            }
            .padding(.horizontal, theme.spacing.group)
        }
        .accessibilityAddTraits(.isModal)
    }

    private var panel: some View {
        VStack(spacing: 0) {
            VStack(spacing: theme.spacing.formRow) {
                ProgressView().controlSize(.large).accessibilityHidden(true)
                title?.font(theme.typography.secondary.weight(.medium))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.vertical, theme.spacing.section)
            .padding(.horizontal, theme.spacing.group)
            if let onCancel {
                Divider()
                Button(role: .cancel, action: { cancellation.request(onCancel) }) {
                    Text("cancel", bundle: .module)
                        .font(theme.typography.secondary.weight(.medium))
                        .frame(maxWidth: .infinity, minHeight: theme.size.actionHeight)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
                .disabled(cancellation.requested)
            }
        }
        .frame(maxWidth: typeSize.isAccessibilitySize ? .infinity : 168)
        .modifier(EFeedbackSurface(shape: RoundedRectangle(cornerRadius: theme.spacing.section, style: .continuous)))
    }

    private var compact: some View {
        HStack(spacing: theme.spacing.controlGroup) {
            ELoading(title)
            if let onCancel {
                Button(role: .cancel, action: { cancellation.request(onCancel) }) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.title2)
                        .symbolRenderingMode(.hierarchical)
                        .foregroundStyle(.secondary)
                        .frame(minWidth: theme.size.iconHit, minHeight: theme.size.iconHit)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .disabled(cancellation.requested)
                .accessibilityLabel(Text("cancel", bundle: .module))
            }
        }
        .padding(.leading, theme.spacing.group)
        .padding(.trailing, onCancel == nil ? theme.spacing.group : theme.spacing.inline)
        .padding(.vertical, onCancel == nil ? theme.spacing.group : theme.spacing.inline)
        .modifier(EFeedbackSurface(shape: RoundedRectangle(cornerRadius: 28, style: .continuous)))
    }
}

private struct EFeedbackSurface<Shape: InsettableShape>: ViewModifier {
    let shape: Shape
    @Environment(\.eControlTheme) private var theme
    @Environment(\.eControlPlacement) private var placement
    @Environment(\.displayScale) private var displayScale
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    func body(content: Content) -> some View {
        if #available(iOS 26, *), placement.usesGlass(for: .secondary), !reduceTransparency {
            content.glassEffect(.regular, in: shape)
        } else {
            content.background(theme.colors.surface, in: shape)
                .overlay { shape.strokeBorder(theme.colors.separator, lineWidth: theme.hairline(displayScale: displayScale)) }
        }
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
                    .accessibilityLabel(title)
            } else {
                ELoading(title)
            }
            hint?.font(theme.typography.secondary).foregroundStyle(.secondary)
            if let onCancel, phase == .running {
                EButton(role: .cancel, action: {
                    cancellation.request(onCancel)
                }) { Text("cancel", bundle: .module) }
                .disabled(cancellation.requested)
            }
            actions
        }
        .onChange(of: phase) { _, phase in
            if phase == .running { cancellation = ETaskCancellation() }
        }
    }
}

public extension View {
    /// 阻断宿主操作直到任务清理完毕，宿主负责复位 isPresented。
    func eProgress(_ isPresented: Bool, title: Text, progress: Double? = nil, phase: ETaskPhase = .running,
                   onCancel: (() -> Void)? = nil) -> some View {
        disabled(isPresented)
            .accessibilityHidden(isPresented)
            .overlay {
                if isPresented {
                    EProgressOverlay {
                        EProgress(title, progress: progress, phase: phase, onCancel: onCancel)
                    }
                }
            }
    }
}

private struct EProgressOverlay<Content: View>: View {
    @Environment(\.eControlTheme) private var theme
    @ViewBuilder let content: Content

    var body: some View {
        ZStack {
            theme.colors.background.opacity(0.82).ignoresSafeArea()
            content
                .eControlPlacement(.content)
                .padding(theme.spacing.cardInset)
                .modifier(EFeedbackSurface(shape: RoundedRectangle(cornerRadius: theme.radius.card, style: .continuous)))
                .padding(.horizontal, theme.spacing.group)
        }
        .accessibilityAddTraits(.isModal)
    }
}
#endif
