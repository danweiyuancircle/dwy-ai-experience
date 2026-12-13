#if os(macOS)
import SwiftUI
import EMacUI

struct LoadingExample: View {
    @Environment(\.eControlTheme) private var theme
    @State private var local = false
    @State private var window = false
    @State private var progress = 0.42
    @State private var playing = false
    private let bundle: Bundle

    init(bundle: Bundle = .main) { self.bundle = bundle }

    var body: some View {
        VStack(alignment: .leading, spacing: theme.spacing.section) {
            HStack {
                ELoading(Text("Reading files", bundle: bundle))
                Spacer()
                EButton(action: { local = true }) { Text("Load section", bundle: bundle) }
                    .disabled(local)
            }
            VStack(spacing: theme.spacing.group) {
                row("doc.text", "Notes.md", "12 KB")
                row("photo", "Cover.png", "1.8 MB")
                row("doc.richtext", "Guide.pdf", "640 KB")
            }
            .padding(theme.spacing.cardInset)
            .background(theme.colors.surface)
            .eLoading(local, title: Text("Loading", bundle: bundle)) { local = false }
            .clipShape(RoundedRectangle(cornerRadius: theme.cardRadius))
            .task(id: local) {
                guard local else { return }
                do { try await Task.sleep(for: .seconds(5)) } catch { return }
                local = false
            }
            HStack(spacing: theme.spacing.group) {
                ETaskProgress(Text("Transferring", bundle: bundle), fraction: EProgressFraction(progress)) { EmptyView() }
                EButton(action: {
                    if progress == 1 { progress = 0 }
                    playing.toggle()
                }) {
                    Text(playing ? "Pause demo" : "Play demo", bundle: bundle)
                }
            }
            .task(id: playing) {
                guard playing else { return }
                while progress < 1 {
                    do { try await Task.sleep(for: .milliseconds(100)) } catch { return }
                    progress = min(1, progress + 0.02)
                }
                playing = false
            }
            Divider()
            HStack {
                Text("Window loading", bundle: bundle).font(theme.typography.body)
                Spacer()
                EButton(emphasis: .primary, action: { window = true }) {
                    Text("Run 5-second task", bundle: bundle)
                }
            }
        }
        .eLoading(window, title: Text("Reading files", bundle: bundle), scope: .window) { window = false }
        .task(id: window) {
            guard window else { return }
            do { try await Task.sleep(for: .seconds(5)) } catch { return }
            window = false
        }
    }

    private func row(_ icon: String, _ name: String, _ size: String) -> some View {
        HStack(spacing: theme.spacing.controlGroup) {
            Image(systemName: icon).foregroundStyle(.secondary).frame(width: 16)
            Text(verbatim: name)
            Spacer()
            Text(verbatim: size).font(theme.typography.secondary).foregroundStyle(.secondary)
        }
    }
}
#endif
