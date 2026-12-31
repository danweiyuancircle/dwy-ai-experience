#if os(macOS)
import AppKit
import SwiftUI

/// 单行工具栏的 macOS 文件浏览器。实例切换会取消旧目录请求和正在执行的操作。
@MainActor
public struct EFileBrowser<Extra: View, Status: View>: View {
    private let provider: any EFileBrowserProvider
    private let initialPath: String
    private let shortcuts: [(title: String, path: String)]
    private let options: BrowserOptions
    private let more: (String, [EFileItem]) -> Extra
    private let status: (String, [EFileItem]) -> Status

    /// initialPath 与 shortcuts 使用绝对路径。more 接收当前目录和可见选择，status 位于右下角。
    /// selectionLimit 为正数。onRefresh 接管用户刷新，宿主收到快照后通过 control.reload() 提交。
    /// 自管快捷键时关闭 shortcutsEnabled。contextMenu 每次应生成新菜单项并保持 target 存活。
    /// 非目录型快照可传 flatListTitle，收起目录导航。opensOnSingleClick 只作用于无修饰键的单击。
    public init(provider: any EFileBrowserProvider, initialPath: String = "/",
                shortcuts: [(title: String, path: String)] = [],
                flatListTitle: String? = nil, control: EFileBrowserControl? = nil, selectionLimit: Int? = nil,
                onRefresh: (() -> Void)? = nil, shortcutsEnabled: Bool = true,
                opensOnSingleClick: @escaping (EFileItem) -> Bool = { _ in false },
                contextMenu: @escaping (String, [EFileItem]) -> [NSMenuItem] = { _, _ in [] },
                @ViewBuilder more: @escaping (String, [EFileItem]) -> Extra = { _, _ in EmptyView() },
                @ViewBuilder status: @escaping (String, [EFileItem]) -> Status = { _, _ in EmptyView() }) {
        self.provider = provider
        self.initialPath = initialPath
        self.shortcuts = shortcuts
        options = BrowserOptions(flatTitle: flatListTitle, control: control, limit: selectionLimit, refresh: onRefresh,
                                 shortcutsEnabled: shortcutsEnabled, singleClick: opensOnSingleClick, menu: contextMenu)
        self.more = more
        self.status = status
    }

    public var body: some View {
        BrowserContent(model: BrowserModel(provider: provider, initialPath: initialPath),
                       shortcuts: shortcuts, options: options, more: more, status: status)
            .id(ObjectIdentifier(provider))
    }
}

private struct BrowserOptions {
    let flatTitle: String?
    let control: EFileBrowserControl?
    let limit: Int?
    let refresh: (() -> Void)?
    let shortcutsEnabled: Bool
    let singleClick: (EFileItem) -> Bool
    let menu: (String, [EFileItem]) -> [NSMenuItem]
}

private struct BrowserPrompt {
    let operation: EFileOperation?
    let targets: [EFileItem]
    let request: UUID
    let title: String
}

private struct BrowserContent<Extra: View, Status: View>: View {
    @State var model: BrowserModel
    let shortcuts: [(title: String, path: String)]
    let options: BrowserOptions
    let more: (String, [EFileItem]) -> Extra
    let status: (String, [EFileItem]) -> Status
    @Environment(\.locale) private var locale
    @Environment(\.eControlTheme) private var theme
    @State private var prompt: BrowserPrompt?
    @State private var input = ""
    @State private var details: String?

    private func text(_ key: String.LocalizationValue) -> String { fileBrowserText(key, locale: locale) }
    private var blocked: Bool { model.busy || model.loading }

    var body: some View {
        @Bindable var state = model
        VStack(spacing: 0) {
            toolbar
            Divider()
            FileBrowserTable(items: model.visible, selection: $state.selection, open: open, menu: contextMenu,
                             upload: dropHandler, promise: model.promise, limit: options.limit, singleClick: options.singleClick,
                             locked: { model.availability(.preview, [$0]).locked })
                .id(model.path)
                .overlay {
                    if model.loading && model.items.isEmpty {
                        ProgressView(text("Loading…"))
                    } else if !model.loaded && !model.loading {
                        EButton(action: { model.navigate(model.path) }) { Text(text("Retry")) }
                    } else if model.visible.isEmpty && !model.loading {
                        Text(text(model.items.isEmpty ? "This folder is empty" : "No matches"))
                            .foregroundStyle(theme.colors.secondaryText).allowsHitTesting(false)
                    }
                }
            Divider()
            footer
        }
        .onChange(of: locale, initial: true) { model.locale = locale }
        .onChange(of: options.control?.revision) { model.navigate(model.path) }
        .onChange(of: options.control?.reset) { model.selection.removeAll() }
        .onChange(of: options.control?.prompt) { if !blocked, options.flatTitle == nil { go() } }
        .task { await model.load(model.path) }
        .onDisappear { model.stop(); prompt = nil }
        .eAlert(Text(text("Operation failed")), error: $state.error, dismissTitle: Text(text("OK")))
        .eAlert(Text(text("Info")), error: $details, dismissTitle: Text(text("OK")))
        .eAlert(prompt?.title ?? "", isPresented: Binding(get: { prompt != nil }, set: { if !$0 { prompt = nil } }),
                presenting: prompt) { captured in
            if captured.operation == .delete {
                Button(text("Delete"), role: .destructive) {
                    if captured.request == model.request { model.deleteConfirmed(captured.targets) }
                }
            } else {
                TextField(text(captured.operation == .move || captured.operation == .copy ? "Destination path" :
                                (captured.operation == nil ? "Path" : "File name")), text: $input)
                Button(text("OK")) {
                    guard captured.request == model.request else { return }
                    if let op = captured.operation { model.submit(op, targets: captured.targets, input: input) }
                    else { model.navigate(input) }
                }.keyboardShortcut(.defaultAction)
            }
            Button(text("Cancel"), role: .cancel) {}
        } message: { captured in
            if captured.operation == .delete {
                Text(verbatim: captured.targets.map(model.fullPath).joined(separator: "\n") + "\n\n"
                     + text("This permanently deletes the selected items, including folder contents."))
            } else {
                Text(verbatim: captured.targets.first.map(model.fullPath) ?? model.path)
            }
        }
    }

    private var dropHandler: (([URL]) -> Void)? {
        guard !blocked else { return nil }
        switch model.availability(.upload, []) {
        case .hidden, .disabled: return nil
        default: return model.upload
        }
    }

    private var toolbar: some View {
        @Bindable var state = model
        return HStack(spacing: 6) {
            if let title = options.flatTitle {
                Label(title, lucide: "folder").lineLimit(1).truncationMode(.middle)
            } else {
                EButton(Text(text("Go Up")), iconOnly: true, action: {
                    model.navigate((model.path as NSString).deletingLastPathComponent)
                }) { EIcon("arrow-up") }
                .disabled(model.path == "/")
                crumbs
                EButton(Text(text("Go to Folder…")), iconOnly: true, action: go) { EIcon("folder-input") }
                    .keyboardShortcut(options.shortcutsEnabled ? KeyboardShortcut("g", modifiers: [.command, .shift]) : nil)
            }
            Spacer(minLength: 0)
            ESearchField(verbatim: text("Search this folder"), text: $state.query)
                .frame(minWidth: 100, idealWidth: 200, maxWidth: 220)
            EDropdown(Text(text("Sort")), systemImage: "arrow-up-down") {
                ForEach(BrowserOrder.allCases, id: \.self) { order in
                    EAction(Text(text(order.title)), systemImage: model.order == order ? "check" : nil) {
                        model.order = order
                    }.accessibilityAddTraits(model.order == order ? .isSelected : [])
                }
            }
            EButton(Text(text("Refresh")), iconOnly: true, isBusy: model.loading, action: {
                if let refresh = options.refresh { refresh() } else { model.navigate(model.path) }
            }) { EIcon("refresh-cw") }.keyboardShortcut(options.shortcutsEnabled ? KeyboardShortcut("r") : nil)
            EDropdown(Text(text("More")), systemImage: "ellipsis") {
                if !shortcuts.isEmpty && options.flatTitle == nil {
                    Section(text("Quick Access")) {
                        ForEach(shortcuts, id: \.path) { place in
                            EAction(Text(verbatim: place.title), systemImage: "folder") { model.navigate(place.path) }
                        }
                    }
                }
                if options.flatTitle == nil {
                    EAction(Text(text("Go to Folder…")), systemImage: "folder-input", action: go)
                    EAction(Text(text("Copy Folder Path")), systemImage: "copy") { copyPath(model.path) }
                    Divider()
                }
                ForEach(EFileOperation.allCases, id: \.self) { op in
                    action(op, op.usesSelection ? model.selected : [])
                }
                more(model.path, model.selected)
            }
        }
        .environment(\.eControlPlacement, .contentToolbar)
        .disabled(blocked)
        .padding(.horizontal, 12).padding(.vertical, 8)
    }

    private var crumbs: some View {
        let parts = model.path.split(separator: "/").map(String.init)
        let segments = [text("Root")] + parts
        func parent(_ index: Int) -> String { "/" + parts.prefix(index).joined(separator: "/") }
        let parents = segments.indices.dropLast()
        return HStack(spacing: 5) {
            EIcon("folder").foregroundStyle(theme.accent).accessibilityHidden(true)
            if !parents.isEmpty {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 5) {
                        ForEach(parents, id: \.self) { i in
                            Button(segments[i]) { model.navigate(parent(i)) }.buttonStyle(.plain)
                            EIcon("chevron-right").foregroundStyle(theme.colors.secondaryText).accessibilityHidden(true)
                        }
                    }.fixedSize()
                    EDropdown(Text(text("Parent Folders")), systemImage: "ellipsis") {
                        ForEach(parents, id: \.self) { i in
                            EAction(Text(verbatim: segments[i]), systemImage: "folder") { model.navigate(parent(i)) }
                        }
                    }
                }
            }
            Button(parts.last ?? text("Root")) { copyPath(model.path) }
                .buttonStyle(.plain).fontWeight(.semibold).lineLimit(1).truncationMode(.middle)
                .accessibilityLabel(text("Copy Folder Path")).accessibilityValue(model.path)
                .help(model.path).layoutPriority(1)
        }
    }

    private var footer: some View {
        HStack(spacing: 12) {
            if let progress = model.progress {
                Text(verbatim: model.status ?? "")
                ProgressView(value: progress).frame(maxWidth: 180)
                EButton(Text(text("Cancel Transfer")), iconOnly: true, action: model.cancel) { EIcon("x") }
            } else {
                Text(verbatim: String(format: text("%lld items"), model.visible.count))
                if let status = model.status { Text(verbatim: status).foregroundStyle(theme.colors.secondaryText) }
                if !model.selection.isEmpty {
                    Text(verbatim: String(format: text("%lld selected"), model.selection.count))
                    downloadButton(model.selected)
                }
            }
            Spacer(minLength: 0)
            status(model.path, model.selected)
        }
        .font(.callout).lineLimit(1).controlSize(.small)
        .padding(.horizontal, 12).frame(height: 40)
    }

    @ViewBuilder private func downloadButton(_ targets: [EFileItem]) -> some View {
        let state = model.availability(.download, targets)
        if !state.hidden {
            EButton(emphasis: .primary, action: { invoke(.download, targets) }) {
                Label(text("Download Selected"), lucide: state.locked ? "lock" : "download")
            }
            .disabled(blocked || state.disabled).help(state.reason ?? text("Download Selected"))
        }
    }

    @ViewBuilder private func action(_ op: EFileOperation, _ targets: [EFileItem]) -> some View {
        let state = model.availability(op, targets)
        if !state.hidden {
            EAction(Text(text(op.label.title)), systemImage: op.label.icon, role: op == .delete ? .destructive : nil,
                    lockedHint: state.locked ? state.reason.map { Text(verbatim: $0) } : nil) {
                invoke(op, targets)
            }.disabled(state.disabled).help(state.reason ?? text(op.label.title))
        }
    }

    private func go() {
        input = model.path
        prompt = BrowserPrompt(operation: nil, targets: [], request: model.request, title: text("Go to Folder…"))
    }

    private func open(_ item: EFileItem) {
        guard !blocked else { return }
        if item.isDirectory { model.open(item) }
        else if model.availability(.preview, [item]).hidden {
            if !model.availability(.download, [item]).hidden { invoke(.download, [item]) }
        } else { invoke(.preview, [item]) }
    }

    private func invoke(_ op: EFileOperation, _ targets: [EFileItem]) {
        guard model.authorize(op, targets, resume: { invoke(op, targets) }) else { return }
        switch op {
        case .upload: model.pickUploads()
        case .download: model.pickDownload(targets)
        case .preview: if let item = targets.first { model.open(item) }
        default:
            input = op == .rename ? targets[0].name : targets.first.map(model.fullPath) ?? ""
            let title = op == .delete ? String(format: text("Delete %lld items?"), targets.count) : text(op.label.title)
            prompt = BrowserPrompt(operation: op, targets: targets, request: model.request, title: title)
        }
    }

    private func copyPath(_ value: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(value, forType: .string)
    }

    private func contextMenu(_ targets: [EFileItem]) -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false
        let request = model.request
        func add(_ title: String, _ icon: String, _ action: @escaping @MainActor () -> Void) -> NSMenuItem {
            let item = NSMenuItem(title: title, action: #selector(BrowserMenuTarget.invoke), keyEquivalent: "")
            let target = BrowserMenuTarget { if request == model.request { action() } }
            item.target = target
            item.representedObject = target
            item.image = .lucide(icon)
            menu.addItem(item)
            return item
        }
        if targets.count == 1, let item = targets.first, item.isDirectory {
            _ = add(text("Open"), "folder-open") { open(item) }
        }
        if !blocked {
            for op in EFileOperation.allCases where op.usesSelection == !targets.isEmpty {
                let state = model.availability(op, targets)
                if state.hidden { continue }
                if op == .delete, !menu.items.isEmpty { menu.addItem(.separator()) }
                let entry = add(text(op.label.title), state.locked ? "lock" : op.label.icon) { invoke(op, targets) }
                entry.isEnabled = !state.disabled
                entry.toolTip = state.reason
            }
        }
        if !blocked { for item in options.menu(model.path, targets) { menu.addItem(item) } }
        if options.flatTitle != nil { return menu }
        if !menu.items.isEmpty { menu.addItem(.separator()) }
        let paths = targets.isEmpty ? model.path : targets.map(model.fullPath).joined(separator: "\n")
        _ = add(text("Copy Path"), "copy") { copyPath(paths) }
        if targets.count == 1, let item = targets.first {
            _ = add(text("Info"), "info") {
                details = [paths, text(item.isDirectory ? "Folder" : "File"),
                           item.size.map { ByteCountFormatter.string(fromByteCount: $0, countStyle: .file) },
                           item.modifiedText ?? item.modified?.formatted()].compactMap { $0 }.joined(separator: "\n")
            }
        }
        return menu
    }
}

private extension EFileAvailability {
    var hidden: Bool { if case .hidden = self { true } else { false } }
    var disabled: Bool { if case .disabled = self { true } else { false } }
    var locked: Bool {
        switch self {
        case .locked, .requiresAuthorization: true
        default: false
        }
    }
    var reason: String? {
        switch self {
        case .disabled(let reason), .locked(let reason, _), .requiresAuthorization(let reason, _): reason
        default: nil
        }
    }
}

@MainActor private final class BrowserMenuTarget: NSObject {
    let action: @MainActor () -> Void
    init(_ action: @escaping @MainActor () -> Void) { self.action = action }
    @objc func invoke() { action() }
}
#endif
