#if os(macOS)
import SwiftUI

/// 原生动作菜单。选项传 Label 时保留其图标，纯 Text 不补图标；原生角色、分组与子菜单语义不变。
public struct EMenu<Label: View, Content: View>: View {
    private enum Trigger {
        case custom(Label)
        case systemImage(title: Text, name: String)
    }

    @Environment(\.eControlPlacement) private var placement
    @Environment(\.eControlTheme) private var theme
    private let trigger: Trigger
    private let content: Content
    private let primaryAction: (() -> Void)?

    /// 自定义触发标签支持图标与图片；仅图标时调用方须提供 accessibilityLabel。
    public init(@ViewBuilder content: () -> Content, @ViewBuilder label: () -> Label) {
        self.init(trigger: .custom(label()), content: content(), primaryAction: nil)
    }

    /// 主区执行 primaryAction，菜单指示器保留系统展开行为。
    public init(@ViewBuilder content: () -> Content, @ViewBuilder label: () -> Label,
                primaryAction: @escaping () -> Void) {
        self.init(trigger: .custom(label()), content: content(), primaryAction: primaryAction)
    }

    private init(trigger: Trigger, content: Content, primaryAction: (() -> Void)?) {
        self.trigger = trigger
        self.content = content
        self.primaryAction = primaryAction
    }

    /// title 由应用本地化；菜单项及其状态仍交给系统渲染。
    public init(_ title: LocalizedStringResource, @ViewBuilder content: () -> Content) where Label == Text {
        self.init(content: content) { Text(title) }
    }

    /// 纯图标菜单保留菜单项、下拉提示、VoiceOver 名称和键鼠提示。
    public init(_ title: LocalizedStringResource, systemImage: String,
                @ViewBuilder content: () -> Content) where Label == SwiftUI.Label<Text, EImage> {
        self.init(Text(title), systemImage: systemImage, content: content)
    }

    /// 有主动作时系统分开处理主区点击与菜单展开。
    public init(_ title: LocalizedStringResource, systemImage: String,
                primaryAction: @escaping () -> Void,
                @ViewBuilder content: () -> Content) where Label == SwiftUI.Label<Text, EImage> {
        self.init(Text(title), systemImage: systemImage, primaryAction: primaryAction, content: content)
    }

    /// 接收已本地化的标签。省略 primaryAction 时，整个触发器打开菜单。
    public init(_ title: Text, systemImage: String, primaryAction: (() -> Void)? = nil,
                @ViewBuilder content: () -> Content) where Label == SwiftUI.Label<Text, EImage> {
        self.init(trigger: .systemImage(title: title, name: systemImage), content: content(),
                  primaryAction: primaryAction)
    }

    public var body: some View {
        // 拆分菜单保留原生展开箭头和独立的主操作命中区。
        if primaryAction != nil {
            menu.menuStyle(.button).tint(nil).fixedSize()
        } else if case .systemImage = trigger {
            let side = placement == .content ? theme.iconSide : theme.chromeIconSide
            menu.menuStyle(.button)
                .menuIndicator(.hidden)
                .modifier(EButtonChrome(emphasis: .secondary, iconOnly: true))
                .frame(width: side, height: side)
        } else if placement == .content, case let .custom(label) = trigger {
            // 自定义按钮样式不会绘制系统箭头。把提示和标题放进同一个原生菜单命中区。
            Menu { content } label: {
                HStack(spacing: theme.spacing.controlGroup) {
                    label
                    EImage(systemName: "chevron-down").accessibilityHidden(true)
                }
            }
            .labelStyle(.titleAndIcon)
            .menuStyle(.button)
            .menuIndicator(.hidden)
            .modifier(EButtonChrome(emphasis: .secondary))
        } else {
            menu.menuIndicator(.visible)
        }
    }

    @ViewBuilder private var menu: some View {
        // macOS 27 默认减少符号图标；在原生 Menu 上明确保留调用方提供的图文标签。
        switch trigger {
        case let .systemImage(title, name):
            nativeMenu {
                if primaryAction == nil {
                    EImage(systemName: name).frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    SwiftUI.Label { title } icon: { EImage(systemName: name) }.labelStyle(.iconOnly)
                }
            }
            .labelStyle(.titleAndIcon)
            .accessibilityLabel(title)
            .help(title)
        case let .custom(label):
            nativeMenu { label }
                .labelStyle(.titleAndIcon)
        }
    }

    @ViewBuilder private func nativeMenu<Trigger: View>(@ViewBuilder label: () -> Trigger) -> some View {
        if let primaryAction {
            Menu(content: { content }, label: label, primaryAction: primaryAction)
        } else {
            Menu(content: { content }, label: label)
        }
    }
}

/// 单选的原生呈现方式，共用强类型选择绑定。
public enum EPickerPresentation: Sendable {
    case menu
    case segmented
    case inline
    case radioGroup
}

/// 原生单选控件。每个选项的 tag 类型须与 Selection 一致；选择与保存由业务负责。
public struct EPicker<Selection: Hashable, Content: View>: View {
    private let title: Text
    @Binding private var selection: Selection
    @Environment(\.eControlTheme) private var theme
    @Environment(\.eControlPlacement) private var placement
    private let presentation: EPickerPresentation
    private let selectedLabel: ((Selection) -> Text)?
    private let maxLabelWidth: CGFloat?
    private let content: Content

    /// 菜单选项可用 Label 提供图标或 Text 只显示文字；保留 ForEach、禁用与强类型 tag 语义。
    public init(
        _ title: LocalizedStringResource,
        selection: Binding<Selection>,
        presentation: EPickerPresentation = .menu,
        @ViewBuilder content: () -> Content
    ) {
        self.init(Text(title), selection: selection, presentation: presentation, content: content)
    }

    /// 原文或调用方 Text 标签；选项必须使用与 Selection 一致的稳定 tag。
    public init(_ title: Text, selection: Binding<Selection>, presentation: EPickerPresentation = .menu,
                @ViewBuilder content: () -> Content) {
        self.title = title
        self._selection = selection
        self.presentation = presentation
        self.selectedLabel = nil
        self.maxLabelWidth = nil
        self.content = content()
    }

    /// 菜单收起时只测量选中值。maxLabelWidth 限制标签宽度，不影响系统菜单里的完整选项。
    public init(_ title: Text, selection: Binding<Selection>,
                selectedLabel: @escaping (Selection) -> Text, maxLabelWidth: CGFloat? = nil,
                @ViewBuilder content: () -> Content) {
        self.title = title
        self._selection = selection
        self.presentation = .menu
        self.selectedLabel = selectedLabel
        self.maxLabelWidth = maxLabelWidth
        self.content = content()
    }

    public var body: some View {
        // 只统一内容区菜单的布局占位，原生底板及分段、单选样式交给系统。
        let menuHeight = placement == .content ? theme.actionHeight : nil
        let picker = Picker(selection: $selection) { content } label: { title.foregroundStyle(theme.colors.text) }
        if let selectedLabel {
            let value = selectedLabel(selection)
            Menu {
                picker.pickerStyle(.inline).labelsHidden()
            } label: {
                value.lineLimit(1).frame(maxWidth: maxLabelWidth)
            }
            .menuIndicator(.visible)
            .labelStyle(.titleAndIcon)
            .fixedSize(horizontal: true, vertical: false)
            .accessibilityLabel(title)
            .accessibilityValue(value)
            .frame(minHeight: menuHeight)
        } else {
            switch presentation {
            case .menu: picker.pickerStyle(.menu).labelStyle(.titleAndIcon).frame(minHeight: menuHeight)
            case .segmented: picker.pickerStyle(.segmented)
            case .inline: picker.pickerStyle(.inline)
            case .radioGroup: picker.pickerStyle(.radioGroup)
            }
        }
    }
}

/// 布尔选择使用原生 Toggle，绑定只负责传递状态，提交由宿主管理。
public struct EToggle<Label: View>: View {
    @Environment(\.eControlTheme) private var theme
    @Binding private var isOn: Bool
    private let label: Label
    /// 默认开关。桌面勾选项显式选择 checkbox。
    public enum Style { case `switch`, checkbox }
    private let style: Style

    /// 自定义标签仍需有可访问名称。
    public init(isOn: Binding<Bool>, style: Style = .switch, @ViewBuilder label: () -> Label) {
        _isOn = isOn
        self.label = label()
        self.style = style
    }

    /// 本地化标题直接用作辅助功能名称。
    public init(_ title: LocalizedStringResource, isOn: Binding<Bool>, style: Style = .switch) where Label == Text {
        self.init(Text(title), isOn: isOn, style: style)
    }

    /// 使用已经解析的标题。
    public init(_ title: Text, isOn: Binding<Bool>, style: Style = .switch) where Label == Text {
        self.init(isOn: isOn, style: style) { title }
    }

    public var body: some View {
        let toggle = Toggle(isOn: $isOn) { label.foregroundStyle(theme.colors.text) }
        switch style {
        case .switch: toggle.toggleStyle(.switch)
        case .checkbox: toggle.toggleStyle(.checkbox)
        }
    }
}
#endif
