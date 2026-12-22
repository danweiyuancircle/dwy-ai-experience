#if os(iOS)
import SwiftUI
import EIosKit

/// 不 trim、截断或校验；校验失败只通过 isInvalid 表达。
struct TextFieldExample: View {
    let isInvalid: Bool
    @State private var name = ""

    init(isInvalid: Bool = false) { self.isInvalid = isInvalid }

    @State private var password = ""
    @State private var query = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ETextField("Password", text: $password, type: .password, isInvalid: isInvalid)
                .textContentType(.newPassword)
            ETextField("Search", text: $query, type: .search)
            ETextField(Text("Name"), text: $name, prompt: Text("Enter a name"), isInvalid: isInvalid)
            Text("Character count: \(name.count)")
        }
    }
}
#endif
