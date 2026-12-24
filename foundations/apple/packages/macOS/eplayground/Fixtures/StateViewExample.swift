#if os(macOS)
import SwiftUI
import EMacKit

/// 独立可复制示例；默认使用应用 bundle，Playground 显式注入其资源 bundle。
struct StateViewExample: View {
    private let bundle: Bundle
    @State private var phase = 0
    @State private var count = 0

    init(bundle: Bundle = .main) {
        self.bundle = bundle
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            EDropdown(resource("Content state"), selection: $phase, options: [
                EDropdownOption(0, Text("Idle", bundle: bundle)),
                EDropdownOption(1, Text("Loading", bundle: bundle)),
                EDropdownOption(2, Text("Empty", bundle: bundle)),
                EDropdownOption(3, Text("Failed", bundle: bundle)),
                EDropdownOption(4, Text("Succeeded", bundle: bundle)),
            ])
            EStateView(currentPhase, title: resource("Explicit content state"), detail: resource("The caller owns the result and retry decision")) {
                EButton(resource("Retry")) { count += 1 }
            }
            Text("Action count: \(count)", bundle: bundle)
        }
    }

    private var currentPhase: EContentState {
        switch phase {
        case 0: .idle
        case 1: .loading
        case 2: .empty
        case 3: .failure
        default: .success
        }
    }

    private func resource(_ value: String.LocalizationValue) -> LocalizedStringResource {
        LocalizedStringResource(value, bundle: .atURL(bundle.bundleURL))
    }
}
#endif
