#if os(iOS)
import SwiftUI
import EIosKit

/// 展示浏览和编辑两种原生 Sheet。取消或下拉后保留上次已保存的值。
struct SheetExample: View {
    @Environment(\.eControlTheme) private var theme
    private enum Sample: String, Identifiable {
        case browse, edit
        var id: Self { self }
    }

    @State private var presented: Sample?
    @State private var name = "Studio Display"

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            EButton("Browse devices") { presented = .browse }
            EButton("Edit device name") { presented = .edit }
            Text(verbatim: name)
                .foregroundStyle(theme.colors.secondary)
        }
        .eSheet(item: $presented) { sample in
            switch sample {
            case .browse:
                ESheet(title: Text("Nearby devices"), dismissTitle: Text("Close"), detents: [.medium, .large]) {
                    List {
                        Label(name, lucide: "tv")
                        ForEach(["Living room TV", "Bedroom TV", "Meeting room display", "Guest room TV"], id: \.self) { device in
                            Label(device, lucide: "tv")
                        }
                    }
                }
            case .edit:
                NameEditor(name: $name)
            }
        }
    }

    private struct NameEditor: View {
        @Environment(\.dismiss) private var dismiss
        @Binding var name: String
        @State private var draft: String

        init(name: Binding<String>) {
            _name = name
            _draft = State(initialValue: name.wrappedValue)
        }

        var body: some View {
            let editedName = draft.trimmingCharacters(in: .whitespacesAndNewlines)
            ESheet(title: Text("Edit device name"), dismissTitle: Text("Cancel"), actions: {
                Button("Save") {
                    name = editedName
                    dismiss()
                }
                .disabled(editedName.isEmpty || editedName == name)
            }) {
                EForm {
                    ETextField(Text("Device name"), text: $draft)
                }
            }
        }
    }
}
#endif
