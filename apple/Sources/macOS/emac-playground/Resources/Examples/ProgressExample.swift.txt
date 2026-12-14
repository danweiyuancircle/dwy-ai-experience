#if os(macOS)
import SwiftUI
import EMacUI

/// 独立可复制示例；默认使用应用 bundle，Playground 显式注入其资源 bundle。
struct ProgressExample: View {
    private let bundle: Bundle
    @State private var playing = false
    @State private var blocking = false
    @State private var fraction = 0.4
    @State private var cancelRequested = false
    @State private var cancelled = false

    init(bundle: Bundle = .main) {
        self.bundle = bundle
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if cancelled {
                EStatusBadge(resource("Cancelled"), tone: .neutral)
            } else {
                EProgress(resource("Transferring"), progress: fraction,
                          phase: cancelRequested ? .cancelling : .running,
                          onCancel: {
                              playing = false
                              cancelRequested = true
                          })
            }
            Slider(value: $fraction, in: 0...1)
                .disabled(cancelRequested)
            EButton(action: {
                if fraction == 1 { fraction = 0 }
                playing.toggle()
            }) {
                Text(playing ? "Pause demo" : "Play demo", bundle: bundle)
            }
            .disabled(cancelRequested)
            .task(id: playing) {
                guard playing else { return }
                while fraction < 1 {
                    do { try await Task.sleep(for: .milliseconds(100)) } catch { return }
                    fraction = min(1, fraction + 0.02)
                }
                playing = false
            }
            EButton(resource("Preparing")) { blocking = true }
            if cancelRequested && !cancelled { Text("Cancellation requested; waiting for confirmation", bundle: bundle) }
            EButton(resource("Confirm cancellation")) { cancelled = true }
                .disabled(!cancelRequested || cancelled)
            EProgress(resource("Preparing"))
        }
        .eProgress(blocking, title: Text("Preparing", bundle: bundle), progress: fraction,
                   onCancel: { blocking = false })
    }

    private func resource(_ value: String.LocalizationValue) -> LocalizedStringResource {
        LocalizedStringResource(value, bundle: .atURL(bundle.bundleURL))
    }
}
#endif
