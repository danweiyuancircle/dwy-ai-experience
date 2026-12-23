#if os(macOS)
import SwiftUI
import EMacKit

/// 独立可复制示例；默认使用应用 bundle，Playground 显式注入其资源 bundle。
struct InputViewExample: View {
    private let bundle: Bundle
    @State private var value = "Studio Mac"
    @State private var password = "example"
    @State private var note = "MacBook Air"
    @State private var submits = 0

    init(bundle: Bundle = .main) {
        self.bundle = bundle
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            EField(resource("Plain text")) {
                EInputView(resource("Name"), text: $value)
                    .onSubmit { submits += 1 }
                    .accessibilityIdentifier("playground.designkit.mac.input-view.input")
            }
            EField(resource("Password")) {
                EInputView(resource("Password"), text: $password, type: .password)
                    .textContentType(.newPassword)
            }
            EField(resource("Without clear button")) {
                EInputView(resource("Name"), text: $note, showsClearButton: false)
            }
            Text("Submit count: \(submits)", bundle: bundle)
        }
    }

    private func resource(_ value: String.LocalizationValue) -> LocalizedStringResource {
        LocalizedStringResource(value, bundle: .atURL(bundle.bundleURL))
    }
}
#endif
