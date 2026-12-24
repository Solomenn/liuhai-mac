// 测试用：一个假装在放歌的播放器。循环播放一段很轻的声音（ci/build.sh 生成的 tone.wav），
//   并告诉系统“正在播放”：歌名 晴天、歌手 周杰伦、时长 269 秒、从第 30 秒开始。刘海从系统的“正在播放”读到这首歌，再去 LRCLIB 查歌词。
//   收到“下一首 / 上一首” → 在 晴天 和 七里香 之间换（封面颜色也换）；收到“播放 / 暂停” → 真的停下或继续。
import AppKit
import AVFoundation
import MediaPlayer

@main
enum Main {
    static var player: AVAudioPlayer?
    static let songs: [(title: String, colors: [NSColor])] = [
        ("晴天", [.systemOrange, .systemPink]),
        ("七里香", [.systemTeal, .systemIndigo]),
    ]
    static var index = 0
    static var playing = true
    static var elapsed = 30.0          // 上次开始放或暂停时，放到第几秒
    static var since = Date()          // 上次开始放或暂停是什么时候

    static func cover(_ colors: [NSColor]) -> NSImage {
        NSImage(size: NSSize(width: 300, height: 300), flipped: false) { rect in
            NSGradient(colors: colors)?.draw(in: rect, angle: 60)
            NSColor.white.withAlphaComponent(0.85).setFill()
            NSBezierPath(ovalIn: rect.insetBy(dx: 90, dy: 90)).fill()
            return true
        }
    }

    static func report() {
        let image = cover(songs[index].colors)
        MPNowPlayingInfoCenter.default().nowPlayingInfo = [
            MPMediaItemPropertyTitle: songs[index].title,
            MPMediaItemPropertyArtist: "周杰伦",
            MPMediaItemPropertyPlaybackDuration: 269.0,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: elapsed,
            MPNowPlayingInfoPropertyPlaybackRate: playing ? 1.0 : 0.0,
            MPMediaItemPropertyArtwork: MPMediaItemArtwork(boundsSize: image.size) { _ in image },
        ]
        MPNowPlayingInfoCenter.default().playbackState = playing ? .playing : .paused
    }

    static func set(playing now: Bool) {
        if playing { elapsed += Date().timeIntervalSince(since) }
        since = Date()
        playing = now
        print(now ? "收到：播放" : "收到：暂停")
        if now { player?.play() } else { player?.pause() }
        report()
    }

    static func change(to i: Int) {
        print("收到：换歌")
        index = (i + songs.count) % songs.count
        elapsed = 30; since = Date(); report()
    }

    static func main() {
        setbuf(stdout, nil)   // 收到什么马上写进文件
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        let wav = URL(fileURLWithPath: CommandLine.arguments[1])
        player = try? AVAudioPlayer(contentsOf: wav)
        player?.numberOfLoops = -1
        player?.volume = 0.05
        player?.play()
        let center = MPRemoteCommandCenter.shared()
        center.playCommand.addTarget { _ in set(playing: true); return .success }
        center.pauseCommand.addTarget { _ in set(playing: false); return .success }
        center.togglePlayPauseCommand.addTarget { _ in set(playing: !playing); return .success }
        center.nextTrackCommand.addTarget { _ in change(to: index + 1); return .success }
        center.previousTrackCommand.addTarget { _ in change(to: index - 1); return .success }
        center.changePlaybackPositionCommand.addTarget { event in
            elapsed = (event as? MPChangePlaybackPositionCommandEvent)?.positionTime ?? elapsed; since = Date()
            print("收到：跳到第 \(Int(elapsed)) 秒"); report(); return .success
        }
        report()
        print("FakePlayer 在放：晴天 - 周杰伦，音频 \(player != nil ? "开了" : "没开")")
        app.run()
    }
}
