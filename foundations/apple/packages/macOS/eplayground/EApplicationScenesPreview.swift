#if os(macOS)
import SwiftUI
import EMacKit

/// 在同一预览环境中比较设备卡、任务行和编辑区域，示例状态只属于当前窗口。
struct EApplicationScenesPreview: View {
    @Environment(\.eControlTheme) private var theme
    @State private var selectedTask = 0
    @State private var draft = ""
    @State private var showsInspector = true

    var body: some View {
        VStack(alignment: .leading, spacing: theme.spacing.section) {
            heading("Devices")
            ECard {
                HStack(spacing: theme.spacing.group) {
                    Label {
                        Text("Online", bundle: .module)
                    } icon: {
                        Image(systemName: "checkmark.circle").foregroundStyle(theme.colors.success)
                    }
                    Label("Studio Mac", systemImage: "desktopcomputer")
                }
            }
            heading("Tasks")
            VStack(spacing: theme.spacing.inline) {
                task("Review notes", index: 0)
                task("Prepare release", index: 1)
            }
            HStack {
                heading("Document")
                Spacer()
                Button { showsInspector.toggle() } label: {
                    Label { Text("Inspector", bundle: .module) } icon: { Image(systemName: "sidebar.right") }
                }
            }
            HStack(alignment: .top, spacing: theme.spacing.group) {
                TextEditor(text: $draft)
                    .accessibilityLabel(Text("Document", bundle: .module))
                    .frame(minHeight: 90)
                if showsInspector {
                    Divider()
                    LabeledContent {
                        Text(verbatim: draft.count.formatted())
                    } label: { Text("Characters", bundle: .module) }
                }
            }
        }
    }

    private func heading(_ key: LocalizedStringKey) -> some View {
        Text(key, bundle: .module).font(theme.typography.sectionTitle).accessibilityAddTraits(.isHeader)
    }

    private func task(_ key: LocalizedStringKey, index: Int) -> some View {
        Button { selectedTask = index } label: {
            EItemRow(isSelected: selectedTask == index) {
                Text(key, bundle: .module)
            }
        }
        .buttonStyle(.plain)
    }
}
#endif
