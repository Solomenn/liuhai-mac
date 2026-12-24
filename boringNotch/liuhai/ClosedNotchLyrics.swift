//
//  ClosedNotchLyrics.swift
//  LiuHai
//
//  收起的刘海下面显示一行正在唱的歌词。
//  歌词是 MusicManager 原有的代码去 LRCLIB（lrclib.net）查来的，带时间的歌词放在 MusicManager.syncedLyrics；
//  这里每 0.25 秒按播放进度用 MusicManager.lyricLine(at:) 取出当前这一句，显示在 ContentView 的 MusicLiveActivity 下面。
//

import Defaults
import SwiftUI

struct ClosedNotchLyricLine: View {
    /// 这一行的宽度，传入的是 ContentView 里音乐播放时刘海的宽度（computedChinWidth）。
    let width: CGFloat

    @ObservedObject var musicManager = MusicManager.shared
    @Default(.enableLyrics) var enableLyrics
    @Default(.showLyricsInClosedNotch) var showLyricsInClosedNotch

    var body: some View {
        // 显示的条件：设置里两个歌词开关都打开、正在播放、查到了带时间的歌词（只有整段不带时间的歌词时不显示，因为没法知道唱到哪一句）
        if enableLyrics && showLyricsInClosedNotch && musicManager.isPlaying && !musicManager.syncedLyrics.isEmpty {
            TimelineView(.animation(minimumInterval: 0.25)) { timeline in
                let line = musicManager.lyricLine(at: musicManager.estimatedPlaybackPosition(at: timeline.date))
                ZStack {
                    Text(line)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.gray)
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .id(line)
                        .transition(Motion.line)   // 唱到下一句 → 新的一句从下面上来，旧的一句往上走
                }
                .animation(Motion.content, value: line)
                .frame(width: max(0, width - 24), height: 18)
                .clipped()
                .padding(.bottom, 6)
            }
            .transition(Motion.drop)
        }
    }
}
