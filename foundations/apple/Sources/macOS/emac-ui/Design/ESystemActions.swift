#if os(macOS)
import AppKit
import ESharedCore
import EDesignCore
import SwiftUI

/// 复制按钮：写入剪贴板后原位显示对勾，并向 VoiceOver 播报确认文案。
/// 确认状态由组件自身计时复位，不依赖页面的轻提示；需要全局提示时用 EPasteboard 自行组合。
public struct ECopyButton: View {
    @Environment(\.locale) private var locale
    @State private var copied = false
    private let value: String
    private let title: LocalizedStringResource
    private let confirmation: LocalizedStringResource
    private let onFailure: (@MainActor () -> Void)?

    /// title 是操作名（如“复制 IP”），confirmation 是播报文案（如“已复制”），都由调用方本地化。
    /// 写入失败时清除确认状态，调用方可通过 onFailure 展示本地化提示。
    public init(_ value: String, title: LocalizedStringResource, confirmation: LocalizedStringResource,
                onFailure: (@MainActor () -> Void)? = nil) {
        self.value = value
        self.title = title
        self.confirmation = confirmation
        self.onFailure = onFailure
    }

    public var body: some View {
        EButton(title, systemImage: copied ? "checkmark" : "doc.on.doc", iconOnly: true) {
            guard EPasteboard.copy(value) else {
                copied = false
                onFailure?()
                return
            }
            copied = true
            var announcement = confirmation
            announcement.locale = locale
            AccessibilityNotification.Announcement(String(localized: announcement)).post()
        }
        .contentTransition(.symbolEffect(.replace))
        .task(id: copied) {
            guard copied else { return }
            try? await Task.sleep(for: .seconds(1.5))
            copied = false
        }
    }
}

/// 系统分享菜单。直接使用 ShareLink，隔空投送、邮件和已安装的分享扩展由系统提供。
/// 内容需要延迟生成时传 ESharedFile；保存到本机用 EMacUI 的 EFileActions。
public struct EShareLink<Item: Transferable>: View {
    @Environment(\.eControlTheme) private var theme
    private let title: LocalizedStringResource
    private let item: Item
    private let preview: SharePreview<Never, Never>
    private let emphasis: EButtonEmphasis

    /// preview 是分享面板里显示的内容名称。
    public init(_ title: LocalizedStringResource, item: Item, preview: String, emphasis: EButtonEmphasis = .secondary) {
        self.title = title
        self.item = item
        self.preview = SharePreview(preview)
        self.emphasis = emphasis
    }

    public var body: some View {
        ShareLink(item: item, preview: preview) {
            Label { Text(title) } icon: { EImage(systemName: "square.and.arrow.up") }
                .font(theme.typography.body)
        }
        .modifier(EButtonChrome(emphasis: emphasis))
        .tint(emphasis == .primary ? theme.accent : nil)
    }
}

public extension EShareLink where Item == URL {
    /// 分享链接或已存在的本地文件；文件须保持可读到分享完成。
    init(_ title: LocalizedStringResource, url: URL, emphasis: EButtonEmphasis = .secondary) {
        self.init(title, item: url, preview: url.isFileURL ? url.lastPathComponent : url.absoluteString, emphasis: emphasis)
    }
}

public extension EShareLink where Item == ESharedFile {
    /// 用户选择分享目标后才生成文件内容。
    init(_ title: LocalizedStringResource, file: ESharedFile, emphasis: EButtonEmphasis = .secondary) {
        self.init(title, item: file, preview: file.fileName, emphasis: emphasis)
    }
}
#endif
