#if os(iOS)
import SwiftUI
import EIosKit

struct LoadingExample: View {
    @State private var loading = false
    @State private var fullScreen = false
    @State private var count = 0

    var body: some View {
        VStack(spacing: 16) {
            ELoading(Text("Loading…"))
                .opacity(loading ? 0 : 1)
                .accessibilityHidden(loading)
            VStack(spacing: 12) {
                EButton("Load this section", emphasis: .primary) { loading = true }
                EButton("Action count: \(count)") { count += 1 }
            }
            .frame(maxWidth: .infinity, minHeight: 172)
            .opacity(loading ? 0 : 1)
            .eLoading(loading, title: Text("Loading…")) { loading = false }
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .task(id: loading) {
                guard loading else { return }
                do { try await Task.sleep(for: .seconds(4)) } catch { return }
                loading = false
            }
            EButton("Full-screen loading") { fullScreen = true }
        }
        .fullScreenCover(isPresented: $fullScreen) {
            NavigationStack {
                List {
                    Label("Travel notes", systemImage: "map")
                    Label("Design references", systemImage: "swatchpalette")
                    Label("Reading list", systemImage: "books.vertical")
                }
                .navigationTitle("Library")
            }
            // 全屏示例的生命周期就是加载周期，取消和计时结束都关闭该页。
            .eLoading(true, title: Text("Loading…")) { fullScreen = false }
            .interactiveDismissDisabled()
            .task {
                do { try await Task.sleep(for: .seconds(5)) } catch { return }
                fullScreen = false
            }
        }
    }
}
#endif
