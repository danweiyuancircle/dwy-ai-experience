#if os(macOS)
import SwiftUI
import EMacKit

struct ApplicationIconExample: View {
    var body: some View {
        EApplicationIcon(bundleIdentifier: "com.apple.Terminal", fallbackSymbol: "terminal")
    }
}
#endif
