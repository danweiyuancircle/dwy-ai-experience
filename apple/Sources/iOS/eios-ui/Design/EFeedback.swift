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
            EProgressView().accessibilityHidden(title != nil)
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
                EProgressView().controlSize(.large).accessibilityHidden(true)
                title?.font(theme.typography.secondary.weight(.medium))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.vertical, theme.spacing.section)
            .padding(.horizontal, theme.spacing.group)
            if let onCancel {
                Divider()
                Button(role: .cancel, action: onCancel) {
                    Text("cancel", bundle: .module)
                        .font(theme.typography.secondary.weight(.medium))
                        .frame(maxWidth: .infinity, minHeight: theme.size.actionHeight)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
            }
        }
        .frame(maxWidth: typeSize.isAccessibilitySize ? .infinity : 168)
        .modifier(EFeedbackSurface(shape: RoundedRectangle(cornerRadius: theme.spacing.section, style: .continuous)))
    }

    private var compact: some View {
        HStack(spacing: theme.spacing.controlGroup) {
            ELoading(title)
            if let onCancel {
                Button(role: .cancel, action: onCancel) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.title2)
                        .symbolRenderingMode(.hierarchical)
                        .foregroundStyle(.secondary)
                        .frame(minWidth: theme.size.iconHit, minHeight: theme.size.iconHit)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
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

/// 定量进度的外部边界校验；拒绝 NaN/无穷大/越界，不伪造百分比。
public struct EProgressValue: Equatable, Sendable {
    public let fraction: Double

    public enum ValidationError: Error, Equatable { case invalidFraction }

    public init(fraction: Double) throws {
        guard fraction.isFinite, (0...1).contains(fraction) else { throw ValidationError.invalidFraction }
        self.fraction = fraction
    }
}

/// 真实任务阶段由业务回写；取消请求不等于取消完成。
public enum ETaskPhase: Sendable {
    case running
    case cancelling
    case cancelled
    case succeeded
    case failed
}

/// 原生进度与可取消任务展示。nil 表示不定量，不启动任务、不超时、不隐式重试。
public struct ETaskProgress<CancelLabel: View>: View {
    fileprivate enum Layout {
        case inline
        case centered
    }

    @Environment(\.eControlTheme) private var theme
    private let title: Text
    private let phase: ETaskPhase
    private let progress: EProgressValue?
    private let layout: Layout
    private let cancel: (() -> Void)?
    private let cancelLabel: CancelLabel

    public init(
        title: Text,
        phase: ETaskPhase,
        progress: EProgressValue? = nil,
        cancel: (() -> Void)?,
        @ViewBuilder cancelLabel: () -> CancelLabel
    ) {
        self.init(title: title, phase: phase, progress: progress, layout: .inline, cancel: cancel, cancelLabel: cancelLabel)
    }

    fileprivate init(
        title: Text,
        phase: ETaskPhase,
        progress: EProgressValue?,
        layout: Layout,
        cancel: (() -> Void)?,
        @ViewBuilder cancelLabel: () -> CancelLabel
    ) {
        self.title = title
        self.phase = phase
        self.progress = progress
        self.layout = layout
        self.cancel = cancel
        self.cancelLabel = cancelLabel()
    }

    public var body: some View {
        VStack(alignment: layout == .centered ? .center : .leading, spacing: theme.spacing.controlGroup) {
            if layout == .centered {
                indicator
                title.font(theme.typography.body).multilineTextAlignment(.center)
            } else {
                title.font(theme.typography.body)
                indicator
            }
            if let cancel, phase == .running {
                EButton(action: cancel) { cancelLabel }
            }
        }
        .frame(maxWidth: .infinity, alignment: layout == .centered ? .center : .leading)
    }

    @ViewBuilder private var indicator: some View {
        if phase == .running || phase == .cancelling {
            if let progress {
                EProgressView(value: progress.fraction)
                    .frame(maxWidth: layout == .centered ? 240 : .infinity)
                    .accessibilityLabel(title)
            } else {
                EProgressView().accessibilityLabel(title)
            }
        }
    }
}

public extension ETaskProgress where CancelLabel == EmptyView {
    init(title: Text, phase: ETaskPhase, progress: EProgressValue? = nil) {
        self.init(title: title, phase: phase, progress: progress, cancel: nil) { EmptyView() }
    }
}

/// 覆盖正在执行阻断式操作的页面。等待与取消的任务生命周期由调用方持有。
public struct EBlockingProgressOverlay<CancelLabel: View>: View {
    @Environment(\.eControlTheme) private var theme
    private let progressView: ETaskProgress<CancelLabel>

    /// 放在宿主内容的 overlay 上。进度用 0...1 表示；缺少有效进度时显示转圈。
    public init(title: Text, progress: Double? = nil, cancel: (() -> Void)? = nil,
                @ViewBuilder cancelLabel: () -> CancelLabel) {
        progressView = ETaskProgress(title: title, phase: .running,
                                     progress: progress.flatMap { try? EProgressValue(fraction: $0) },
                                     layout: .centered, cancel: cancel, cancelLabel: cancelLabel)
    }

    public var body: some View {
        ZStack {
            theme.colors.background.opacity(0.82).ignoresSafeArea()
            progressView
                .eControlPlacement(.content)
                .padding(theme.spacing.cardInset)
                .modifier(EFeedbackSurface(shape: RoundedRectangle(cornerRadius: theme.radius.card, style: .continuous)))
                .padding(.horizontal, theme.spacing.group)
        }
    }
}

public extension EBlockingProgressOverlay where CancelLabel == EmptyView {
    /// 适用于不可取消的阻断式任务。
    init(title: Text, progress: Double? = nil) {
        self.init(title: title, progress: progress) { EmptyView() }
    }
}

#endif
