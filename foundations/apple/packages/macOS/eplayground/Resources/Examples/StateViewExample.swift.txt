#if os(macOS)
import SwiftUI
import EMacKit

/// 独立可复制示例；默认使用应用 bundle，Playground 显式注入其资源 bundle。
struct StateViewExample: View {
    private let bundle: Bundle
    /// StateViewExample(scene: .empty) 与 .failure 分别显示全页引导与恢复操作。
    enum Scene { case controls, empty, failure }
    private let scene: Scene
    @State private var recovered = false
    @State private var phase = 3
    @State private var count = 0

    init(bundle: Bundle = .main, scene: Scene = .controls) {
        self.bundle = bundle
        self.scene = scene
    }

    var body: some View {
        if scene == .controls {
            controls
        } else if recovered {
            EStateView(.success, title: resource("Example ready")) {
                EButton(resource("Reset example")) { recovered = false }
            }.page()
        } else if scene == .empty {
            EStateView(.empty, title: resource("No devices yet"), detail: resource("Add a device to see it here"), systemImage: "monitor") {
                EButton(resource("Add example device"), emphasis: .primary) { recovered = true }
            }.page()
        } else {
            EStateView(.failure, title: resource("Cannot load materials"), detail: resource("Choose the folder again to continue")) {
                EButton(resource("Choose example folder"), emphasis: .primary) { recovered = true }
            }.page()
        }
    }

    private var controls: some View {
        VStack(alignment: .leading, spacing: 12) {
            EDropdown(resource("Content state"), selection: $phase, options: [
                EDropdownOption(0, Text("Idle", bundle: bundle)),
                EDropdownOption(1, Text("Loading", bundle: bundle)),
                EDropdownOption(2, Text("Empty", bundle: bundle)),
                EDropdownOption(3, Text("Failed", bundle: bundle)),
                EDropdownOption(4, Text("Succeeded", bundle: bundle)),
            ])
            EStateView(currentPhase, title: resource("Explicit content state"), detail: resource("The caller owns the result and retry decision")) {
                if phase == 3 {
                    EButton(resource("Retry"), emphasis: .primary) { count += 1 }
                }
            }
            .page()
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
