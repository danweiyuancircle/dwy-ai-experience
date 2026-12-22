#if os(macOS)
import SwiftUI
import EMacKit

/// 独立可复制示例；默认使用应用 bundle，Playground 显式注入其资源 bundle。
struct ProgressViewExample: View {
    private let bundle: Bundle
    @State private var window = false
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
            Text("Inline waiting", bundle: bundle).font(.headline)
            EProgressView(resource("Reading files"))
            Divider()
            Text("Task progress", bundle: bundle).font(.headline)
            if cancelled {
                EStatusBadge(resource("Cancelled"), tone: .neutral)
            } else {
                EProgressView(resource("Transferring"), progress: fraction,
                          phase: cancelRequested ? .cancelling : .running,
                          onCancel: {
                              playing = false
                              cancelRequested = true
                          })
            }
            Slider(value: $fraction, in: 0...1)
                .disabled(cancelRequested || cancelled)
            EButton(action: {
                if fraction == 1 { fraction = 0 }
                playing.toggle()
            }) {
                Text(playing ? "Pause demo" : "Play demo", bundle: bundle)
            }
            .disabled(cancelRequested || cancelled)
            .task(id: playing) {
                guard playing else { return }
                while fraction < 1 {
                    do { try await Task.sleep(for: .milliseconds(100)) } catch { return }
                    fraction = min(1, fraction + 0.02)
                }
                playing = false
            }
            if cancelRequested && !cancelled {
                Text("Cancellation requested; waiting for confirmation", bundle: bundle)
                EButton(resource("Confirm cancellation")) { cancelled = true }
            }
            Divider()
            Text("Local loading", bundle: bundle).font(.headline)
            HStack {
                Label("Notes.md", systemImage: "doc.text")
                Spacer()
                EButton(resource("Load section")) { blocking = true }
            }
            .padding()
            .eProgressView(blocking, title: Text("Preparing", bundle: bundle)) { blocking = false }
            .task(id: blocking) {
                guard blocking else { return }
                do { try await Task.sleep(for: .seconds(5)) } catch { return }
                blocking = false
            }
            Divider()
            Text("Window loading", bundle: bundle).font(.headline)
            EButton(resource("Run 5-second task")) { window = true }
        }
        .eProgressView(window, title: Text("Reading files", bundle: bundle), scope: .window) { window = false }
        .task(id: window) {
            guard window else { return }
            do { try await Task.sleep(for: .seconds(5)) } catch { return }
            window = false
        }
    }

    private func resource(_ value: String.LocalizationValue) -> LocalizedStringResource {
        LocalizedStringResource(value, bundle: .atURL(bundle.bundleURL))
    }
}
#endif
