#if os(macOS)
import AppKit
import SwiftUI

/// 应用提供稳定且唯一的标识。分类内容仅在选中时构建。
@MainActor
public struct EBusinessSettingsSection: Identifiable {
    public nonisolated let id: String
    public let title: Text
    public let systemImage: String
    fileprivate let content: () -> AnyView

    /// `systemImage` 使用 Lucide SVG 名称，`content` 可包含任何业务视图。
    public init<Content: View>(
        id: String,
        title: Text,
        systemImage: String,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.id = id
        self.title = title
        self.systemImage = systemImage
        self.content = { AnyView(content()) }
    }
}

/// 原生侧栏切换与独立滚动的设置面板。作为 Settings 窗口或原生 sheet 的内容使用。
public struct EBusinessSettingsPanel: View {
    @Environment(\.eControlTheme) private var theme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorScheme) private var scheme
    @Environment(\.colorSchemeContrast) private var contrast
    @State private var selection: String?
    private let title: Text
    private let sections: [EBusinessSettingsSection]
    private let onClose: (() -> Void)?

    /// `onClose` 用于有显式关闭按钮的 sheet。Settings 窗口使用系统标题栏。
    public init(
        title: Text? = nil,
        sections: [EBusinessSettingsSection],
        initialSectionID: String? = nil,
        onClose: (() -> Void)? = nil
    ) {
        self.title = title ?? Text("Settings", tableName: "Settings", bundle: .module)
        self.sections = sections
        self.onClose = onClose
        _selection = State(initialValue: initialSectionID)
    }

    /// 标准设置共用分类顺序和原生 sheet 布局，宿主负责打开和关闭。
    public init(standard: EBusinessStandardSettings, title: Text? = nil, onClose: (() -> Void)? = nil) {
        self.init(title: title, sections: standard.sections, onClose: onClose)
    }

    public var body: some View {
        let section = Self.selectedSection(in: sections, id: selection)
        HStack(spacing: 0) {
            if sections.count > 1 {
                sidebar(selected: section?.id)
                Divider().overlay(theme.colors.separator)
            }
            VStack(spacing: 0) {
                if let onClose {
                    EBusinessSheetHeader(onClose: onClose)
                }
                if let section {
                    ESettingsPage {
                        EPageHeader(title: section.title)
                        section.content()
                    }
                    // 每个分类有自己的滚动与焦点范围。
                    .id(section.id)
                } else {
                    Text("No settings available", tableName: "Settings", bundle: .module)
                        .foregroundStyle(theme.colors.secondaryText)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(theme.colors.background)
        }
        .frame(minWidth: 540, idealWidth: 760, minHeight: 360, idealHeight: 520)
        .onExitCommand(perform: onClose)
    }

    private func sidebar(selected: String?) -> some View {
        VStack(alignment: .leading, spacing: theme.spacing.inline) {
            title
                .font(theme.typography.sectionTitle)
                .foregroundStyle(theme.colors.text)
                .padding(.horizontal, theme.spacing.group * 2)
                .padding(.top, theme.spacing.group)
                .accessibilityAddTraits(.isHeader)
            List(selection: Binding(get: { selected }, set: { selection = $0 })) {
                ForEach(sections) { section in
                    ESidebarItem {
                        Label { section.title } icon: { Image(lucide: section.systemImage) }
                    }
                    .tag(section.id)
                    .accessibilityIdentifier("settings.section.\(section.id)")
                }
            }
            .listStyle(.sidebar)
            .scrollContentBackground(.hidden)
            .contentMargins(.top, 0, for: .scrollContent)
            .accessibilityLabel(title)
        }
        .frame(width: 200)
        .frame(maxHeight: .infinity)
        .background {
            if reduceTransparency {
                theme.colors.background.overlay(theme.colors.sidebarSurface)
            } else {
                ESettingsSidebarMaterial()
                    .overlay {
                        if scheme == .light && contrast == .standard {
                            theme.colors.sidebarSurface.opacity(0.7)
                        }
                    }
            }
        }
    }

    static func selectedSection(in sections: [EBusinessSettingsSection], id: String?) -> EBusinessSettingsSection? {
        sections.first { $0.id == id } ?? sections.first
    }
}

/// macOS 的 SwiftUI sheet 底色不支持透明；用 AppKit 跨窗口采样所属工作区。
private struct ESettingsSidebarMaterial: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .sidebar
        view.blendingMode = .behindWindow
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {}
}

public extension View {
    /// 从当前窗口呈现标准设置。关闭按钮、Esc 和系统关闭共用同一绑定。
    func eBusinessSettingsSheet(isPresented: Binding<Bool>, standard: EBusinessStandardSettings,
                               onDismiss: (() -> Void)? = nil) -> some View {
        eBusinessSettingsSheet(isPresented: isPresented, onDismiss: onDismiss) {
            EBusinessSettingsPanel(standard: standard) { isPresented.wrappedValue = false }
        }
    }

    /// 为需要注入模型、错误提示或嵌套弹窗的设置宿主保留相同的原生弹框与尺寸。
    func eBusinessSettingsSheet<Content: View>(isPresented: Binding<Bool>, onDismiss: (() -> Void)? = nil,
                                              @ViewBuilder content: @escaping () -> Content) -> some View {
        eSheet(isPresented: isPresented, onDismiss: onDismiss) {
            content()
                .frame(minWidth: 540, idealWidth: 760, maxWidth: 760, minHeight: 360, idealHeight: 520, maxHeight: 520)
        }
    }
}
#endif
