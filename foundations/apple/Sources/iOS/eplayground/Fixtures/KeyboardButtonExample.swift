#if os(iOS)
import SwiftUI
import EIosKit

/// 键盘按钮只负责把焦点交给已有输入框，不自己持有输入内容。
struct KeyboardButtonExample: View {
    @FocusState private var focused: Bool
    @State private var text = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ETextField(Text("Note"), text: $text)
                .focused($focused)
            EKeyboardButton(Text("Show keyboard"), focus: $focused)
        }
    }
}
#endif
