#if os(iOS)
import SwiftUI
import EIOSUI

struct VideoPlayerExample: View {
    var body: some View {
        EVideoPlayer(player: nil)
            .frame(height: 160)
    }
}
#endif
