#if os(macOS)
import SwiftUI
import EMacKit

/// 分组只承载局部示例，动画不会影响外层窗口、导航或滚动范围。
struct EPlaygroundMotion: View {
    let options: EPreviewOptions

    var body: some View {
        ESettingsPage {
            EPageHeader(title: Text("Interaction animations", bundle: .module))
            EPreviewArea(options: options) { EMotionExamples() }
        }
    }
}

private struct EMotionExamples: View {
    @Environment(\.eControlTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var order: [TaskItem] = [.review, .release]
    @State private var selected: TaskItem = .review
    @State private var hovered: TaskItem?
    @State private var showsFeedback = false
    @Namespace private var selectionIndicator

    private enum TaskItem: Hashable {
        case review, release

        var name: LocalizedStringKey { self == .review ? "Review notes" : "Prepare release" }
        var detail: LocalizedStringKey { self == .review ? "Read the draft notes." : "Check the release checklist." }
        var symbol: String { self == .review ? "note.text" : "shippingbox" }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: theme.spacing.section) {
            LabeledContent {
                Text(reduceMotion ? LocalizedStringKey("On") : "Off", bundle: .module)
            } label: { Text("Reduce motion", bundle: .module) }
            VStack(alignment: .leading, spacing: theme.spacing.group) {
                HStack {
                    heading("Hover, selection and reorder")
                    Spacer()
                    EButton(action: { order.reverse() }) { Text("Reverse order", bundle: .module) }
                }
                VStack(spacing: theme.spacing.inline) {
                    ForEach(order, id: \.self) { item in
                        Button {
                            selected = item
                        } label: {
                            HStack {
                                Image(systemName: item.symbol)
                                    .foregroundStyle(hovered == item ? theme.colors.text : theme.colors.secondaryText)
                                    .eMotion(.hover, value: hovered == item)
                                    .accessibilityHidden(true)
                                Text(item.name, bundle: .module)
                                Spacer()
                                Image(systemName: "checkmark").hidden()
                                    .overlay {
                                        if selected == item {
                                            Image(systemName: "checkmark")
                                                .foregroundStyle(theme.colors.accent)
                                                .matchedGeometryEffect(id: "selection", in: selectionIndicator, properties: .position)
                                                .transition(.identity)
                                        }
                                    }
                                    .accessibilityHidden(true)
                            }
                            .padding(.horizontal, theme.spacing.group)
                            .padding(.vertical, theme.spacing.fieldLabel)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(selected == item ? .isSelected : [])
                        .onHover { inside in
                            if inside { hovered = item } else if hovered == item { hovered = nil }
                        }
                    }
                }
                .eMotion(.selection, value: selected)
                .eMotion(.reorder, value: order)
            }
            VStack(alignment: .leading, spacing: theme.spacing.group) {
                heading("Page transition")
                VStack(alignment: .leading, spacing: theme.spacing.inline) {
                    Text(selected.name, bundle: .module).font(theme.typography.sectionTitle)
                    Text(selected.detail, bundle: .module)
                        .foregroundStyle(theme.colors.secondaryText)
                        .contentTransition(.opacity)
                        .eMotion(.page, value: selected)
                }
            }
            VStack(alignment: .leading, spacing: theme.spacing.group) {
                heading("Press and feedback")
                Button { showsFeedback.toggle() } label: {
                    Label {
                        Text(showsFeedback ? LocalizedStringKey("Hide feedback") : "Show feedback", bundle: .module)
                    } icon: { Image(systemName: "checkmark.circle") }
                    .padding(.horizontal, theme.spacing.group)
                    .padding(.vertical, theme.spacing.fieldLabel)
                    .background(theme.colors.surface, in: RoundedRectangle(cornerRadius: theme.fieldRadius))
                    .overlay { RoundedRectangle(cornerRadius: theme.fieldRadius).strokeBorder(theme.colors.separator) }
                }
                .scalePress()
                ZStack(alignment: .leading) {
                    if showsFeedback {
                        Label { Text("Feedback preview", bundle: .module) } icon: {
                            Image(systemName: "info.circle").foregroundStyle(theme.colors.accent)
                        }
                        .eTransition(.softMove)
                    }
                }
                .frame(minHeight: theme.fieldHeight, alignment: .leading)
                .eMotion(.feedback, value: showsFeedback)
            }
        }
        .font(theme.typography.body)
        .foregroundStyle(theme.colors.text)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func heading(_ key: LocalizedStringKey) -> some View {
        Text(key, bundle: .module).font(theme.typography.sectionTitle).accessibilityAddTraits(.isHeader)
    }
}
#endif
