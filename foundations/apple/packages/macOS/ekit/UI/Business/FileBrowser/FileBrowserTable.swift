#if os(macOS)
import AppKit
import SwiftUI
import UniformTypeIdentifiers

@MainActor
struct FileBrowserTable: NSViewRepresentable {
    let items: [EFileItem]
    @Binding var selection: Set<String>
    let open: (EFileItem) -> Void
    let menu: ([EFileItem]) -> NSMenu
    let upload: (([URL]) -> Void)?
    let promise: ([EFileItem]) -> (@MainActor @Sendable (EFileItem, URL) async throws -> Void)?
    var limit: Int?
    var singleClick: (EFileItem) -> Bool = { _ in false }
    var locked: (EFileItem) -> Bool = { _ in false }

    func makeNSView(context: Context) -> NSScrollView {
        let scroll = NSScrollView()
        scroll.drawsBackground = false
        scroll.hasVerticalScroller = true
        scroll.hasHorizontalScroller = true
        scroll.autohidesScrollers = true
        scroll.documentView = Table(self, locale: context.environment.locale)
        return scroll
    }

    func updateNSView(_ view: NSScrollView, context: Context) {
        (view.documentView as? Table)?.update(self, locale: context.environment.locale)
    }

    final class Table: NSTableView, NSTableViewDataSource, NSTableViewDelegate {
        private var browser: FileBrowserTable
        private var language: Locale
        private var updating = false
        private var writers: [Int: NSFilePromiseProvider]?

        init(_ browser: FileBrowserTable, locale: Locale) {
            self.browser = browser
            language = locale
            super.init(frame: .zero)
            style = .inset
            rowHeight = 44
            intercellSpacing = .zero
            backgroundColor = .clear
            allowsMultipleSelection = true
            allowsColumnReordering = false
            columnAutoresizingStyle = .firstColumnOnlyAutoresizingStyle
            for (key, width) in [("Name", 260), ("Size", 112), ("Modified", 160)] {
                let column = NSTableColumn(identifier: .init(key))
                column.minWidth = 80
                column.width = CGFloat(width)
                addTableColumn(column)
            }
            target = self
            action = #selector(singleClickedRow)
            doubleAction = #selector(openClickedRow)
            setDraggingSourceOperationMask(.copy, forLocal: false)
            setDraggingSourceOperationMask([], forLocal: true)
            registerForDraggedTypes([.fileURL])
            dataSource = self
            delegate = self
            reload()
        }

        required init?(coder: NSCoder) { nil }

        func update(_ value: FileBrowserTable, locale: Locale) {
            let changed = browser.items != value.items || language != locale
            browser = value
            language = locale
            if changed {
                reload()
            } else if Set(selectedItems.map(\.id)) != value.selection {
                restoreSelection()
            }
        }

        private func reload() {
            // reloadData 会同步发出选择通知，不能把旧行号对应的新文件回写给 SwiftUI。
            updating = true
            defer { updating = false }
            // 未挂载或不可见时 visibleRect 可能为 .null。只恢复实际滚动容器的视口。
            let origin = enclosingScrollView?.contentView.bounds.origin
            let labels = [
                fileBrowserText("Name", locale: language),
                fileBrowserText("Size", locale: language),
                fileBrowserText("Modified", locale: language)
            ]
            for (column, label) in zip(tableColumns, labels) {
                column.title = label
            }
            reloadData()
            restoreSelection()
            if let origin { scroll(origin) }
        }

        private func restoreSelection() {
            let ids = browser.selection
            let rows = IndexSet(browser.items.indices.filter { ids.contains(browser.items[$0].id) })
            if selectedRowIndexes != rows {
                selectRowIndexes(rows, byExtendingSelection: false)
            }
        }

        private var selectedItems: [EFileItem] {
            selectedRowIndexes.compactMap { browser.items.indices.contains($0) ? browser.items[$0] : nil }
        }

        func tableViewSelectionDidChange(_ notification: Notification) {
            guard !updating else { return }
            let ids = Set(selectedItems.map(\.id))
            if ids != browser.selection { browser.selection = ids }
        }

        func tableView(_ tableView: NSTableView, selectionIndexesForProposedSelection proposed: IndexSet) -> IndexSet {
            guard let limit = browser.limit, proposed.count > limit else { return proposed }
            let kept = selectedRowIndexes.intersection(proposed)
            return kept.union(IndexSet(proposed.subtracting(kept).prefix(max(0, limit - kept.count))))
        }

        @objc private func singleClickedRow() {
            guard browser.items.indices.contains(clickedRow), let event = NSApp.currentEvent,
                  event.type == .leftMouseUp, event.clickCount == 1,
                  event.modifierFlags.intersection([.command, .shift, .control, .option]).isEmpty,
                  browser.singleClick(browser.items[clickedRow]) else { return }
            browser.open(browser.items[clickedRow])
        }

        @objc private func openClickedRow() {
            guard browser.items.indices.contains(clickedRow), !browser.singleClick(browser.items[clickedRow]) else { return }
            browser.open(browser.items[clickedRow])
        }

        override func keyDown(with event: NSEvent) {
            if (event.keyCode == 36 || event.keyCode == 76), numberOfSelectedRows == 1,
               event.modifierFlags.intersection([.command, .control, .option]).isEmpty,
               let item = selectedItems.first {
                browser.open(item)
            } else {
                super.keyDown(with: event)
            }
        }

        override func menu(for event: NSEvent) -> NSMenu? {
            let index = row(at: convert(event.locationInWindow, from: nil))
            guard browser.items.indices.contains(index) else { return browser.menu([]) }
            if !isRowSelected(index) {
                selectRowIndexes(IndexSet(integer: index), byExtendingSelection: false)
            }
            return browser.menu(selectedItems)
        }

        func numberOfRows(in tableView: NSTableView) -> Int { browser.items.count }

        func tableView(_ tableView: NSTableView, viewFor column: NSTableColumn?, row: Int) -> NSView? {
            guard let key = column?.identifier else { return nil }
            let item = browser.items[row]
            let cell = makeView(withIdentifier: key, owner: nil) as? NSTableCellView ?? makeCell(key)
            switch key.rawValue {
            case "Size":
                cell.textField?.stringValue = item.isDirectory ? "—" : item.size.map {
                    $0.formatted(.byteCount(style: .file).locale(language))
                } ?? "—"
            case "Modified":
                cell.textField?.stringValue = item.modifiedText ?? item.modified?.formatted(
                    .dateTime.month(.twoDigits).day(.twoDigits).hour().minute().locale(language)
                ) ?? "—"
            default:
                cell.textField?.stringValue = item.name
                let (icon, color) = item.browserIcon
                cell.imageView?.image = .lucide(browser.locked(item) ? "lock" : icon)
                cell.imageView?.contentTintColor = color
            }
            return cell
        }

        private func makeCell(_ key: NSUserInterfaceItemIdentifier) -> NSTableCellView {
            let cell = NSTableCellView()
            cell.identifier = key
            let label = NSTextField(labelWithString: "")
            label.lineBreakMode = .byTruncatingMiddle
            label.translatesAutoresizingMaskIntoConstraints = false
            cell.addSubview(label)
            cell.textField = label
            if key.rawValue == "Name" {
                let icon = NSImageView()
                icon.translatesAutoresizingMaskIntoConstraints = false
                icon.setAccessibilityElement(false)
                cell.addSubview(icon)
                cell.imageView = icon
                NSLayoutConstraint.activate([
                    icon.leadingAnchor.constraint(equalTo: cell.leadingAnchor, constant: 12),
                    icon.centerYAnchor.constraint(equalTo: cell.centerYAnchor),
                    icon.widthAnchor.constraint(equalToConstant: 16),
                    icon.heightAnchor.constraint(equalToConstant: 16),
                    label.leadingAnchor.constraint(equalTo: icon.trailingAnchor, constant: 10)
                ])
            } else {
                label.textColor = .secondaryLabelColor
                label.leadingAnchor.constraint(equalTo: cell.leadingAnchor, constant: 12).isActive = true
            }
            NSLayoutConstraint.activate([
                label.centerYAnchor.constraint(equalTo: cell.centerYAnchor),
                label.trailingAnchor.constraint(equalTo: cell.trailingAnchor, constant: -8)
            ])
            return cell
        }

        override func mouseDown(with event: NSEvent) {
            // AppKit 按行索取 writer。拒绝授权时不会开始拖动，也不会收到会话结束回调。
            writers = nil
            super.mouseDown(with: event)
        }

        func tableView(_ tableView: NSTableView, pasteboardWriterForRow row: Int) -> NSPasteboardWriting? {
            guard browser.items.indices.contains(row) else { return nil }
            if writers == nil {
                let rows = isRowSelected(row) ? selectedRowIndexes : IndexSet(integer: row)
                let items = rows.map { browser.items[$0] }
                writers = [:]
                guard let write = browser.promise(items) else { return nil }
                for (index, item) in zip(rows, items) {
                    let delegate = FileWriter(item: item, write: write)
                    let provider = NSFilePromiseProvider(fileType: item.browserType.identifier, delegate: delegate)
                    // delegate 是弱引用，Finder 可能在来源窗口关闭后才请求写入。
                    provider.userInfo = delegate
                    writers?[index] = provider
                }
            }
            return writers?[row]
        }

        func tableView(_ tableView: NSTableView, draggingSession session: NSDraggingSession,
                       endedAt screenPoint: NSPoint, operation: NSDragOperation) {
            writers = nil
        }

        func tableView(_ tableView: NSTableView, validateDrop info: NSDraggingInfo,
                       proposedRow row: Int, proposedDropOperation operation: NSTableView.DropOperation) -> NSDragOperation {
            guard browser.upload != nil, info.draggingSource as? NSTableView !== self,
                  info.draggingSourceOperationMask.contains(.copy),
                  info.draggingPasteboard.canReadObject(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true])
            else { return [] }
            setDropRow(-1, dropOperation: .on)
            return .copy
        }

        func tableView(_ tableView: NSTableView, acceptDrop info: NSDraggingInfo,
                       row: Int, dropOperation: NSTableView.DropOperation) -> Bool {
            guard let upload = browser.upload,
                  let urls = info.draggingPasteboard.readObjects(
                    forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]
                  ) as? [URL], !urls.isEmpty else { return false }
            upload(urls)
            return true
        }
    }
}

private extension EFileItem {
    var browserType: UTType {
        if isDirectory { return .folder }
        guard let type = UTType(filenameExtension: (name as NSString).pathExtension),
              type.conforms(to: .data) else { return .data }
        return type
    }

    @MainActor var browserIcon: (String, NSColor) {
        if isDirectory { return ("folder", .controlAccentColor) }
        let type = browserType
        if type.conforms(to: .image) { return ("image", .systemPurple) }
        if type.conforms(to: .movie) { return ("film", .systemPurple) }
        if type.conforms(to: .audio) { return ("music", .secondaryLabelColor) }
        if type.conforms(to: .archive) { return ("file-archive", .secondaryLabelColor) }
        if type.conforms(to: .text) || type == .pdf { return ("file-text", .systemBlue) }
        return ("file", .secondaryLabelColor)
    }
}

private final class FileWriter: NSObject, NSFilePromiseProviderDelegate, Sendable {
    let item: EFileItem
    let write: @MainActor @Sendable (EFileItem, URL) async throws -> Void

    init(item: EFileItem, write: @escaping @MainActor @Sendable (EFileItem, URL) async throws -> Void) {
        self.item = item
        self.write = write
    }

    func filePromiseProvider(_ provider: NSFilePromiseProvider, fileNameForType type: String) -> String {
        item.name
    }

    func filePromiseProvider(_ provider: NSFilePromiseProvider, writePromiseTo url: URL,
                             completionHandler: @escaping (Error?) -> Void) {
        // AppKit 默认在主队列回调。完成闭包只交给这一个主线程任务，成功、失败和取消都回执一次。
        nonisolated(unsafe) let finish = completionHandler
        Task { @MainActor in
            do {
                try await write(item, url)
                finish(nil)
            } catch {
                finish(error)
            }
        }
    }
}
#endif
