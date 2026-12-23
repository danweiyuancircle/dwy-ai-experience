#if os(macOS)
import SwiftUI
import EMacKit

/// 独立可复制示例；默认使用应用 bundle，Playground 显式注入其资源 bundle。
struct ToastExample: View {
    private let bundle: Bundle
    @State private var toast = EToastCenter()

    init(bundle: Bundle = .main) { self.bundle = bundle }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            EActionGroup {
                EButton(resource("Copied")) { toast.show(resource("Copied")) }
                EButton(resource("Saved")) { toast.show(resource("Saved"), tone: .success) }
            }
            EActionGroup {
                EButton(resource("Low disk space")) { toast.show(resource("Low disk space"), tone: .warning) }
                EButton(resource("Operation failed")) { toast.show(resource("Operation failed"), tone: .error) }
            }
            EActionGroup {
                EButton(resource("Deleted")) { toast.show(resource("Deleted"), tone: .error, systemImage: "trash") }
                EButton(resource("Added to favorites")) { toast.show(resource("Added to favorites"), tone: .success, systemImage: "star.fill") }
            }
        }
        .frame(maxWidth: .infinity, minHeight: 230, alignment: .topLeading)
        .eToast(toast)
    }

    private func resource(_ value: String.LocalizationValue) -> LocalizedStringResource {
        LocalizedStringResource(value, bundle: .atURL(bundle.bundleURL))
    }
}
#endif
