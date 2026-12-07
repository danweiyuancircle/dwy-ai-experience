#if os(iOS)
import SwiftUI
import EIOSUI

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
            EPopover("Quality", systemImage: "slider.horizontal.3", compactAdaptation: .popover) { dismiss in
                VStack(alignment: .leading) {
                    ForEach(Quality.allCases, id: \.self) { option in
                        EButton(emphasis: .tertiary, action: {
                            quality = option
                            dismiss()
                        }) {
                            HStack {
                                Text(option.rawValue)
                                Spacer()
                                if quality == option {
                                    Image(systemName: "checkmark")
                                        .accessibilityHidden(true)
                                }
                            }
                            .frame(minWidth: 125)
                        }
                        .accessibilityAddTraits(quality == option ? .isSelected : [])
                    }
                }
                .fixedSize(horizontal: true, vertical: false)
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
