#if os(macOS)
import AppKit
import UniformTypeIdentifiers

/// 系统剪贴板写入。先清空再写，避免上一次的富文本或文件类型残留后被粘贴方优先读取。
public enum EPasteboard {
    @MainActor
    public static func copy(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }
}

/// 文件选择器仅收集 URL；隐式 security scope 的所有权和书签生命周期仍由调用方管理。
@MainActor
public enum EFileDialog {
    enum Selection { case files, directories }

    /// 单选目录，取消返回 nil；选择后调用方接管系统隐式授权。
    public static func chooseDirectory(title: String? = nil, directory: URL? = nil,
                                       message: String? = nil, prompt: String? = nil) -> URL? {
        choose(selection: .directories, title: title, directory: directory, message: message, prompt: prompt)
    }

    /// 单选文件并保留类型限制；空类型数组使用系统默认的任意文件选择。
    public static func chooseFile(title: String? = nil, directory: URL? = nil, message: String? = nil,
                                  prompt: String? = nil, allowedContentTypes: [UTType] = []) -> URL? {
        choose(selection: .files, title: title, directory: directory, message: message, prompt: prompt,
               allowedContentTypes: allowedContentTypes)
    }

    private static func choose(selection: Selection, title: String?, directory: URL?, message: String?,
                               prompt: String?, allowedContentTypes: [UTType] = []) -> URL? {
        let panel = makePanel(selection: selection, title: title, directory: directory, message: message,
                              prompt: prompt, allowedContentTypes: allowedContentTypes)
        NSApp.activate(ignoringOtherApps: true)
        return result(for: panel.runModal(), panel: panel)
    }

    static func makePanel(selection: Selection, title: String? = nil, directory: URL? = nil,
                          message: String? = nil, prompt: String? = nil,
                          allowedContentTypes: [UTType] = []) -> NSOpenPanel {
        let panel = NSOpenPanel()
        panel.canChooseFiles = selection == .files
        panel.canChooseDirectories = selection == .directories
        panel.allowsMultipleSelection = false
        panel.directoryURL = directory
        if let title { panel.title = title }
        if let message { panel.message = message }
        if let prompt { panel.prompt = prompt }
        if !allowedContentTypes.isEmpty { panel.allowedContentTypes = allowedContentTypes }
        return panel
    }

    static func result(for response: NSApplication.ModalResponse, panel: NSOpenPanel) -> URL? {
        response == .OK ? panel.url : nil
    }
}
#endif
