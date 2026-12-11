#if os(macOS)
import SwiftUI
import EMacUI

struct LoadingSheetExample: View {
    private let bundle: Bundle
    @State private var running = false
    @State private var result: LocalizedStringKey?

    init(bundle: Bundle = .main) {
        self.bundle = bundle
    }

    var body: some View {
        VStack {
            EButton(action: {
                result = nil
                running = true
            }) {
                Text("Run 5-second task", bundle: bundle)
            }
            if let result {
                Text(result, bundle: bundle)
            }
        }
        .eLoadingSheet(isPresented: $running, title: Text("Loading", bundle: bundle)) {
            result = "Cancelled"
            running = false
        }
        .task(id: running) {
            guard running else { return }
            do { try await Task.sleep(for: .seconds(5)) }
            catch { return }
            guard !Task.isCancelled, running else { return }
            result = "Task finished"
            running = false
        }
    }
}
#endif
