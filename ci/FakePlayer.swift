// 测试用：一个假装在放歌的播放器。循环播放一段很轻的声音（ci/build.sh 生成的 tone.wav），
//   并告诉系统“正在播放”：歌名 晴天、歌手 周杰伦、时长 269 秒、从第 30 秒开始。刘海从系统的“正在播放”读到这首歌，再去 LRCLIB 查歌词。
import AppKit
import AVFoundation
import MediaPlayer

@main
enum Main {
    static var player: AVAudioPlayer?
    static func main() {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        let wav = URL(fileURLWithPath: CommandLine.arguments[1])
        player = try? AVAudioPlayer(contentsOf: wav)
        player?.numberOfLoops = -1
        player?.volume = 0.05
        player?.play()
        let center = MPRemoteCommandCenter.shared()
        center.playCommand.addTarget { _ in .success }
        center.pauseCommand.addTarget { _ in .success }
        center.togglePlayPauseCommand.addTarget { _ in .success }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = [
            MPMediaItemPropertyTitle: "晴天",
            MPMediaItemPropertyArtist: "周杰伦",
            MPMediaItemPropertyPlaybackDuration: 269.0,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: 30.0,
            MPNowPlayingInfoPropertyPlaybackRate: 1.0,
        ]
        MPNowPlayingInfoCenter.default().playbackState = .playing
        print("FakePlayer 在放：晴天 - 周杰伦，音频 \(player != nil ? "开了" : "没开")")
        app.run()
    }
}
