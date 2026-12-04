#if os(iOS)
import AVKit
import SwiftUI

/// 使用系统播放器控件。播放队列、音频会话和 AVPlayer 生命周期由调用方持有。
public struct EVideoPlayer: View {
    private let player: AVPlayer?

    public init(player: AVPlayer?) {
        self.player = player
    }

    public var body: some View {
        VideoPlayer(player: player)
    }
}
#endif
