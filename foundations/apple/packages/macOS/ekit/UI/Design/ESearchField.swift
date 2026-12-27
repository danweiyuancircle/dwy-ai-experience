#if os(macOS)
import AppKit
import SwiftUI

extension NSTextField {
    // 两种 AppKit 编辑器共用宿主的字号与尺寸档，边框、焦点和按钮由系统绘制。
    func applyEditorStyle(title: String, enabled: Bool, size: SwiftUI.ControlSize, bodySize: CGFloat) {
        isEnabled = enabled
        switch size {
        case .mini: controlSize = .mini
        case .small: controlSize = .small
        case .large, .extraLarge: controlSize = .large
        default: controlSize = .regular
        }
        font = NSFont.systemFont(ofSize: bodySize)
        placeholderString = title
        setAccessibilityLabel(title)
    }
}

/// 页面内的原生搜索框。宿主根据绑定筛选内容，导航栏和侧边栏优先使用 searchable。
public struct ESearchField: View {
    @Environment(\.eControlTheme) private var theme
    @Environment(\.locale) private var locale
    private let title: EEditorTitle
    @Binding private var text: String

    /// 标题同时用于占位文字和辅助功能名称，资源由调用方指定。
    public init(_ title: LocalizedStringResource, text: Binding<String>) {
        self.title = .localized(title)
        _text = text
    }

    /// 动态标题按原文展示。
    public init(verbatim title: String, text: Binding<String>) {
        self.title = .verbatim(title)
        _text = text
    }

    public var body: some View {
        ENativeSearchField(title: title.resolve(locale: locale), text: $text, bodySize: theme.typography.nativeBodySize)
            .frame(minHeight: theme.searchHeight)
            .layoutValue(key: ManagementSearch.self, value: true)
    }
}

private struct ENativeSearchField: NSViewRepresentable {
    let title: String
    @Binding var text: String
    let bodySize: CGFloat

    func makeCoordinator() -> Coordinator { Coordinator(text: $text) }

    func makeNSView(context: Context) -> NSSearchField {
        let field = NSSearchField()
        field.sendsSearchStringImmediately = true
        field.target = context.coordinator
        field.action = #selector(Coordinator.search(_:))
        return field
    }

    func updateNSView(_ field: NSSearchField, context: Context) {
        context.coordinator.text = $text
        field.applyEditorStyle(title: title, enabled: context.environment.isEnabled,
                               size: context.environment.controlSize, bodySize: bodySize)
        // 输入法组词期间回写 stringValue 会中断候选。
        guard !ESuggestionList.isComposing(field.currentEditor() as? NSTextView) else { return }
        if field.stringValue != text { field.stringValue = text }
    }

    @MainActor final class Coordinator: NSObject {
        var text: Binding<String>
        init(text: Binding<String>) { self.text = text }

        @objc func search(_ field: NSSearchField) {
            guard !ESuggestionList.isComposing(field.currentEditor() as? NSTextView) else { return }
            if text.wrappedValue != field.stringValue { text.wrappedValue = field.stringValue }
        }
    }
}
#endif
