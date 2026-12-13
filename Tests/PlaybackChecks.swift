import Foundation

@MainActor
private final class GapPlaybackProvider: PlaybackProvider {
    let sourceName = "gap test"
    var resets = 0
    func resetConnection() { resets += 1 }
    private let value: PlaybackSnapshot
    init(_ value: PlaybackSnapshot) { self.value = value }
    func snapshot() -> PlaybackSnapshot { value }
    func togglePlayback() {}
    func nextLine() {}
    func previousTrack() {}
    func nextTrack() {}
}

@main struct PlaybackChecks {
    @MainActor static func main() {
        let glyph = TimedGlyph(text: "光", start: 2, duration: 0.5)
        precondition(glyph.progress(at: 1) == 0)
        precondition(glyph.progress(at: 2.25) == 0.5)
        precondition(glyph.progress(at: 3) == 1)
        let source = MockPlaybackProvider()
        source.togglePlayback()
        let paused = source.snapshot()
        precondition(!paused.isPlaying)
        precondition(source.snapshot().position == paused.position)
        precondition(paused.lines.count == 5)
        for line in paused.lines {
            precondition(line.glyphs.allSatisfy { $0.start >= line.start && $0.start + $0.duration <= line.start + line.duration })
        }
        source.nextLine()
        precondition(source.snapshot().position == 6)
        for _ in 0..<4 { source.nextLine() }
        precondition(source.snapshot().position == 0)
        let firstTitle = source.snapshot().title
        source.nextTrack()
        precondition(source.snapshot().title != firstTitle)
        precondition(source.snapshot().position == 0)
        precondition(!source.snapshot().isPlaying)
        source.previousTrack()
        precondition(source.snapshot().title == firstTitle)
        source.previousTrack()
        precondition(source.snapshot().title != firstTitle)
        source.togglePlayback()
        precondition(source.snapshot().isPlaying)
        precondition(KugouPlaybackProvider().snapshot().lines.isEmpty)
        let gapLines = [
            LyricLine(id: 0, start: 0, duration: 1, glyphs: [TimedGlyph(text: "甲", start: 0, duration: 1)]),
            LyricLine(id: 1, start: 1.5, duration: 1, glyphs: [TimedGlyph(text: "乙", start: 1.5, duration: 1)])
        ]
        let gapModel = LyricModel(provider: GapPlaybackProvider(
            PlaybackSnapshot(title: "测试", artist: "", position: 1.2, isPlaying: true, lines: gapLines)
        ))
        gapModel.lyricsOffset = 0
        precondition(gapModel.line?.id == 0)
        gapModel.lyricsOffset = 0.4
        precondition(gapModel.line?.id == 1)
        gapModel.stop()
        let secondLineModel = LyricModel(provider: GapPlaybackProvider(
            PlaybackSnapshot(title: "测试", artist: "", position: 1.6, isPlaying: true, lines: gapLines)
        ))
        secondLineModel.lyricsOffset = 0
        precondition(secondLineModel.line?.id == 1)
        secondLineModel.stop()

        let ax = KugouAXSnapshotParser.parse([
            .init(value: "麦浪 - yihuik苡慧", position: .init(x: 100, y: 500)),
            .init(value: "02:43", position: .init(x: 300, y: 500)),
            .init(value: " / 03:05", position: .init(x: 350, y: 500))
        ])
        precondition(ax?.title == "麦浪" && ax?.progress == 163 && ax?.duration == 185)
        let combinedAX = KugouAXSnapshotParser.parse([
            .init(value: "麦浪 - yihuik苡慧", position: .init(x: 100, y: 500)),
            .init(value: "02:43 / 03:05", position: .init(x: 350, y: 500))
        ])
        precondition(combinedAX?.title == "麦浪" && combinedAX?.progress == 163 && combinedAX?.duration == 185)
        let plainPairAX = KugouAXSnapshotParser.parse([
            .init(value: "麦浪 - yihuik苡慧", position: .init(x: 100, y: 500)),
            .init(value: "02:43", position: .init(x: 300, y: 500)),
            .init(value: "03:05", position: .init(x: 350, y: 500))
        ])
        precondition(plainPairAX?.title == "麦浪" && plainPairAX?.progress == 163 && plainPairAX?.duration == 185)
        let separateTitleArtistAX = KugouAXSnapshotParser.parse([
            .init(value: "tabbar app logo", position: .init(x: 586, y: 206)),
            .init(value: "39人在听", position: .init(x: 632, y: 211)),
            .init(value: "说客", position: .init(x: 1158, y: 263)),
            .init(value: "音阙诗听、新乐尘符", position: .init(x: 1158, y: 299)),
            .init(value: "我的消息", position: .init(x: 1340, y: 386)),
            .init(value: "蝰蛇音效, 黑钻蝰蛇", position: .init(x: 1340, y: 419)),
            .init(value: "听歌偏好设置", position: .init(x: 1340, y: 452)),
            .init(value: "装扮中心, 哈比小羊装扮上新！", position: .init(x: 1340, y: 501)),
            .init(value: "自适应系统深浅色", position: .init(x: 1340, y: 534)),
            .init(value: "切换模式, 切回标准模式", position: .init(x: 1340, y: 567)),
            .init(value: "隐私中心", position: .init(x: 1340, y: 617)),
            .init(value: "个人信息收集清单", position: .init(x: 1340, y: 650)),
            .init(value: "第三方信息共享清单", position: .init(x: 1340, y: 682)),
            .init(value: "关于酷狗", position: .init(x: 1340, y: 715)),
            .init(value: "帮助与反馈", position: .init(x: 1340, y: 748)),
            .init(value: "桥洞藏了水墨", position: .init(x: 1158, y: 339)),
            .init(value: "收拢在我眼波", position: .init(x: 1158, y: 386)),
            .init(value: "你抬手便将胭脂勾勒", position: .init(x: 1158, y: 433)),
            .init(value: "你是我 人世间 最契合", position: .init(x: 1158, y: 480)),
            .init(value: "1:13", position: .init(x: 1158, y: 527)),
            .init(value: "你在这 五月末 是春色", position: .init(x: 1158, y: 574)),
            .init(value: "惊艳每一刻", position: .init(x: 1158, y: 621)),
            .init(value: "风将 一纸情书 寄给了我", position: .init(x: 1158, y: 668)),
            .init(value: "想要替你来当说客", position: .init(x: 1158, y: 715)),
            .init(value: "纸上又在描摹 隐约是你轮廓", position: .init(x: 1158, y: 762)),
            .init(value: "我将 一纸情书 翻到斑驳", position: .init(x: 1158, y: 809)),
            .init(value: "音乐", position: .init(x: 592, y: 454)),
            .init(value: "说客", position: .init(x: 582, y: 654)),
            .init(value: "音阙诗听、新乐尘符", position: .init(x: 582, y: 692)),
            .init(value: "我的", position: .init(x: 592, y: 705)),
            .init(value: "关注", position: .init(x: 723, y: 694)),
            .init(value: "VIP", position: .init(x: 772, y: 695)),
            .init(value: "蝰蛇母带", position: .init(x: 802, y: 694)),
            .init(value: "音效", position: .init(x: 867, y: 694)),
            .init(value: "伴唱", position: .init(x: 908, y: 694)),
            .init(value: "视频", position: .init(x: 949, y: 694)),
            .init(value: "01:15", position: .init(x: 582, y: 824)),
            .init(value: "03:53", position: .init(x: 1077, y: 824))
        ])
        precondition(separateTitleArtistAX?.title == "说客")
        precondition(separateTitleArtistAX?.artist == "音阙诗听、新乐尘符")
        precondition(separateTitleArtistAX?.progress == 75 && separateTitleArtistAX?.duration == 233)



        let recoveryProvider = GapPlaybackProvider(.init(title: "恢复测试", artist: "", position: 4, isPlaying: true, lines: []))
        let recoveryModel = LyricModel(provider: recoveryProvider)
        precondition(recoveryModel.refreshTimerActive)
        recoveryModel.setSuspended(true, reason: "screen")
        precondition(recoveryModel.isSuspended && !recoveryModel.refreshTimerActive)
        precondition(!recoveryModel.playback.isPlaying && recoveryProvider.resets == 1)
        recoveryModel.setSuspended(true, reason: "screen")
        recoveryModel.setSuspended(true, reason: "sleep")
        recoveryModel.setSuspended(false, reason: "screen")
        precondition(recoveryModel.isSuspended && recoveryProvider.resets == 1)
        recoveryModel.setSuspended(false, reason: "sleep")
        precondition(!recoveryModel.isSuspended && recoveryModel.refreshTimerActive)
        precondition(recoveryModel.renderGeneration == 1 && recoveryProvider.resets == 2)
        recoveryModel.setSuspended(false, reason: "sleep")
        precondition(recoveryProvider.resets == 2)
        recoveryModel.stop()
        precondition(!recoveryModel.refreshTimerActive)
        print("PASS: suspend/resume, overlapping notifications, idempotent recovery, timer lifecycle")

        let parsed = LocalKugouLyrics.parse("[offset:100]\r\n[1000,2000]<0,500,0>甲<500,700,0>乙\r\n[3500,1500]纯文本行\r\n")
        precondition(parsed.count == 2)
        precondition(abs(parsed[0].start - 0.9) < 0.001)
        precondition(abs(parsed[0].glyphs[1].start - 1.4) < 0.001)
        precondition(parsed[0].text == "甲乙")
        precondition(parsed[1].text == "纯文本行" && parsed[1].glyphs.count == 4)
        precondition((try? LocalKugouLyrics.decode(Data("invalid".utf8))) == nil)

        // Verify separate title/artist allows hyphenated titles like "晴天 - Live".
        let hyphenatedAX = KugouAXSnapshotParser.parse([
            .init(value: "晴天 - Live", position: .init(x: 582, y: 654)),
            .init(value: "周杰伦", position: .init(x: 582, y: 692)),
            .init(value: "00:45", position: .init(x: 582, y: 824)),
            .init(value: "04:29", position: .init(x: 1077, y: 824))
        ])
        precondition(hyphenatedAX?.title == "晴天 - Live" && hyphenatedAX?.artist == "周杰伦")

        // Verify progress estimator separates AX observe timestamps from 30fps estimate calls.
        var est = KugouProgressEstimator()
        let t0 = Date(timeIntervalSince1970: 1000)
        est.observe(trackKey: "A|B", rawProgress: 10, sampledAt: t0)
        est.observe(trackKey: "A|B", rawProgress: 11, sampledAt: t0.addingTimeInterval(0.3))
        let mid = est.estimate(at: t0.addingTimeInterval(0.45))
        precondition(mid.isPlaying && mid.progress > 11.2 && mid.progress < 11.4)
        // Optimistic pause immediately reports paused.
        est.setOptimisticPlaying(false, now: t0.addingTimeInterval(0.5))
        let optPaused = est.estimate(at: t0.addingTimeInterval(0.55))
        precondition(!optPaused.isPlaying)

        // Verify ensureActive recovers from stuck suspension and theme resets to custom.
        let stuckModel = LyricModel(provider: GapPlaybackProvider(.init(title: "T", artist: "", position: 1, duration: 20, isPlaying: true, lines: gapLines)))
        stuckModel.lyricsOffset = 0
        precondition(stuckModel.line?.id == 0 && stuckModel.nextLine?.id == 1)
        precondition(abs(stuckModel.normalizedProgress() - 0.05) < 0.001)
        precondition(stuckModel.rhythmicEnergy() > 0.2)
        stuckModel.setSuspended(true, reason: "screen")
        precondition(stuckModel.isSuspended)
        stuckModel.ensureActive()
        precondition(!stuckModel.isSuspended && stuckModel.refreshTimerActive)
        stuckModel.applyTheme(2)
        precondition(stuckModel.theme == 2)
        stuckModel.palette = 12
        stuckModel.markCustomThemeIfNeeded()
        precondition(stuckModel.theme == 0)
        stuckModel.stop()

        if CommandLine.arguments.contains("--local-kugou") {
            let lines = LocalKugouLyrics.load(title: "麦浪", artist: "yihuik苡慧")
            precondition(lines.count > 20)
            precondition(lines.allSatisfy { !$0.glyphs.isEmpty && $0.duration >= 0 })
            print("PASS: real local Kugou KRC decoded, \(lines.count) timed lines")
        }
        print("PASS: glyph timing, pause, next line, loop, previous/next track, provider placeholder")
    }
}
