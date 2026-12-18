#if os(macOS)
import AppKit
import UniformTypeIdentifiers

/// 系统剪贴板写入。先清空再写，避免上一次的富文本或文件类型残留后被粘贴方优先读取。
public enum EPasteboard {
    /// 返回系统写入结果。只有返回 true 时才能提示复制成功。
    @MainActor
    @discardableResult
    public static func copy(_ text: String, to pasteboard: NSPasteboard = .general) -> Bool {
        pasteboard.clearContents()
        return pasteboard.setString(text, forType: .string)
    }
}

/// 文件选择器仅收集 URL；隐式 security scope 的所有权和书签生命周期仍由调用方管理。
@MainActor
public enum EFileDialog {
    enum Selection { case files, directories, filesAndDirectories }

    /// 单选目录，取消返回 nil；选择后调用方接管系统隐式授权。
    public static func chooseDirectory(title: String? = nil, directory: URL? = nil,
                                       message: String? = nil, prompt: String? = nil) -> URL? {
        choose(selection: .directories, title: title, directory: directory, message: message, prompt: prompt)
            .first
    }

    /// 单选文件并保留类型限制；空类型数组使用系统默认的任意文件选择。
    public static func chooseFile(title: String? = nil, directory: URL? = nil, message: String? = nil,
                                  prompt: String? = nil, allowedContentTypes: [UTType] = []) -> URL? {
        choose(selection: .files, title: title, directory: directory, message: message, prompt: prompt,
               allowedContentTypes: allowedContentTypes)
            .first
    }

    /// 多选文件并保留类型限制，取消返回空数组；选择后调用方接管系统隐式授权。
    public static func chooseFiles(title: String? = nil, directory: URL? = nil, message: String? = nil,
                                   prompt: String? = nil, allowedContentTypes: [UTType] = []) -> [URL] {
        choose(selection: .files, title: title, directory: directory, message: message, prompt: prompt,
               allowedContentTypes: allowedContentTypes, allowsMultipleSelection: true)
    }

    /// 在当前活动应用中异步选择目录。任务取消时关闭面板并返回 nil；调用方接管 URL 授权。
    public static func chooseDirectoryAsync(directory: URL? = nil, message: String? = nil,
                                            showsHiddenFiles: Bool = false) async -> URL? {
        guard !Task.isCancelled else { return nil }
        let panel = makePanel(selection: .directories, directory: directory, message: message,
                              showsHiddenFiles: showsHiddenFiles)
        let response = await withTaskCancellationHandler {
            await panel.begin()
        } onCancel: {
            Task { @MainActor in panel.cancel(nil) }
        }
        guard !Task.isCancelled else { return nil }
        return result(for: response, panel: panel).first
    }

    /// 单选文件或目录。调用方保留路径校验与系统授权；取消返回 nil。
    public static func chooseLocation(message: String? = nil, prompt: String? = nil, showsHiddenFiles: Bool = false,
                                       treatsFilePackagesAsDirectories: Bool = false) -> URL? {
        let panel = makePanel(selection: .filesAndDirectories, message: message, prompt: prompt,
                              showsHiddenFiles: showsHiddenFiles,
                              treatsFilePackagesAsDirectories: treatsFilePackagesAsDirectories)
        return result(for: panel.runModal(), panel: panel).first
    }

    /// 由系统确认保存位置与覆盖，返回 URL 后调用方执行实际写入。取消返回 nil。
    public static func chooseSaveDestination(suggestedName: String, allowedContentTypes: [UTType] = []) -> URL? {
        let panel = makeSavePanel(suggestedName: suggestedName, allowedContentTypes: allowedContentTypes)
        return panel.runModal() == .OK ? panel.url : nil
    }

    /// 在已有窗口内确认保存位置。窗口须由调用方保有，取消返回 nil。
    public static func chooseSaveDestination(suggestedName: String, attachedTo window: NSWindow) async -> URL? {
        let panel = makeSavePanel(suggestedName: suggestedName, allowedContentTypes: [])
        return await panel.beginSheetModal(for: window) == .OK ? panel.url : nil
    }

    private static func choose(selection: Selection, title: String?, directory: URL?, message: String?,
                               prompt: String?, allowedContentTypes: [UTType] = [],
                               allowsMultipleSelection: Bool = false) -> [URL] {
        let panel = makePanel(selection: selection, title: title, directory: directory, message: message,
                              prompt: prompt, allowedContentTypes: allowedContentTypes,
                              allowsMultipleSelection: allowsMultipleSelection)
        NSApp.activate(ignoringOtherApps: true)
        return result(for: panel.runModal(), panel: panel)
    }

    static func makePanel(selection: Selection, title: String? = nil, directory: URL? = nil,
                          message: String? = nil, prompt: String? = nil,
                          allowedContentTypes: [UTType] = [], allowsMultipleSelection: Bool = false,
                          showsHiddenFiles: Bool = false,
                          treatsFilePackagesAsDirectories: Bool = false) -> NSOpenPanel {
        let panel = NSOpenPanel()
        panel.canChooseFiles = selection != .directories
        panel.canChooseDirectories = selection != .files
        panel.allowsMultipleSelection = allowsMultipleSelection
        panel.directoryURL = directory
        panel.showsHiddenFiles = showsHiddenFiles
        panel.treatsFilePackagesAsDirectories = treatsFilePackagesAsDirectories
        if let title { panel.title = title }
        if let message { panel.message = message }
        if let prompt { panel.prompt = prompt }
        if !allowedContentTypes.isEmpty { panel.allowedContentTypes = allowedContentTypes }
        return panel
    }

    static func result(for response: NSApplication.ModalResponse, panel: NSOpenPanel) -> [URL] {
        response == .OK ? panel.urls : []
    }

    static func makeSavePanel(suggestedName: String, allowedContentTypes: [UTType]) -> NSSavePanel {
        let panel = NSSavePanel()
        panel.canCreateDirectories = true
        panel.nameFieldStringValue = suggestedName
        if !allowedContentTypes.isEmpty { panel.allowedContentTypes = allowedContentTypes }
        return panel
    }
}
#endif
