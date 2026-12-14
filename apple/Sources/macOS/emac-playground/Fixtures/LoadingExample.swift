#if os(macOS)
import SwiftUI
import EMacUI

struct LoadingExample: View {
    @Environment(\.eControlTheme) private var theme
    @State private var local = false
    @State private var window = false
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
