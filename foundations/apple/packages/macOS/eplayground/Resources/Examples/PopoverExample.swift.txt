#if os(macOS)
import SwiftUI
import EMacKit

@MainActor
struct PopoverExample: View {
    private enum Quality: String, CaseIterable {
        case smooth = "Smooth"
        case hd = "HD"
        case ultra = "Ultra HD"
    }

    var bundle: Bundle = .main
    @State private var quality = Quality.smooth
    @State private var showsDetails = false

    private func resource(_ key: String.LocalizationValue) -> LocalizedStringResource {
        LocalizedStringResource(key, bundle: .atURL(bundle.bundleURL))
    }

    var body: some View {
        HStack {
            EPopover(resource("Quality"), systemImage: "sliders-horizontal") { dismiss in
                ESegmented(resource("Quality"), selection: Binding(get: { quality }, set: {
                    quality = $0
                    dismiss()
                })) {
                    ForEach(Quality.allCases, id: \.self) { option in
                        Text(LocalizedStringKey(option.rawValue), bundle: bundle).tag(option)
                    }
                }
                .labelsHidden()
                .frame(minWidth: 130, alignment: .leading)
                .padding()
            }

            EPopover(isPresented: $showsDetails) { show in
                EButton(resource("Show details"), action: show)
            } content: { _ in
                Text("Current quality: \(bundle.localizedString(forKey: quality.rawValue, value: nil, table: nil))", bundle: bundle)
                    .padding()
            }
        }
    }
}
#endif
