#if os(macOS)
import SwiftUI
import EMacKit

/// 草稿与已保存值分离，取消只撤销当前编辑。
struct EditorPageExample: View {
    var bundle: Bundle = .main
    @State private var saved = "Studio Mac"
    @State private var draft = "Studio Mac"

    var body: some View {
        let name = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        EEditorPage(title: Text("Edit name", bundle: bundle), subtitle: Text(verbatim: saved)) {
            EField(resource("Device name"), error: name.isEmpty ? resource("Name is required") : nil) {
                EInput(resource("Device name"), text: $draft)
            }
        } actions: {
            EButton(resource("Cancel")) { draft = saved }
            EButton(resource("Save"), emphasis: .primary) {
                saved = name
                draft = name
            }
            .disabled(name.isEmpty || name == saved)
        }
    }

    private func resource(_ value: String.LocalizationValue) -> LocalizedStringResource {
        LocalizedStringResource(value, bundle: .atURL(bundle.bundleURL))
    }
}
#endif
