#if os(macOS)
import SwiftUI
import EMacUI

@MainActor
struct PopoverExample: View {
    private enum Quality: String, CaseIterable {
        case smooth = "Smooth"
        case hd = "HD"
        case ultra = "Ultra HD"
    }

    @State private var quality = Quality.smooth
    @State private var showsDetails = false

    var body: some View {
        HStack {
            EPopover("Quality", systemImage: "slider.horizontal.3") { dismiss in
                Picker("Quality", selection: Binding(get: { quality }, set: {
                    quality = $0
                    dismiss()
                })) {
                    ForEach(Quality.allCases, id: \.self) { option in
                        Text(option.rawValue).tag(option)
                    }
                }
                .labelsHidden()
                .pickerStyle(.radioGroup)
                .frame(minWidth: 130, alignment: .leading)
                .padding()
            }

            EPopover(isPresented: $showsDetails) { show in
                EButton("Show details", action: show)
            } content: { dismiss in
                VStack(alignment: .leading) {
                    Text("Current quality: \(quality.rawValue)")
                    EButton("Close", action: dismiss)
                }
                .padding()
            }
        }
    }
}
#endif
