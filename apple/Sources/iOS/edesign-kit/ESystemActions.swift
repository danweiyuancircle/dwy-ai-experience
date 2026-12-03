#if os(iOS)
import UIKit
import DesignCore
import SwiftUI

/// 延迟生成的分享文件。在平台库里转出，应用只需 import DesignKitIOS。
public typealias ESharedFile = DesignCore.ESharedFile

/// 系统剪贴板写入。整体替换内容，与 Mac 的先清空再写语义一致。
public enum EPasteboard {
    @MainActor
    public static func copy(_ text: String) {
        UIPasteboard.general.string = text
    }
}

/// 复制按钮：写入剪贴板后原位显示对勾，并向 VoiceOver 播报确认文案。
/// 复制成功时触发系统成功触感。确认状态由组件自身计时复位，不依赖页面的轻提示；需要全局提示时用 EPasteboard 自行组合。
public struct ECopyAction: View {
    @Environment(\.locale) private var locale
    @State private var copied = false
    private let value: String
    private let title: LocalizedStringResource
    private let confirmation: LocalizedStringResource

    /// title 是操作名（如“复制 IP”），confirmation 是播报文案（如“已复制”），都由调用方本地化。
    public init(_ value: String, title: LocalizedStringResource, confirmation: LocalizedStringResource) {
        self.value = value
        self.title = title
        self.confirmation = confirmation
    }

    public var body: some View {
        EIconAction(title, systemImage: copied ? "checkmark" : "doc.on.doc") {
            EPasteboard.copy(value)
            copied = true
            var announcement = confirmation
            announcement.locale = locale
            AccessibilityNotification.Announcement(String(localized: announcement)).post()
        }
        .contentTransition(.symbolEffect(.replace))
        .sensoryFeedback(.success, trigger: copied) { _, now in now }
        .task(id: copied) {
            guard copied else { return }
            try? await Task.sleep(for: .seconds(1.5))
            copied = false
        }
    }
}

/// 系统分享菜单。直接使用 ShareLink，隔空投送、邮件和已安装的分享扩展由系统提供。
/// 内容需要延迟生成时传 ESharedFile；“存储到文件”是系统分享面板里的一项，不单独提供。
public struct EShareButton<Item: Transferable>: View {
    @Environment(\.eControlTheme) private var theme
    @Environment(\.eActionGroupExpandsButtons) private var expands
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
            Label { Text(title) } icon: { EIcon(systemName: "square.and.arrow.up") }
                .frame(maxWidth: expands ? .infinity : nil)
                .frame(minHeight: theme.size.actionHeight)
                .font(theme.typography.body)
        }
        .modifier(EActionStyle(emphasis: emphasis, role: nil))
    }
}

public extension EShareButton where Item == URL {
    /// 分享链接或已存在的本地文件；文件须保持可读到分享完成。
    init(_ title: LocalizedStringResource, url: URL, emphasis: EButtonEmphasis = .secondary) {
        self.init(title, item: url, preview: url.isFileURL ? url.lastPathComponent : url.absoluteString, emphasis: emphasis)
    }
}

public extension EShareButton where Item == ESharedFile {
    /// 用户选择分享目标后才生成文件内容。
    init(_ title: LocalizedStringResource, file: ESharedFile, emphasis: EButtonEmphasis = .secondary) {
        self.init(title, item: file, preview: file.fileName, emphasis: emphasis)
    }
}
#endif
