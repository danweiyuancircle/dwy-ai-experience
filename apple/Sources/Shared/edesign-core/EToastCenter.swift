import SwiftUI

/// 状态语义与品牌色独立，图标和文字同时表达状态。
public enum EStatusTone: String, CaseIterable, Sendable {
    case neutral
    case success
    case warning
    case error

    public var symbolName: String {
        switch self {
        case .neutral: "info.circle"
        case .success: "checkmark.circle"
        case .warning: "exclamationmark.triangle"
        case .error: "exclamationmark.circle"
        }
    }
}

/// 提示内容明确区分资源和原文；原文即使恰好等于翻译 key 也不经过资源解析。
package enum EToastTitle: Equatable {
    case localized(LocalizedStringResource)
    case verbatim(String)

    package func text(locale: Locale) -> Text {
        switch self {
        case .localized(var resource):
            resource.locale = locale
            return Text(resource)
        case .verbatim(let value): return Text(verbatim: value)
        }
    }

    package func resolve(locale: Locale) -> String {
        switch self {
        case .localized(var resource):
            resource.locale = locale
            return String(localized: resource)
        case .verbatim(let value): return value
        }
    }
}

/// 每次展示独立编号，避免旧计时器误清除下一条消息。
package struct EToastMessage: Identifiable, Equatable {
    package let id = UUID()
    package let systemImage: String
    package let title: EToastTitle
    package let tone: EStatusTone

    /// 资源在渲染和公告时使用宿主 locale，保留消费方 bundle。
    package init(_ title: LocalizedStringResource, tone: EStatusTone = .neutral, systemImage: String? = nil) {
        self.systemImage = systemImage ?? tone.symbolName
        self.title = .localized(title)
        self.tone = tone
    }

    /// 已解析文案、用户原文或外部短消息不再作为本地化 key。
    package init(verbatim title: String, tone: EStatusTone = .neutral, systemImage: String? = nil) {
        self.systemImage = systemImage ?? tone.symbolName
        self.title = .verbatim(title)
        self.tone = tone
    }

    package func announcement(locale: Locale) -> String { title.resolve(locale: locale) }
}

/// 一个宿主持有一个实例，挂载 .eToast(toast) 后调用 show。提示不承载业务操作。
@MainActor @Observable
public final class EToastCenter {
    package private(set) var message: EToastMessage?

    /// 在页面或窗口根部使用 @State 持有。
    public init() {}

    /// 按宿主语言解析文案。systemImage 只替换状态图标，使用 SF Symbols 名称。
    public func show(_ title: LocalizedStringResource, tone: EStatusTone = .neutral, systemImage: String? = nil) {
        message = EToastMessage(title, tone: tone, systemImage: systemImage)
    }

    /// 已解析的原文不参与本地化查找。
    public func show(verbatim title: String, tone: EStatusTone = .neutral, systemImage: String? = nil) {
        message = EToastMessage(verbatim: title, tone: tone, systemImage: systemImage)
    }

    /// 清除当前提示，不影响页面任务。
    public func dismiss() { message = nil }

    package func expire(id: UUID, after delay: Duration = .seconds(2)) async {
        do { try await Task.sleep(for: delay) } catch { return }
        if !Task.isCancelled, message?.id == id { dismiss() }
    }
}

package struct EToastPresentation: ViewModifier {
    let center: EToastCenter
    let message: EToastMessage
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @Environment(\.locale) private var locale
    @AccessibilityFocusState private var reading: Bool
    @FocusState private var focused: Bool
    @State private var hovering = false

    package init(_ center: EToastCenter, message: EToastMessage) {
        self.center = center
        self.message = message
    }

    package func body(content: Content) -> some View {
        let paused = voiceOver || reading || focused || hovering
        content
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("toast")
            .accessibilityAction(.escape, center.dismiss)
            .accessibilityFocused($reading)
            #if os(macOS)
            .focusable()
            .focused($focused)
            .onKeyPress(keys: [.escape, .return, .space]) { _ in
                center.dismiss()
                return .handled
            }
            .onHover { hovering = $0 }
            #else
            .allowsHitTesting(voiceOver)
            #endif
            .onChange(of: message.id, initial: true) { _, _ in
                if voiceOver { AccessibilityNotification.Announcement(message.announcement(locale: locale)).post() }
            }
            .task(id: paused ? nil : message.id) {
                guard !paused else { return }
                await center.expire(id: message.id)
            }
            .eTransition(.softMove)
    }
}
