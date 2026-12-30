#if os(iOS)
import SwiftUI
import EIosKit

/// EForm 自带滚动，嵌入其他滚动容器时需要给固定高度。
struct FormExample: View {
    let isBusy: Bool
    let isInvalid: Bool
    @Environment(\.locale) private var locale
    @State private var draft = "Studio Display"
    @State private var saved = "Studio Display"

    init(isBusy: Bool = false, isInvalid: Bool = false) {
        self.isBusy = isBusy
        self.isInvalid = isInvalid
    }

    var body: some View {
        let zh = locale.language.languageCode?.identifier == "zh"
        let title = Text(verbatim: zh ? "设备名称" : "Device name")
        let editedName = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        let error = editedName.isEmpty ? Text(verbatim: zh ? "请输入设备名称" : "Name is required")
            : isInvalid ? Text(verbatim: zh ? "名称不可用" : "Name unavailable") : nil
        EForm {
            EField(title, error: error) {
                EInput(title, text: $draft, isInvalid: error != nil)
            }
            EActionGroup {
                EButton(emphasis: .primary, isBusy: isBusy, action: {
                    saved = editedName
                    draft = editedName
                }) { Text(verbatim: zh ? "保存" : "Save") }
                .disabled(error != nil || editedName == saved)
                EButton(role: .cancel, action: { draft = saved }) { Text(verbatim: zh ? "取消" : "Cancel") }
                    .disabled(draft == saved)
            }
            ELabelValue {
                Text(verbatim: zh ? "已保存的名称" : "Saved name")
            } value: {
                Text(verbatim: saved)
            }
        }
        .disabled(isBusy)
        .frame(height: 320)
    }
}
#endif
