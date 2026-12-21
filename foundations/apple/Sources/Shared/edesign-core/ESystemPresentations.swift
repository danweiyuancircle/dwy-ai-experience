import SwiftUI
import UniformTypeIdentifiers

public extension View {
    /// 原生弹出层。显隐状态和内容由调用方持有，边缘和适配沿用平台规则。
    func eSystemPopover<Content: View>(
        isPresented: Binding<Bool>,
        attachmentAnchor: PopoverAttachmentAnchor = .rect(.bounds),
        arrowEdge: Edge? = nil,
        @ViewBuilder content: @escaping () -> Content
    ) -> some View {
        modifier(ESystemPopoverPresenter(isPresented: isPresented, attachmentAnchor: attachmentAnchor,
                                         arrowEdge: arrowEdge, presentedContent: content))
    }

    /// 由平台呈现右键或长按菜单。调用方在菜单中提供操作及其角色。
    func eContextMenu<MenuItems: View>(
        @ViewBuilder menuItems: () -> MenuItems
    ) -> some View {
        contextMenu(menuItems: menuItems)
    }

    /// 由平台呈现右键或长按菜单，同时保留调用方提供的预览。
    func eContextMenu<MenuItems: View, Preview: View>(
        @ViewBuilder menuItems: () -> MenuItems,
        @ViewBuilder preview: () -> Preview
    ) -> some View {
        contextMenu(menuItems: menuItems, preview: preview)
    }

    /// 原生单文件导入。作用域 URL 的存取授权和业务校验归调用方。
    func eFileImporter(
        isPresented: Binding<Bool>,
        allowedContentTypes: [UTType],
        onCompletion: @escaping (Result<URL, Error>) -> Void
    ) -> some View {
        fileImporter(isPresented: isPresented, allowedContentTypes: allowedContentTypes,
                     onCompletion: onCompletion)
    }

    /// 原生文件导入，取消时单独回调，方便调用方释放本次请求持有的上下文。
    func eFileImporter(
        isPresented: Binding<Bool>,
        allowedContentTypes: [UTType],
        allowsMultipleSelection: Bool,
        onCompletion: @escaping (Result<[URL], Error>) -> Void,
        onCancellation: @escaping () -> Void
    ) -> some View {
        fileImporter(isPresented: isPresented, allowedContentTypes: allowedContentTypes,
                     allowsMultipleSelection: allowsMultipleSelection,
                     onCompletion: onCompletion, onCancellation: onCancellation)
    }

    /// 从调用方提供的 FileDocument 导出，由系统管理保存位置和取消。
    func eFileExporter<Document: FileDocument>(
        isPresented: Binding<Bool>,
        document: Document?,
        contentType: UTType,
        defaultFilename: String? = nil,
        onCompletion: @escaping (Result<URL, Error>) -> Void
    ) -> some View {
        fileExporter(isPresented: isPresented, document: document, contentType: contentType,
                     defaultFilename: defaultFilename, onCompletion: onCompletion)
    }

    #if os(iOS)
    /// 全屏呈现以 Identifiable 模型驱动，退出后通知原来的发起页。
    func eFullScreenCover<Item: Identifiable, Content: View>(
        item: Binding<Item?>,
        onDismiss: (() -> Void)? = nil,
        @ViewBuilder content: @escaping (Item) -> Content
    ) -> some View {
        fullScreenCover(item: item, onDismiss: onDismiss, content: content)
    }
    #endif
}

private struct ESystemPopoverPresenter<PresentedContent: View>: ViewModifier {
    let isPresented: Binding<Bool>
    let attachmentAnchor: PopoverAttachmentAnchor
    let arrowEdge: Edge?
    let presentedContent: () -> PresentedContent

    // 让跨包调用只依赖本模块的 Modifier 类型，避免将 SwiftUI 回部署的 opaque 类型泄漏给应用链接器。
    func body(content: Content) -> some View {
        content.popover(isPresented: isPresented, attachmentAnchor: attachmentAnchor,
                        arrowEdge: arrowEdge, content: presentedContent)
    }
}
