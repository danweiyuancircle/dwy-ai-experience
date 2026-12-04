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
    @Environment(\.controlSize) private var controlSize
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
                @ViewBuilder content: () -> Content) where Label == SwiftUI.Label<Text, EIcon> {
        self.init(Text(title), systemImage: systemImage, content: content)
    }

    /// 有主动作时系统分开处理主区点击与菜单展开。
    public init(_ title: LocalizedStringResource, systemImage: String,
                primaryAction: @escaping () -> Void,
                @ViewBuilder content: () -> Content) where Label == SwiftUI.Label<Text, EIcon> {
        self.init(Text(title), systemImage: systemImage, primaryAction: primaryAction, content: content)
    }

    /// 接收已本地化的标签。省略 primaryAction 时，整个触发器打开菜单。
    public init(_ title: Text, systemImage: String, primaryAction: (() -> Void)? = nil,
                @ViewBuilder content: () -> Content) where Label == SwiftUI.Label<Text, EIcon> {
        self.init(trigger: .systemImage(title: title, name: systemImage), content: content(),
                  primaryAction: primaryAction)
    }

    public var body: some View {
        Group {
            if placement == .content {
                let contentMenu = menu.menuStyle(.button)
                if case .systemImage = trigger {
                    // flexible 让原生底板填满统一宽度，外层 frame 单独使用只会统一占位。
                    contentMenu.tint(nil).buttonSizing(.flexible).frame(width: iconMenuWidth)
                } else {
                    contentMenu
                }
            } else {
                menu
            }
        }
        .modifier(EButtonChrome(emphasis: .secondary))
    }

    private var iconMenuWidth: CGFloat {
        switch theme.actionControlSize ?? controlSize {
        case .mini: 48
        case .small: 56
        case .regular: 64
        case .large: 72
        case .extraLarge: 80
        @unknown default: 64
        }
    }

    @ViewBuilder private var menu: some View {
        // macOS 27 默认减少符号图标；在原生 Menu 上明确保留调用方提供的图文标签。
        switch trigger {
        case let .systemImage(title, name):
            nativeMenu {
                SwiftUI.Label { title } icon: { Image(systemName: name) }
                    .labelStyle(.iconOnly)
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
        let picker = Picker(selection: $selection) { content } label: { title }
        if let selectedLabel {
            let value = selectedLabel(selection)
            Menu {
                picker.pickerStyle(.inline).labelsHidden()
            } label: {
                value
            }
            .menuStyle(.button)
            .modifier(EButtonChrome(emphasis: .secondary))
            .labelStyle(.titleAndIcon)
            .frame(maxWidth: maxLabelWidth)
            .fixedSize(horizontal: true, vertical: false)
            .accessibilityLabel(title)
            .accessibilityValue(value)
        } else {
            switch presentation {
            case .menu: picker.pickerStyle(.menu).labelStyle(.titleAndIcon)
            case .segmented: picker.pickerStyle(.segmented)
            case .inline: picker.pickerStyle(.inline)
            case .radioGroup: picker.pickerStyle(.radioGroup)
            }
        }
    }
}

/// Mac 原生开关，显式采用 switch 呈现，防止无标签时变为难辨认的 checkbox。
public struct ESwitch: View {
    private let title: Text
    @Binding private var isOn: Bool

    /// title 保留可访问名称，隐藏可见标题时可在调用处使用 labelsHidden。
    public init(_ title: LocalizedStringResource, isOn: Binding<Bool>) {
        self.init(Text(title), isOn: isOn)
    }

    public init(_ title: Text, isOn: Binding<Bool>) {
        self.title = title
        self._isOn = isOn
    }

    public var body: some View {
        Toggle(isOn: $isOn) { title }.toggleStyle(.switch)
    }
}
/// 桌面复选框；菜单内仍使用原生 Toggle 的菜单勾选语义。
public struct ECheckbox: View {
    private let title: Text
    @Binding private var isOn: Bool

    /// 标题兼作可访问名称，隐藏视觉标签时仍须保留有意义的名称。
    public init(_ title: LocalizedStringResource, isOn: Binding<Bool>) {
        self.init(Text(title), isOn: isOn)
    }

    public init(_ title: Text, isOn: Binding<Bool>) {
        self.title = title
        self._isOn = isOn
    }

    public var body: some View {
        Toggle(isOn: $isOn) { title }.toggleStyle(.checkbox)
    }
}
#endif
