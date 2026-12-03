#if os(macOS)
import DesignKitMac
import KeyboardShortcuts
import SwiftUI

func workflowText(_ key: LocalizedStringKey) -> Text {
    Text(key, tableName: "Workflow", bundle: .module)
}

/// 一行原生快捷键录入配置。绑定由宿主读取与保存，可保留物理键码、账号及云端写入事务。
@MainActor
public struct BusinessShortcutSetting: Identifiable {
    public let id: String
    fileprivate let title: Text
    fileprivate let systemImage: String
    fileprivate let shortcut: Binding<KeyboardShortcuts.Shortcut?>
    fileprivate let validate: (KeyboardShortcuts.Shortcut) -> KeyboardShortcuts.ValidationResult

    public init(id: String, title: Text, systemImage: String, shortcut: Binding<KeyboardShortcuts.Shortcut?>,
                validate: @escaping (KeyboardShortcuts.Shortcut) -> KeyboardShortcuts.ValidationResult = { _ in .allow }) {
        self.id = id
        self.title = title
        self.systemImage = systemImage
        self.shortcut = shortcut
        self.validate = validate
    }
}

/// 按业务使用场景定义分组。组及组内动作须分别使用稳定且唯一的标识。
public struct BusinessShortcutGroup: Identifiable {
    public let id: String
    fileprivate let title: Text
    fileprivate let settings: [BusinessShortcutSetting]

    public init(id: String, title: Text, settings: [BusinessShortcutSetting]) {
        self.id = id
        self.title = title
        self.settings = settings
    }
}

/// 快捷键设置页内容，标题和滚动由设置面板负责。录入器统一处理聚焦、取消、清除及系统冲突。
public struct BusinessShortcutsView: View {
    private enum Source {
        case store(BusinessShortcutStore)
        case groups([BusinessShortcutGroup], () -> Void)
    }

    private let source: Source
    private let resetTitle: Text
    @Environment(\.eControlTheme) private var theme
    @Environment(\.locale) private var locale
    @State private var error: String?
    @State private var confirmingReset = false

    /// 新项目可使用内建存储，动作注册由 store 的全局适配器负责。
    public init(store: BusinessShortcutStore) {
        self.source = .store(store)
        self.resetTitle = workflowText("shortcuts.resetAll")
    }

    /// 项目有既有存储或执行路由时传入绑定，清空会写入 nil；恢复默认由宿主作为一次操作提交。
    public init(groups: [BusinessShortcutGroup], resetTitle: Text? = nil, resetAll: @escaping () -> Void) {
        self.source = .groups(groups, resetAll)
        self.resetTitle = resetTitle ?? workflowText("shortcuts.resetAll")
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: theme.spacing.section) {
            switch source {
            case .store(let store):
                if store.actions.isEmpty { emptyState }
                ForEach([BusinessShortcutAction.Scope.application, .global], id: \.self) { scope in
                    let actions = store.actions.filter { $0.scope == scope }
                    if !actions.isEmpty {
                        group(title: workflowText(scope == .global ? "shortcuts.global" : "shortcuts.application")) {
                            ForEach(actions) { action in
                                storedRow(for: action, in: store)
                            }
                        }
                    }
                }
                if let issue = error ?? store.loadError.map(message(for:)) {
                    EStatusBadge(Text(verbatim: issue), tone: .failure)
                        .accessibilityAddTraits(.updatesFrequently)
                }
                if !store.actions.isEmpty || store.loadError != nil { resetRow }
            case .groups(let groups, _):
                let visible = groups.filter { !$0.settings.isEmpty }
                if visible.isEmpty { emptyState }
                ForEach(visible) { section in
                    group(title: section.title) {
                        ForEach(section.settings) { setting in row(setting) }
                    }
                }
                if !visible.isEmpty { resetRow }
            }
        }
        .confirmationDialog(workflowText("shortcuts.resetTitle"), isPresented: $confirmingReset) {
            Button(role: .destructive) {
                switch source {
                case .store(let store): update { try store.resetAll() }
                case .groups(_, let resetAll): resetAll()
                }
            } label: { resetTitle }
            Button(role: .cancel) {} label: { workflowText("common.cancel") }
        }
    }

    private var emptyState: some View {
        EContentState(.empty, title: workflowText("shortcuts.empty"), systemImage: "keyboard") { EmptyView() }
    }

    private var resetRow: some View {
        BusinessSettingsGroup {
            BusinessNavRow(systemImage: "arrow.counterclockwise", title: resetTitle) { confirmingReset = true }
        }
    }

    private func group<Rows: View>(title: Text, @ViewBuilder rows: () -> Rows) -> some View {
        VStack(alignment: .leading, spacing: theme.spacing.controlGroup) {
            title.font(theme.typography.secondary.weight(.semibold))
                .foregroundStyle(theme.colors.secondaryText)
                .accessibilityAddTraits(.isHeader)
            BusinessSettingsGroup(content: rows)
        }
    }

    private func row(_ setting: BusinessShortcutSetting) -> some View {
        BusinessMenuRow(systemImage: setting.systemImage, title: setting.title) {
            KeyboardShortcuts.Recorder(shortcut: setting.shortcut)
                .shortcutValidation(setting.validate)
                .fixedSize()
                .accessibilityLabel(setting.title)
        }
    }

    private func storedRow(for action: BusinessShortcutAction, in store: BusinessShortcutStore) -> some View {
        let saved = store.shortcut(for: action.id)
        let native = saved?.nativeShortcut
        let binding = Binding<KeyboardShortcuts.Shortcut?>(
            get: { native },
            set: { value in
                let shortcut = value.flatMap(BusinessShortcut.init(recording:))
                guard value == nil || shortcut != nil else { return }
                update { try store.assign(shortcut, to: action.id) }
            }
        )
        let unavailable = action.scope == .global && !store.canRegisterGlobalShortcuts
        return VStack(alignment: .leading, spacing: theme.spacing.inline) {
            row(BusinessShortcutSetting(id: action.id, title: Text(verbatim: action.title), systemImage: action.systemImage,
                                        shortcut: binding) { candidate in
                guard let shortcut = BusinessShortcut(recording: candidate) else {
                    return .disallow(reason: localized("shortcuts.unsupported"))
                }
                do throws(BusinessShortcutError) {
                    try store.validateRecording(shortcut, for: action.id)
                    return .allow
                } catch {
                    return .disallow(reason: message(for: error))
                }
            })
            if let saved, native == nil {
                // 当前输入源可能没有旧映射对应的物理键。仍显示原值，并允许更换或明确清除。
                Text(verbatim: saved.keyCap)
                Button { update { try store.assign(nil, to: action.id) } } label: { workflowText("shortcuts.clear") }
            }
            if unavailable {
                workflowText("shortcuts.globalUnavailable").font(theme.typography.secondary)
            }
        }
        .disabled(unavailable || store.loadError != nil)
        .contextMenu {
            Button { update { try store.reset(action.id) } } label: { workflowText("shortcuts.reset") }
        }
    }

    private func update(_ operation: () throws -> Void) {
        do {
            try operation()
            error = nil
        } catch let failure as BusinessShortcutError {
            error = message(for: failure)
        } catch {
            self.error = localized("shortcuts.registrationFailed")
        }
    }

    private func localized(_ value: String.LocalizationValue) -> String {
        String(localized: value, table: "Workflow", bundle: .module, locale: locale)
    }

    private func message(for error: BusinessShortcutError) -> String {
        switch error {
        case .invalidConfiguration, .unknownAction: localized("shortcuts.configurationFailed")
        case .unreadableSettings: localized("shortcuts.unreadable")
        case .reservedShortcut: localized("shortcuts.reserved")
        case .conflict(let title): localized("shortcuts.conflict \(title)")
        case .globalRegistrationUnavailable: localized("shortcuts.globalUnavailable")
        }
    }
}
#endif
