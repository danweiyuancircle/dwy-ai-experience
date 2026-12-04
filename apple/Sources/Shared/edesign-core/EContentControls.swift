import SwiftUI

/// 在组内保留原生 Section 行、导航与键盘行为；自定义滚动表单使用 EForm。
public struct EGroupedForm<Content: View>: View {
    private let form: Form<Content>

    public init(@ViewBuilder content: () -> Content) {
        form = Form(content: content)
    }

    public var body: some View {
        form.formStyle(.grouped)
    }
}

/// 用户点击时使用宿主的系统 URL 打开行为。
public struct ELink<Label: View>: View {
    private let link: Link<Label>

    public init(destination: URL, @ViewBuilder label: () -> Label) {
        link = Link(destination: destination, label: label)
    }

    public var body: some View { link }
}

/// 折叠和焦点交给系统，调用方可用绑定接管展开状态。
public struct EDisclosureGroup<Label: View, Content: View>: View {
    private let disclosure: DisclosureGroup<Label, Content>

    public init(@ViewBuilder content: @escaping () -> Content, @ViewBuilder label: () -> Label) {
        disclosure = DisclosureGroup(content: content, label: label)
    }

    public init(
        isExpanded: Binding<Bool>,
        @ViewBuilder content: @escaping () -> Content,
        @ViewBuilder label: () -> Label
    ) {
        disclosure = DisclosureGroup(isExpanded: isExpanded, content: content, label: label)
    }

    public var body: some View { disclosure }
}

/// 标准组件负责自身外观，表单行可继承原生宿主的对齐和分隔样式。
public enum ELabelValuePresentation: Sendable {
    case standard
    case formRow
}
