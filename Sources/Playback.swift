import Foundation
import Combine
import AppKit

struct TimedGlyph: Equatable {
    let text: String
    let start: TimeInterval
    let duration: TimeInterval
    func progress(at time: TimeInterval) -> Double {
        min(1, max(0, (time - start) / max(duration, 0.001)))
    }
}

struct LyricLine: Identifiable, Equatable {
    let id: Int
    let start: TimeInterval
    let duration: TimeInterval
    let glyphs: [TimedGlyph]
    var text: String { glyphs.map(\.text).joined() }
}

struct PlaybackSnapshot: Equatable {
    let title: String
    let artist: String
    let position: TimeInterval
    let duration: TimeInterval
    let isPlaying: Bool
    let lines: [LyricLine]

    init(
        title: String,
        artist: String,
        position: TimeInterval,
        duration: TimeInterval = 0,
        isPlaying: Bool,
        lines: [LyricLine]
    ) {
        self.title = title
        self.artist = artist
        self.position = position
        self.duration = duration
        self.isPlaying = isPlaying
        self.lines = lines
    }
}

/// All provider methods run on the main thread. Future adapters should cache
/// asynchronous player/lyric results and expose a coherent snapshot here.
@MainActor protocol PlaybackProvider: AnyObject {
    var sourceName: String { get }
    var playerProcessID: pid_t? { get }
    func snapshot() -> PlaybackSnapshot
    func resetConnection()
    func recalibrateAfterStall()
    func togglePlayback()
    func nextLine()
    func previousTrack()
    func nextTrack()
}

extension PlaybackProvider {
    var playerProcessID: pid_t? { nil }
    func resetConnection() {}
    func recalibrateAfterStall() { resetConnection() }
}

@MainActor final class MockPlaybackProvider: PlaybackProvider {
    let sourceName = "模拟歌词 · 未连接酷狗"
    private var playing = true
    private var position: TimeInterval = 0
    private var anchor = ProcessInfo.processInfo.systemUptime
    private var trackIndex = 0
    private let titles = ["微光与晚风", "沿途星光"]
    private let texts = [[
        "把晚风写进今天的旋律", "让微光停在你的眼睛里", "穿过城市慢慢亮起的灯", "这一刻让音乐陪着你", "每一个平凡的日子都有值得珍藏的回声"
    ], ["沿着星光慢慢走向远方", "把小小心愿藏进了行囊", "听见雨后屋檐轻轻作响", "迎着晨光又是新的篇章", "路过的风景都在心中闪亮"]]
    var lines: [LyricLine] { texts[trackIndex].enumerated().map { index, text in
        let chars = Array(text).map(String.init)
        let start = Double(index) * 6
        return LyricLine(id: index, start: start, duration: 6,
            glyphs: chars.enumerated().map { offset, char in
                TimedGlyph(text: char, start: start + 0.35 + Double(offset) * 4.9 / Double(chars.count),
                           duration: 4.9 / Double(chars.count))
            })
    }
    }
    private var currentPosition: TimeInterval {
        (position + (playing ? ProcessInfo.processInfo.systemUptime - anchor : 0))
            .truncatingRemainder(dividingBy: 30)
    }
    func snapshot() -> PlaybackSnapshot {
        PlaybackSnapshot(title: titles[trackIndex], artist: "原创演示文本", position: currentPosition,
                         duration: 30, isPlaying: playing, lines: lines)
    }
    func togglePlayback() {
        position = currentPosition
        anchor = ProcessInfo.processInfo.systemUptime
        playing.toggle()
    }
    func previousTrack() { switchTrack(-1) }
    func nextTrack() { switchTrack(1) }
    private func switchTrack(_ delta: Int) {
        trackIndex = (trackIndex + delta + texts.count) % texts.count
        position = 0
        anchor = ProcessInfo.processInfo.systemUptime
    }
    func nextLine() {
        position = (floor(currentPosition / 6) * 6 + 6).truncatingRemainder(dividingBy: 30)
        anchor = ProcessInfo.processInfo.systemUptime
    }
}

@MainActor final class LyricModel: ObservableObject {
    @Published private(set) var playback: PlaybackSnapshot
    @Published var maxWidth: Double = 210
    @Published var fontSize: Double = 13
    @Published var palette = 2
    @Published var lineEffect = 0
    @Published var motionStyle = 10
    @Published var motionIntensity = 1
    @Published var fontStyle = 0
    @Published var lyricsOffset: Double = 0.2
    @Published var theme = 0

    // Visual & interaction preferences
    @Published var menuBarIndicator: Int = 0       // 0 = 有机音浪, 1 = 旋转黑胶, 2 = 极简隐藏
    @Published var spotlightGlow: Bool = true      // 移动聚光灯 + 波前亮丝光刃 + 长音绽放
    @Published var liquidRefraction: Bool = true   // Metal 液态微折射 + 轻色散
    @Published var audioSpectrumEnabled: Bool = true // CoreAudio 进程级真实音频频谱
    @Published var hoverMode: Int = 0              // 0 = 灵动液态玻璃浮卡, 1 = 菜单栏内联控制
    @Published var glassStyle: Int = 0             // 0 = 均衡通透 (.regular), 1 = 晶莹清透 (.clear)
    @Published var targetFPS: Int = 120            // 120 = ProMotion 丝滑, 60 = 标准省电

    let provider: any PlaybackProvider
    let audioSpectrum = KugouAudioSpectrumEngine()
    private var timer: Timer?
    private var currentInterval: TimeInterval = 0
    private var playbackActivity: NSObjectProtocol?
    private var lifecycleSubscriptions = Set<AnyCancellable>()
    private var suspensionReasons = Set<String>()
    private var lastRefresh = ProcessInfo.processInfo.systemUptime
    private(set) var snapshotUptime = ProcessInfo.processInfo.systemUptime
    private var isApplyingTheme = false
    @Published private(set) var renderGeneration = 0
    var isSuspended: Bool { !suspensionReasons.isEmpty }
    var refreshTimerActive: Bool { timer != nil }

    /// Positive values move lyrics earlier, compensating for AX progress lag.
    var lyricPosition: TimeInterval { max(0, playback.position + lyricsOffset) }

    /// High-resolution 120fps interpolated position driven by monotonic system uptime
    /// so VSync render loops stay silky smooth between low-frequency AX snapshots.
    func smoothLyricPosition(at uptime: TimeInterval = ProcessInfo.processInfo.systemUptime) -> TimeInterval {
        guard playback.isPlaying else { return lyricPosition }
        let dt = min(0.35, max(0, uptime - snapshotUptime))
        let pos = playback.position + dt + lyricsOffset
        if playback.duration > 0 {
            return min(playback.duration + max(0, lyricsOffset), max(0, pos))
        }
        return max(0, pos)
    }

    func lineIndex(at target: TimeInterval) -> Int? {
        let lines = playback.lines
        guard !lines.isEmpty else { return nil }
        var low = 0
        var high = lines.count - 1
        var match = -1
        while low <= high {
            let mid = (low + high) >> 1
            if lines[mid].start <= target {
                match = mid
                low = mid + 1
            } else {
                high = mid - 1
            }
        }
        return match >= 0 ? match : nil
    }

    var line: LyricLine? {
        guard let idx = lineIndex(at: lyricPosition) else { return nil }
        return playback.lines[idx]
    }

    func line(at target: TimeInterval) -> LyricLine? {
        guard let idx = lineIndex(at: target) else { return nil }
        return playback.lines[idx]
    }

    func nextLine(at target: TimeInterval) -> LyricLine? {
        let lines = playback.lines
        guard !lines.isEmpty else { return nil }
        guard let idx = lineIndex(at: target) else { return lines.first }
        let nextIdx = idx + 1
        return nextIdx < lines.count ? lines[nextIdx] : nil
    }

    var nextLine: LyricLine? { nextLine(at: lyricPosition) }

    /// Normalized [0, 1] song progress (falls back to active lyric line progress when duration == 0).
    func normalizedProgress(at position: TimeInterval? = nil) -> Double {
        let pos = position ?? playback.position
        if playback.duration > 1 {
            return min(1, max(0, pos / playback.duration))
        }
        if let active = line(at: max(0, pos + lyricsOffset)), active.duration > 0.05 {
            return min(1, max(0, (max(0, pos + lyricsOffset) - active.start) / active.duration))
        }
        return 0
    }

    /// Music-reactive rhythmic tension [0.15, 1.0] inferred purely from KRC syllable cadence
    /// (fast rap/chorus -> high energy; long sustained ballad note -> calm breathing).
    func rhythmicEnergy(at target: TimeInterval? = nil) -> Double {
        guard playback.isPlaying else { return 0 }
        let t = target ?? lyricPosition
        guard let active = line(at: t) else { return 0.25 }
        let lineEnd = active.start + active.duration
        if t > lineEnd + 0.4 { return 0.20 } // interlude shimmer
        var nearby = 0
        var activeWeight = 0.0
        for g in active.glyphs {
            let gEnd = g.start + g.duration
            if g.start <= t + 1.1 && gEnd >= t - 1.1 {
                nearby += 1
            }
            if t >= g.start && t <= gEnd {
                activeWeight = g.duration < 0.25 ? 1.0 : (g.duration > 0.7 ? 0.45 : 0.72)
            }
        }
        let density = min(1.0, Double(nearby) / 7.5)
        return min(1.0, max(0.22, 0.28 + density * 0.48 + activeWeight * 0.24))
    }

    init(provider: any PlaybackProvider) {
        self.provider = provider
        playback = provider.snapshot()
        let defaults = UserDefaults.standard
        if defaults.object(forKey: "width") != nil { maxWidth = min(320, max(140, defaults.double(forKey: "width"))) }
        if defaults.object(forKey: "fontSize") != nil { fontSize = min(16, max(11, defaults.double(forKey: "fontSize"))) }
        if !defaults.bool(forKey: "compactLayoutV1") {
            maxWidth = 190
            defaults.set(190, forKey: "width")
            defaults.set(true, forKey: "compactLayoutV1")
        }
        lineEffect = min(7, max(0, defaults.integer(forKey: "lineEffect")))
        palette = min(15, max(0, defaults.integer(forKey: "palette")))
        if defaults.object(forKey: "motionStyle") != nil {
            let rawMotion = defaults.integer(forKey: "motionStyle")
            if !defaults.bool(forKey: "kineticMotionV2") {
                // Migrate legacy 0...15 motion IDs to the 8 unmistakable kinetic mechanisms (0...7)
                switch rawMotion {
                case 10: motionStyle = 1 // 景深对焦
                case 12, 8: motionStyle = 2 // 柔墨漫染
                case 9, 15: motionStyle = 5 // 流体浮浪
                case 14: motionStyle = 6 // 剧场追光
                case 13, 6: motionStyle = 7 // 声浪呼吸
                case 4, 11: motionStyle = 4 // 极细光针
                default: motionStyle = min(7, max(0, rawMotion))
                }
                defaults.set(motionStyle, forKey: "motionStyle")
                defaults.set(true, forKey: "kineticMotionV2")
            } else {
                motionStyle = min(7, max(0, rawMotion))
            }
        } else {
            motionStyle = 1 // Default to Optical Focus (景深对焦)
            defaults.set(true, forKey: "kineticMotionV2")
        }
        if defaults.object(forKey: "motionIntensity") != nil { motionIntensity = min(2, max(0, defaults.integer(forKey: "motionIntensity"))) }
        fontStyle = min(2, max(0, defaults.integer(forKey: "fontStyle")))
        if defaults.object(forKey: "lyricsOffset") != nil {
            lyricsOffset = min(1.0, max(-1.0, defaults.double(forKey: "lyricsOffset")))
        }
        theme = min(8, max(0, defaults.integer(forKey: "theme")))

        if defaults.object(forKey: "menuBarIndicator") != nil { menuBarIndicator = min(2, max(0, defaults.integer(forKey: "menuBarIndicator"))) }
        if defaults.object(forKey: "spotlightGlow") != nil { spotlightGlow = defaults.bool(forKey: "spotlightGlow") }
        if defaults.object(forKey: "liquidRefraction") != nil { liquidRefraction = defaults.bool(forKey: "liquidRefraction") }
        if defaults.object(forKey: "audioSpectrumEnabled") != nil { audioSpectrumEnabled = defaults.bool(forKey: "audioSpectrumEnabled") }
        if defaults.object(forKey: "hoverMode") != nil { hoverMode = min(1, max(0, defaults.integer(forKey: "hoverMode"))) }
        if defaults.object(forKey: "glassStyle") != nil { glassStyle = min(1, max(0, defaults.integer(forKey: "glassStyle"))) }
        if defaults.object(forKey: "targetFPS") != nil {
            let savedFPS = defaults.integer(forKey: "targetFPS")
            targetFPS = savedFPS <= 60 ? 60 : 120
        }

        syncTimerAndActivity()

        let center = NSWorkspace.shared.notificationCenter
        let events: [(Notification.Name, String, Bool)] = [
            (NSWorkspace.willSleepNotification, "sleep", true),
            (NSWorkspace.didWakeNotification, "sleep", false),
            (NSWorkspace.screensDidSleepNotification, "screen", true),
            (NSWorkspace.screensDidWakeNotification, "screen", false),
            (NSWorkspace.sessionDidResignActiveNotification, "session", true),
            (NSWorkspace.sessionDidBecomeActiveNotification, "session", false)
        ]
        for (event, reason, suspended) in events {
            center.publisher(for: event).receive(on: DispatchQueue.main).sink { [weak self] _ in
                MainActor.assumeIsolated {
                    guard let self else { return }
                    if !suspended && reason == "sleep" {
                        self.suspensionReasons.remove("screen")
                    }
                    self.setSuspended(suspended, reason: reason)
                }
            }.store(in: &lifecycleSubscriptions)
        }
    }

    private func desiredTimerInterval() -> TimeInterval {
        // Menu bar rendering now runs on its own VSync CVDisplayLink (up to 120fps);
        // the model timer only needs 6Hz while playing to poll KuGou AX cleanly.
        if playback.isPlaying {
            return 1.0 / 6.0
        }
        return 0.5
    }

    func syncAudioTap() {
        audioSpectrum.update(
            enabled: audioSpectrumEnabled && !isSuspended,
            kugouPID: provider.playerProcessID,
            isPlaying: playback.isPlaying
        )
    }

    private func syncTimerAndActivity() {
        syncAudioTap()
        if isSuspended {
            timer?.invalidate()
            timer = nil
            currentInterval = 0
            endPlaybackActivity()
            return
        }

        if playback.isPlaying {
            beginPlaybackActivity()
        } else {
            endPlaybackActivity()
        }

        let targetInterval = desiredTimerInterval()
        guard timer == nil || abs(currentInterval - targetInterval) > 0.005 else { return }
        timer?.invalidate()
        currentInterval = targetInterval
        let newTimer = Timer(timeInterval: targetInterval, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.refresh() }
        }
        newTimer.tolerance = targetInterval >= 0.25 ? 0.08 : 0.004
        RunLoop.main.add(newTimer, forMode: .common)
        timer = newTimer
    }

    private func beginPlaybackActivity() {
        guard playbackActivity == nil else { return }
        playbackActivity = ProcessInfo.processInfo.beginActivity(
            options: .userInitiatedAllowingIdleSystemSleep,
            reason: "Updating live menu bar lyrics"
        )
    }

    private func endPlaybackActivity() {
        if let activity = playbackActivity {
            ProcessInfo.processInfo.endActivity(activity)
            playbackActivity = nil
        }
    }

    func setSuspended(_ suspended: Bool, reason: String) {
        let wasSuspended = isSuspended
        if suspended { suspensionReasons.insert(reason) } else { suspensionReasons.remove(reason) }
        guard wasSuspended != isSuspended else { return }
        if isSuspended {
            timer?.invalidate()
            timer = nil
            currentInterval = 0
            endPlaybackActivity()
            provider.resetConnection()
            playback = .init(title: playback.title, artist: playback.artist,
                             position: playback.position, duration: playback.duration,
                             isPlaying: false, lines: playback.lines)
            snapshotUptime = ProcessInfo.processInfo.systemUptime
        } else {
            provider.resetConnection()
            renderGeneration += 1
            lastRefresh = ProcessInfo.processInfo.systemUptime
            refresh()
            syncTimerAndActivity()
        }
    }

    /// Recovers cleanly if macOS missed a wake notification before a user interaction.
    func ensureActive() {
        if isSuspended {
            suspensionReasons.removeAll()
            provider.recalibrateAfterStall()
            lastRefresh = ProcessInfo.processInfo.systemUptime
        }
        refresh()
        syncTimerAndActivity()
    }

    func refresh() {
        guard !isSuspended else { return }
        let now = ProcessInfo.processInfo.systemUptime
        if now - lastRefresh > 3.5 {
            provider.recalibrateAfterStall()
        }
        lastRefresh = now
        let next = provider.snapshot()
        if next != playback {
            playback = next
            snapshotUptime = now
        }
        syncTimerAndActivity()
    }

    func toggle() {
        ensureActive()
        provider.togglePlayback()
        refresh()
    }
    func next() {
        ensureActive()
        provider.nextLine()
        refresh()
    }
    func previousTrack() {
        ensureActive()
        provider.previousTrack()
        refresh()
    }
    func nextTrack() {
        ensureActive()
        provider.nextTrack()
        refresh()
    }

    func markCustomThemeIfNeeded() {
        guard !isApplyingTheme, theme != 0 else { return }
        theme = 0
    }

    func applyTheme(_ value: Int) {
        guard value != 0 else { save(); return }
        isApplyingTheme = true
        defer { isApplyingTheme = false }
        theme = value
        switch value {
        case 1: // 月霜流现 (行云逐字滑入生长)
            palette = 2
            motionStyle = 0
            lineEffect = 5
            fontStyle = 0
            spotlightGlow = true
        case 2: // 汝窑引浪 (丝绸引力纵波)
            palette = 4
            motionStyle = 5
            lineEffect = 4
            fontStyle = 1
            spotlightGlow = true
        case 3: // 鎏金翻折 (3D 琉璃铭牌)
            palette = 3
            motionStyle = 3
            lineEffect = 3
            fontStyle = 2
            spotlightGlow = true
        case 4: // 钛蓝字距 (电影呼吸让位)
            palette = 6
            motionStyle = 1
            lineEffect = 7
            fontStyle = 0
            spotlightGlow = true
        case 5: // 暮霭潮汐 (纵向升墨画卷)
            palette = 7
            motionStyle = 4
            lineEffect = 2
            fontStyle = 0
            spotlightGlow = true
        case 6: // 宣纸行草 (语速斜切水墨)
            palette = 15
            motionStyle = 2
            lineEffect = 5
            fontStyle = 2
            spotlightGlow = true
        case 7: // 剧场光针 (明暗追光游标)
            palette = 3
            motionStyle = 6
            lineEffect = 7
            fontStyle = 0
            spotlightGlow = true
        case 8: // 声浪共鸣 (真频谱推波)
            palette = 9
            motionStyle = 7
            lineEffect = 6
            fontStyle = 1
            spotlightGlow = true
        default:
            break
        }
        save()
    }

    func save() {
        let d = UserDefaults.standard
        d.set(maxWidth, forKey: "width")
        d.set(fontSize, forKey: "fontSize")
        d.set(palette, forKey: "palette")
        d.set(lineEffect, forKey: "lineEffect")
        d.set(motionStyle, forKey: "motionStyle")
        d.set(motionIntensity, forKey: "motionIntensity")
        d.set(fontStyle, forKey: "fontStyle")
        d.set(lyricsOffset, forKey: "lyricsOffset")
        d.set(theme, forKey: "theme")
        d.set(menuBarIndicator, forKey: "menuBarIndicator")
        d.set(spotlightGlow, forKey: "spotlightGlow")
        d.set(liquidRefraction, forKey: "liquidRefraction")
        d.set(audioSpectrumEnabled, forKey: "audioSpectrumEnabled")
        d.set(hoverMode, forKey: "hoverMode")
        d.set(glassStyle, forKey: "glassStyle")
        d.set(targetFPS, forKey: "targetFPS")
        syncAudioTap()
    }

    func stop() {
        timer?.invalidate()
        timer = nil
        currentInterval = 0
        audioSpectrum.stop()
        endPlaybackActivity()
        lifecycleSubscriptions.removeAll()
    }
}
