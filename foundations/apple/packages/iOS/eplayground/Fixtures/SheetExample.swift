#if os(iOS)
import SwiftUI
import EIosKit

/// 展示浏览和编辑两种原生 Sheet。取消或下拉后保留上次已保存的值。
struct SheetExample: View {
    @Environment(\.eControlTheme) private var theme
    @Environment(\.locale) private var locale
    private enum Sample: String, Identifiable {
        case browse, edit
        var id: Self { self }
    }

    @State private var presented: Sample?
    @State private var name = "Studio Display"

    var body: some View {
        let zh = locale.language.languageCode?.identifier == "zh"
        let editTitle = Text(verbatim: zh ? "编辑设备名称" : "Edit device name")
        VStack(alignment: .leading, spacing: theme.spacing.group) {
            EButton(action: { presented = .browse }) { Text(verbatim: zh ? "浏览设备" : "Browse devices") }
            EButton(action: { presented = .edit }) { editTitle }
            Text(verbatim: name)
                .foregroundStyle(theme.colors.secondary)
        }
        .eSheet(item: $presented) { sample in
            switch sample {
            case .browse:
                ESheet(title: Text(verbatim: zh ? "附近设备" : "Nearby devices"),
                       dismissTitle: Text(verbatim: zh ? "关闭" : "Close"), detents: [.medium, .large]) {
                    List {
                        Label(name, lucide: "tv")
                        ForEach(zh ? ["客厅电视", "卧室电视", "会议室显示器", "客房电视"]
                                   : ["Living room TV", "Bedroom TV", "Meeting room display", "Guest room TV"], id: \.self) { device in
                            Label(device, lucide: "tv")
                        }
                    }
                }
            case .edit:
                NameEditor(name: $name, title: editTitle, zh: zh)
            }
        }
    }

    private struct NameEditor: View {
        @Environment(\.dismiss) private var dismiss
        @Binding var name: String
        @State private var draft: String
        let title: Text
        let zh: Bool

        init(name: Binding<String>, title: Text, zh: Bool) {
            _name = name
            _draft = State(initialValue: name.wrappedValue)
            self.title = title
            self.zh = zh
        }

        var body: some View {
            let editedName = draft.trimmingCharacters(in: .whitespacesAndNewlines)
            let error = editedName.isEmpty ? Text(verbatim: zh ? "请输入设备名称" : "Name is required") : nil
            let field = Text(verbatim: zh ? "设备名称" : "Device name")
            ESheet(title: title, dismissTitle: Text(verbatim: zh ? "取消" : "Cancel"), detents: [.medium, .large], actions: {
                EButton(action: {
                    name = editedName
                    dismiss()
                }) { Text(verbatim: zh ? "保存" : "Save") }
                .disabled(error != nil || editedName == name)
            }) {
                EForm {
                    EField(field, error: error) {
                        EInput(field, text: $draft, isInvalid: error != nil)
                    }
                }
            }
        }
    }
}
#endif
