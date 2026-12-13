// Adapted from CloudLyrics (MIT); see THIRD_PARTY_NOTICES.txt.
import AppKit
import ApplicationServices
import Foundation
import zlib

struct KugouAXTextEntry: Equatable {
    var value: String
    var position: CGPoint
}

struct KugouAXPlaybackState: Equatable {
    var title: String
    var artist: String
    var progress: TimeInterval
    var duration: TimeInterval
}

private struct KugouAXMatch {
    var state: KugouAXPlaybackState
    var titleIndex: Int
    var artistIndex: Int?
    var progressIndex: Int
    var durationIndex: Int
}

/// Phase-Locked Loop (PLL) progress estimator: tracks KuGou's whole-second AX ticks
/// smoothly without the 1-second freeze-and-snap jitter of hard-clamped interpolation.
struct KugouProgressEstimator {
    private var trackKey: String?
    private var rawProgress: TimeInterval?
    private var anchorProgress: TimeInterval = 0
    private var anchorAt: Date?
    private var playbackRate: Double = 1.0
    private var lastSampledAt: Date?
    private var lastMovementAt = Date.distantPast
    private var estimatedProgress: TimeInterval?
    private var optimisticState: (isPlaying: Bool, until: Date)?

    private func projectedClock(at now: Date) -> TimeInterval {
        guard let anchorAt else { return estimatedProgress ?? rawProgress ?? 0 }
        let dt = max(0, now.timeIntervalSince(anchorAt))
        return anchorProgress + dt * playbackRate
    }

    mutating func setOptimisticPlaying(_ isPlaying: Bool, now: Date, duration: TimeInterval = 1.6) {
        optimisticState = (isPlaying, now.addingTimeInterval(duration))
        let current = estimatedProgress ?? rawProgress ?? 0
        anchorProgress = current
        anchorAt = now
        playbackRate = 1.0
        if isPlaying {
            lastMovementAt = now
        }
    }

    mutating func recalibrate(now: Date) {
        if let raw = rawProgress {
            anchorProgress = raw
            anchorAt = now
            playbackRate = 1.0
            estimatedProgress = raw
        }
        optimisticState = nil
    }

    mutating func observe(trackKey: String, rawProgress: TimeInterval, sampledAt: Date) {
        guard self.trackKey == trackKey else {
            let wasRecentlyPlaying = self.trackKey != nil && sampledAt.timeIntervalSince(lastMovementAt) < 1.8
            self.trackKey = trackKey
            self.rawProgress = rawProgress
            self.lastSampledAt = sampledAt
            self.anchorProgress = rawProgress
            self.anchorAt = sampledAt
            self.playbackRate = 1.0
            self.estimatedProgress = rawProgress
            self.optimisticState = nil
            self.lastMovementAt = (wasRecentlyPlaying && rawProgress <= 3.0) ? sampledAt : .distantPast
            return
        }

        if let previousRaw = self.rawProgress, abs(previousRaw - rawProgress) > 0.05 {
            let isNormalTick = rawProgress > previousRaw && rawProgress - previousRaw <= 1.5
            if isNormalTick, let previousSampledAt = self.lastSampledAt {
                // Estimate true sub-second phase at sampledAt using the midpoint of the poll window.
                let halfGap = min(0.28, max(0, sampledAt.timeIntervalSince(previousSampledAt) / 2))
                let targetNow = rawProgress + halfGap
                let currentClock = projectedClock(at: sampledAt)
                let error = targetNow - currentClock
                if abs(error) > 0.85 || lastMovementAt == .distantPast {
                    anchorProgress = targetNow
                    anchorAt = sampledAt
                    playbackRate = 1.0
                    estimatedProgress = targetNow
                } else {
                    // Gently servo playback rate (0.88x...1.12x) to converge without snapping.
                    anchorProgress = currentClock
                    anchorAt = sampledAt
                    playbackRate = min(1.12, max(0.88, 1.0 + error * 0.58))
                }
            } else {
                // Seek, repeat, or skipped second resets the clock cleanly.
                anchorProgress = rawProgress
                anchorAt = sampledAt
                playbackRate = 1.0
                estimatedProgress = rawProgress
            }
            lastMovementAt = sampledAt
            if optimisticState?.isPlaying == false {
                optimisticState = nil
            }
        }

        self.rawProgress = rawProgress
        self.lastSampledAt = sampledAt
    }

    mutating func estimate(at now: Date) -> (progress: TimeInterval, isPlaying: Bool) {
        guard let rawProgress else { return (0, false) }

        var isPlaying = now.timeIntervalSince(lastMovementAt) < 1.55
        if let optimistic = optimisticState {
            if now < optimistic.until {
                isPlaying = optimistic.isPlaying
            } else {
                optimisticState = nil
            }
        }

        if isPlaying {
            let projected = projectedClock(at: now)
            // Soft ceiling allows normal 1.0s + AX poll latency (~0.25s) to glide past
            // the second boundary with zero freeze, while still capping drift on pause.
            let ceiling = rawProgress + 1.45
            let clamped = min(ceiling, max(rawProgress, projected))
            estimatedProgress = max(estimatedProgress ?? rawProgress, clamped)
        } else {
            let frozen = min(max(rawProgress, estimatedProgress ?? rawProgress), rawProgress + 1.0)
            estimatedProgress = frozen
            anchorProgress = frozen
            anchorAt = now
            playbackRate = 1.0
        }
        return (estimatedProgress ?? rawProgress, isPlaying)
    }

    /// Convenience helper retained for direct unit testing.
    mutating func update(trackKey: String, rawProgress: TimeInterval, now: Date) -> (progress: TimeInterval, isPlaying: Bool) {
        observe(trackKey: trackKey, rawProgress: rawProgress, sampledAt: now)
        return estimate(at: now)
    }
}

enum KugouAXSnapshotParser {
    private static let elapsedRegex = try! NSRegularExpression(pattern: #"^\d{1,3}:\d{2}\s*$"#)
    private static let durationRegex = try! NSRegularExpression(pattern: #"^[\/／]\s*\d{1,3}:\d{2}\s*$"#)
    private static let combinedRegex = try! NSRegularExpression(pattern: #"^(\d{1,3}:\d{2})\s*[\/／]\s*(\d{1,3}:\d{2})\s*$"#)
    private static let uiChromeLabels: Set<String> = [
        "音乐", "我的", "关注", "VIP", "蝰蛇母带", "音效", "伴唱", "视频", "推荐", "播客", "歌单", "下载", "收藏"
    ]

    static func parse(_ entries: [KugouAXTextEntry]) -> KugouAXPlaybackState? {
        match(entries)?.state
    }

    fileprivate static func match(_ entries: [KugouAXTextEntry]) -> KugouAXMatch? {
        let entries = entries.map { KugouAXTextEntry(value: $0.value.trimmingCharacters(in: .whitespacesAndNewlines), position: $0.position) }
        return separateMatch(entries) ?? combinedMatch(entries) ?? plainPairMatch(entries)
    }

    private static func separateMatch(_ entries: [KugouAXTextEntry]) -> KugouAXMatch? {
        guard let durationIndex = entries.lastIndex(where: { matches(durationRegex, $0.value) }) else { return nil }
        let durationEntry = entries[durationIndex]
        guard let progressIndex = entries.indices.filter({ matches(elapsedRegex, entries[$0].value) })
                .min(by: { abs(entries[$0].position.y - durationEntry.position.y) < abs(entries[$1].position.y - durationEntry.position.y) }),
              let duration = parseClock(durationEntry.value.replacingOccurrences(of: "/", with: "").replacingOccurrences(of: "／", with: "")),
              let progress = parseClock(entries[progressIndex].value) else { return nil }
        return makeMatch(entries, progressIndex: progressIndex, durationIndex: durationIndex, progress: progress, duration: duration)
    }

    private static func combinedMatch(_ entries: [KugouAXTextEntry]) -> KugouAXMatch? {
        for index in entries.indices.reversed() {
            let value = entries[index].value
            let range = NSRange(value.startIndex..., in: value)
            guard let match = combinedRegex.firstMatch(in: value, range: range) else { continue }
            let ns = value as NSString
            guard let progress = parseClock(ns.substring(with: match.range(at: 1))),
                  let duration = parseClock(ns.substring(with: match.range(at: 2))) else { continue }
            if let match = makeMatch(entries, progressIndex: index, durationIndex: index, progress: progress, duration: duration) {
                return match
            }
        }
        return nil
    }

    private static func plainPairMatch(_ entries: [KugouAXTextEntry]) -> KugouAXMatch? {
        let timeIndices = entries.indices.filter { matches(elapsedRegex, entries[$0].value) }
        guard timeIndices.count >= 2 else { return nil }

        var best: (progressIndex: Int, durationIndex: Int, score: Double)?
        for progressIndex in timeIndices {
            for durationIndex in timeIndices where durationIndex != progressIndex {
                let progressEntry = entries[progressIndex]
                let durationEntry = entries[durationIndex]
                let yDistance = abs(progressEntry.position.y - durationEntry.position.y)
                guard yDistance <= 12, durationEntry.position.x > progressEntry.position.x else { continue }
                guard let progress = parseClock(progressEntry.value),
                      let duration = parseClock(durationEntry.value),
                      duration + 0.5 >= progress else { continue }
                let score = Double(yDistance * 10 + abs(durationEntry.position.x - progressEntry.position.x))
                    - Double(progressEntry.position.y) * 0.05
                if best == nil || score < best!.score {
                    best = (progressIndex: progressIndex, durationIndex: durationIndex, score: score)
                }
            }
        }

        guard let best,
              let progress = parseClock(entries[best.progressIndex].value),
              let duration = parseClock(entries[best.durationIndex].value) else { return nil }
        return makeMatch(entries, progressIndex: best.progressIndex, durationIndex: best.durationIndex, progress: progress, duration: duration)
    }

    private static func makeMatch(
        _ entries: [KugouAXTextEntry],
        progressIndex: Int,
        durationIndex: Int,
        progress: TimeInterval,
        duration: TimeInterval
    ) -> KugouAXMatch? {
        let anchor = entries[progressIndex]
        if let titleIndex = titleIndex(in: entries, near: anchor),
           let state = state(in: entries, titleIndex: titleIndex, progress: progress, duration: duration) {
            return .init(state: state, titleIndex: titleIndex, artistIndex: nil, progressIndex: progressIndex, durationIndex: durationIndex)
        }

        if let pair = separateTitleArtist(in: entries, near: anchor) {
            let state = KugouAXPlaybackState(title: pair.title, artist: pair.artist, progress: progress, duration: duration)
            return .init(
                state: state,
                titleIndex: pair.titleIndex,
                artistIndex: pair.artistIndex,
                progressIndex: progressIndex,
                durationIndex: durationIndex
            )
        }
        return nil
    }

    private static func separateTitleArtist(
        in entries: [KugouAXTextEntry],
        near anchor: KugouAXTextEntry
    ) -> (titleIndex: Int, artistIndex: Int, title: String, artist: String)? {
        let candidates = entries.indices.filter { index in
            let entry = entries[index]
            guard !matches(elapsedRegex, entry.value), !matches(durationRegex, entry.value) else { return false }
            guard !uiChromeLabels.contains(entry.value) else { return false }
            guard entry.position.y < anchor.position.y else { return false }
            guard anchor.position.y - entry.position.y < 300 else { return false }
            guard abs(entry.position.x - anchor.position.x) <= 24 else { return false }
            return true
        }
        guard candidates.count >= 2 else { return nil }

        let ordered = candidates.sorted {
            let dx0 = abs(entries[$0].position.x - anchor.position.x)
            let dx1 = abs(entries[$1].position.x - anchor.position.x)
            if dx0 != dx1 { return dx0 < dx1 }
            return entries[$0].position.y > entries[$1].position.y
        }
        let pair = Array(ordered.prefix(2)).sorted { entries[$0].position.y < entries[$1].position.y }
        let title = entries[pair[0]].value.trimmingCharacters(in: .whitespacesAndNewlines)
        let artist = entries[pair[1]].value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty, !artist.isEmpty else { return nil }
        return (pair[0], pair[1], title, artist)
    }

    private static func titleIndex(in entries: [KugouAXTextEntry], near anchor: KugouAXTextEntry) -> Int? {
        let candidates = entries.indices.filter {
            guard entries[$0].value.contains(" - ") else { return false }
            return abs(entries[$0].position.y - anchor.position.y) < 36
        }
        return candidates.min(by: {
            abs(entries[$0].position.x - anchor.position.x) < abs(entries[$1].position.x - anchor.position.x)
        })
    }

    private static func state(
        in entries: [KugouAXTextEntry],
        titleIndex: Int,
        progress: TimeInterval,
        duration: TimeInterval
    ) -> KugouAXPlaybackState? {
        let combined = entries[titleIndex].value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let separator = combined.range(of: " - ", options: .backwards) else { return nil }
        let title = combined[..<separator.lowerBound].trimmingCharacters(in: .whitespacesAndNewlines)
        let artist = combined[separator.upperBound...].trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty, !artist.isEmpty else { return nil }
        return .init(title: title, artist: artist, progress: progress, duration: duration)
    }

    private static func matches(_ regex: NSRegularExpression, _ value: String) -> Bool {
        let range = NSRange(value.startIndex..., in: value)
        return regex.firstMatch(in: value, range: range)?.range == range
    }

    private static func parseClock(_ value: String) -> TimeInterval? {
        let parts = value.trimmingCharacters(in: .whitespacesAndNewlines).split(separator: ":")
        guard parts.count == 2, let minutes = Double(parts[0]), let seconds = Double(parts[1]) else { return nil }
        return minutes * 60 + seconds
    }
}

struct KugouAccessibilityLocator<Node: Hashable> {
    struct Candidate {
        var entry: KugouAXTextEntry
        var node: Node
    }

    private var cachedNodes: (title: Node, artist: Node?, progress: Node, duration: Node)?

    mutating func resolve(
        read: (Node) -> KugouAXTextEntry?,
        scan: () -> [Candidate]
    ) -> KugouAXPlaybackState? {
        if let cachedNodes {
            var nodes = [cachedNodes.title]
            if let artist = cachedNodes.artist { nodes.append(artist) }
            nodes.append(cachedNodes.progress)
            if cachedNodes.duration != cachedNodes.progress {
                nodes.append(cachedNodes.duration)
            }
            let entries = nodes.compactMap(read)
            if entries.count == nodes.count, let match = KugouAXSnapshotParser.match(entries) {
                return match.state
            }
            self.cachedNodes = nil
        }

        let candidates = scan()
        let entries = candidates.map(\.entry)
        guard let match = KugouAXSnapshotParser.match(entries) else { return nil }
        cachedNodes = (
            title: candidates[match.titleIndex].node,
            artist: match.artistIndex.map { candidates[$0].node },
            progress: candidates[match.progressIndex].node,
            duration: candidates[match.durationIndex].node
        )
        return match.state
    }

    mutating func reset() { cachedNodes = nil }
}

private struct KugouAXNode: Hashable, @unchecked Sendable {
    let element: AXUIElement

    static func == (lhs: Self, rhs: Self) -> Bool { CFEqual(lhs.element, rhs.element) }
    func hash(into hasher: inout Hasher) { hasher.combine(CFHash(element)) }
}

private enum KugouAXPressResult: Sendable {
    case success
    case menuNotFound
    case actionFailed
}

private final class KugouAXScanner: @unchecked Sendable {
    private let queue = DispatchQueue(label: "io.github.hellomyonly55.CloudLyrics.kugou-accessibility", qos: .userInitiated)
    private var locator = KugouAccessibilityLocator<KugouAXNode>()
    private let commandQueue = DispatchQueue(label: "local.prototype.LyricBar.commands", qos: .userInitiated)
    // Accessed only on the scan queue; per-operation wall-clock budget.
    private var deadline: TimeInterval = 0

    func request(
        processIdentifier: pid_t,
        forceRefresh: Bool = false,
        completion: @escaping @Sendable (KugouAXPlaybackState?) -> Void
    ) {
        queue.async { [self] in
            if forceRefresh {
                locator.reset()
            }
            self.deadline = ProcessInfo.processInfo.systemUptime + 1.2
            let application = KugouAXNode(element: AXUIElementCreateApplication(processIdentifier))
            let result = locator.resolve(
                read: { self.textEntry(for: $0) },
                scan: { self.collectCandidates(from: application) }
            )
            completion(result)
        }
    }

    func reset() {
        queue.async { [self] in locator.reset() }
    }

    func captureDiagnostics(processIdentifier: pid_t, completion: @escaping @Sendable (String) -> Void) {
        queue.async {
            self.deadline = ProcessInfo.processInfo.systemUptime + 1.5
            let application = AXUIElementCreateApplication(processIdentifier)
            AXUIElementSetMessagingTimeout(application, 0.5)
            var lines: [String] = []
            var visited = 0
            let windows = self.attribute(application, kAXWindowsAttribute) as? [AXUIElement] ?? []
            lines.append("windows=\(windows.count)")
            for window in windows {
                self.collectDiagnosticText(from: .init(element: window), lines: &lines, visited: &visited)
                if lines.count > 120 { break }
            }
            completion(lines.joined(separator: "\n"))
        }
    }

    private func collectDiagnosticText(from node: KugouAXNode, lines: inout [String], visited: inout Int) {
        guard visited < 2_000, lines.count < 120, ProcessInfo.processInfo.systemUptime < deadline else { return }
        visited += 1
        if let entry = textEntry(for: node) {
            let value = entry.value.replacingOccurrences(of: "\n", with: " ")
            lines.append("\(value) @\(Int(entry.position.x)),\(Int(entry.position.y))")
        }
        if let children = attribute(node.element, kAXChildrenAttribute) as? [AXUIElement] {
            for child in children {
                collectDiagnosticText(from: .init(element: child), lines: &lines, visited: &visited)
            }
        }
    }

    func pressMenuItem(
        _ titles: [String],
        processIdentifier: pid_t,
        completion: @escaping @Sendable (KugouAXPressResult) -> Void
    ) {
        commandQueue.async {
            let application = AXUIElementCreateApplication(processIdentifier)
            AXUIElementSetMessagingTimeout(application, 0.5)
            var bar: CFTypeRef?
            guard AXUIElementCopyAttributeValue(application, kAXMenuBarAttribute as CFString, &bar) == .success,
                  let bar,
                  CFGetTypeID(bar) == AXUIElementGetTypeID() else {
                completion(.menuNotFound)
                return
            }
            let menuBar = bar as! AXUIElement
            let commandDeadline = ProcessInfo.processInfo.systemUptime + 1.5
            let targetSet = Set(titles)
            let preferredMenus: Set<String> = ["控制", "播放", "播放控制", "Controls", "Playback"]
            var budget = 500

            func stringAttr(_ node: AXUIElement, _ attr: String) -> String? {
                AXUIElementSetMessagingTimeout(node, 0.1)
                var value: CFTypeRef?
                guard AXUIElementCopyAttributeValue(node, attr as CFString, &value) == .success else { return nil }
                return value as? String
            }

            func isEnabled(_ node: AXUIElement) -> Bool {
                AXUIElementSetMessagingTimeout(node, 0.1)
                var value: CFTypeRef?
                guard AXUIElementCopyAttributeValue(node, kAXEnabledAttribute as CFString, &value) == .success,
                      let flag = value as? Bool else { return true }
                return flag
            }

            func childrenOf(_ node: AXUIElement) -> [AXUIElement] {
                AXUIElementSetMessagingTimeout(node, 0.1)
                var children: CFTypeRef?
                AXUIElementCopyAttributeValue(node, kAXChildrenAttribute as CFString, &children)
                return children as? [AXUIElement] ?? []
            }

            func findMenuItem(in node: AXUIElement) -> AXUIElement? {
                guard budget > 0, ProcessInfo.processInfo.systemUptime < commandDeadline else { return nil }
                budget -= 1
                let role = stringAttr(node, kAXRoleAttribute)
                if role == (kAXMenuItemRole as String),
                   let title = stringAttr(node, kAXTitleAttribute),
                   targetSet.contains(title),
                   isEnabled(node) {
                    return node
                }
                for child in childrenOf(node) {
                    if let result = findMenuItem(in: child) { return result }
                }
                return nil
            }

            // Prefer searching KuGou's playback/control top-level menu first to avoid
            // accidentally matching an unrelated menu item with a similar title.
            let topLevel = childrenOf(menuBar)
            let prioritized = topLevel.filter {
                guard let title = stringAttr($0, kAXTitleAttribute) else { return false }
                return preferredMenus.contains(title)
            }
            let fallback = topLevel.filter {
                guard let title = stringAttr($0, kAXTitleAttribute) else { return true }
                return !preferredMenus.contains(title)
            }

            var found: AXUIElement?
            for branch in prioritized + fallback {
                if let match = findMenuItem(in: branch) {
                    found = match
                    break
                }
            }
            guard let item = found else {
                completion(.menuNotFound)
                return
            }
            completion(AXUIElementPerformAction(item, kAXPressAction as CFString) == .success ? .success : .actionFailed)
        }
    }

    private func collectCandidates(from application: KugouAXNode) -> [KugouAccessibilityLocator<KugouAXNode>.Candidate] {
        var candidates: [KugouAccessibilityLocator<KugouAXNode>.Candidate] = []
        var visited = 0
        AXUIElementSetMessagingTimeout(application.element, 0.5)
        var roots = attribute(application.element, kAXWindowsAttribute) as? [AXUIElement] ?? []
        if roots.isEmpty {
            roots = attribute(application.element, kAXChildrenAttribute) as? [AXUIElement] ?? []
        }
        for root in roots { collectText(from: .init(element: root), candidates: &candidates, visited: &visited) }
        return candidates
    }

    private func collectText(
        from node: KugouAXNode,
        candidates: inout [KugouAccessibilityLocator<KugouAXNode>.Candidate],
        visited: inout Int
    ) {
        guard visited < 5_000, ProcessInfo.processInfo.systemUptime < deadline else { return }
        visited += 1
        if let entry = textEntry(for: node) { candidates.append(.init(entry: entry, node: node)) }
        if let children = attribute(node.element, kAXChildrenAttribute) as? [AXUIElement] {
            for child in children.reversed() {
                collectText(from: .init(element: child), candidates: &candidates, visited: &visited)
            }
        }
    }

    private func textEntry(for node: KugouAXNode) -> KugouAXTextEntry? {
        guard let role = attribute(node.element, kAXRoleAttribute) as? String,
              role == kAXStaticTextRole as String || role == kAXTextFieldRole as String || role == kAXButtonRole as String,
              let rawPosition = attribute(node.element, kAXPositionAttribute) else { return nil }
        let candidates = [kAXValueAttribute, kAXDescriptionAttribute, kAXTitleAttribute]
            .compactMap { attribute(node.element, $0) as? String }
        guard let value = candidates.first(where: { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }) else { return nil }
        guard CFGetTypeID(rawPosition) == AXValueGetTypeID() else { return nil }
        let positionValue = rawPosition as! AXValue
        var position = CGPoint.zero
        guard AXValueGetValue(positionValue, .cgPoint, &position) else { return nil }
        return .init(value: value, position: position)
    }

    private func attribute(_ element: AXUIElement, _ name: String) -> AnyObject? {
        guard ProcessInfo.processInfo.systemUptime < deadline else { return nil }
        AXUIElementSetMessagingTimeout(element, 0.1)
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success else { return nil }
        return value
    }
}

@MainActor final class KugouPlaybackProvider: PlaybackProvider {
    var sourceName = "酷狗 · 等待连接"
    var playerProcessID: pid_t? { pid }
    private let scanner = KugouAXScanner()
    private var estimator = KugouProgressEstimator()
    private var pending = false
    private var generation: UInt = 0
    private var lastPoll = Date.distantPast
    private var latest: KugouAXPlaybackState?
    private var lastGood = Date.distantPast
    private var lastRawChangeAt = Date.distantPast
    private var lastForceRefreshAt = Date.distantPast
    private var trackKey = ""
    private var lyrics: [LyricLine] = []
    private var lastLookup = Date.distantPast
    private var lookupAttempts = 0
    private var lastLyricDirModDate: Date?
    private var pid: pid_t?
    private var cachedApp: NSRunningApplication?
    private var lastAppCheck = Date.distantPast
    private var cachedTrusted = false
    private var lastTrustCheck = Date.distantPast
    private var current: PlaybackSnapshot = .init(title: "等待酷狗", artist: "", position: 0, isPlaying: false, lines: [])

    func resetConnection() {
        generation &+= 1
        pending = false
        lastPoll = .distantPast
        lastGood = .distantPast
        lastRawChangeAt = .distantPast
        lastForceRefreshAt = .distantPast
        latest = nil
        estimator = .init()
        scanner.reset()
        trackKey = ""
        lyrics = []
        lastLookup = .distantPast
        lookupAttempts = 0
        lastLyricDirModDate = nil
    }

    func recalibrateAfterStall() {
        lastPoll = .distantPast
        estimator.recalibrate(now: Date())
    }

    private func isTrusted(now: Date) -> Bool {
        let interval: TimeInterval = cachedTrusted ? 2.0 : 0.5
        if now.timeIntervalSince(lastTrustCheck) >= interval {
            cachedTrusted = AXIsProcessTrusted()
            lastTrustCheck = now
        }
        return cachedTrusted
    }

    private func runningKugouApp(now: Date) -> NSRunningApplication? {
        if let app = cachedApp, !app.isTerminated {
            return app
        }
        cachedApp = nil
        if now.timeIntervalSince(lastAppCheck) < 1.2 {
            return nil
        }
        lastAppCheck = now
        let app = NSRunningApplication.runningApplications(withBundleIdentifier: "com.kugou.mac.Music").first
        cachedApp = app
        return app
    }

    func snapshot() -> PlaybackSnapshot {
        let now = Date()
        guard isTrusted(now: now) else { return unavailable("请在辅助功能中允许流光歌词") }
        guard let app = runningKugouApp(now: now) else {
            if pid != nil {
                pid = nil
                resetConnection()
            }
            return unavailable("请打开酷狗音乐")
        }
        if pid != app.processIdentifier {
            pid = app.processIdentifier
            latest = nil
            lastGood = .distantPast
            lastRawChangeAt = .distantPast
            lastForceRefreshAt = .distantPast
            scanner.reset()
            estimator = .init()
            trackKey = ""
            lyrics = []
            lookupAttempts = 0
            lastLookup = .distantPast
        }

        let pollInterval: TimeInterval = current.isPlaying ? 0.2 : 0.45
        if !pending && now.timeIntervalSince(lastPoll) >= pollInterval {
            pending = true
            lastPoll = now
            let requestedGeneration = generation
            let requestedPID = app.processIdentifier
            // Only force-invalidate cached AX nodes if no state exists yet, or as a rare
            // 20s sanity check when progress appears frozen (avoids burning CPU while paused).
            let shouldForceRefresh = (latest == nil && now.timeIntervalSince(lastForceRefreshAt) > 4.0)
                || (now.timeIntervalSince(lastRawChangeAt) > 15.0 && now.timeIntervalSince(lastForceRefreshAt) > 20.0)
            if shouldForceRefresh {
                lastForceRefreshAt = now
            }
            scanner.request(processIdentifier: requestedPID, forceRefresh: shouldForceRefresh) { [weak self] value in
                let sampledAt = Date()
                DispatchQueue.main.async {
                    guard let self, self.generation == requestedGeneration else { return }
                    self.pending = false
                    guard self.pid == requestedPID else { return }
                    if let value {
                        let key = value.title + "|" + value.artist
                        if self.latest == nil || self.latest?.title != value.title || self.latest?.artist != value.artist || abs((self.latest?.progress ?? -1) - value.progress) > 0.05 {
                            self.lastRawChangeAt = sampledAt
                        }
                        self.latest = value
                        self.lastGood = sampledAt
                        self.estimator.observe(trackKey: key, rawProgress: value.progress, sampledAt: sampledAt)
                    }
                }
            }
        }

        let state: KugouAXPlaybackState
        var readingIsStale = false
        if let axState = latest, now.timeIntervalSince(lastGood) < 5 {
            state = axState
        } else if let axState = latest, now.timeIntervalSince(lastGood) < 30 {
            state = axState
            readingIsStale = true
        } else {
            return unavailable("请显示酷狗主窗口的播放栏")
        }

        let key = state.title + "|" + state.artist
        if key != trackKey {
            trackKey = key
            lyrics = []
            lastLookup = .distantPast
            lookupAttempts = 0
            lastLyricDirModDate = nil
        }

        if lyrics.isEmpty && shouldAttemptLyricLookup(now: now) {
            lastLookup = now
            lookupAttempts += 1
            let requestedGeneration = generation
            let requestedKey = key
            let title = state.title, artist = state.artist
            DispatchQueue.global(qos: .utility).async { [weak self] in
                let modDate = LocalKugouLyrics.latestDirectoryModDate()
                let result = LocalKugouLyrics.load(title: title, artist: artist)
                DispatchQueue.main.async {
                    guard let self, self.generation == requestedGeneration, self.trackKey == requestedKey else { return }
                    self.lastLyricDirModDate = modDate
                    self.lyrics = result
                }
            }
        }

        let estimate = estimator.estimate(at: now)
        if readingIsStale {
            sourceName = "酷狗 · 播放栏暂不可见"
        } else {
            sourceName = lyrics.isEmpty ? "酷狗 · 未找到本机歌词" : "酷狗 · 本机逐字歌词"
        }
        let clampedPosition = state.duration > 0 ? min(state.duration, estimate.progress) : estimate.progress
        current = .init(title: state.title, artist: state.artist, position: clampedPosition, duration: state.duration, isPlaying: estimate.isPlaying, lines: lyrics)
        return current
    }

    private func shouldAttemptLyricLookup(now: Date) -> Bool {
        let backoff: [TimeInterval] = [0, 2.5, 6.0, 15.0]
        if lookupAttempts < backoff.count {
            return now.timeIntervalSince(lastLookup) >= backoff[lookupAttempts]
        }
        // After backoff attempts, only re-scan if KuGou updated its lyric cache folder.
        if now.timeIntervalSince(lastLookup) >= 12.0 {
            let currentMod = LocalKugouLyrics.latestDirectoryModDate()
            if currentMod != lastLyricDirModDate {
                return true
            }
            lastLookup = now
        }
        return false
    }

    private func unavailable(_ reason: String) -> PlaybackSnapshot {
        sourceName = reason
        current = .init(title: "等待歌词", artist: "", position: 0, isPlaying: false, lines: [])
        return current
    }

    func reconnectAndShowKugou() {
        resetConnection()
        cachedApp = nil
        lastAppCheck = .distantPast
        lastTrustCheck = .distantPast
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.kugou.mac.Music") else { return }
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = true
        NSWorkspace.shared.openApplication(at: url, configuration: configuration) { _, _ in }
    }

    func copyDiagnosticsToPasteboard() {
        guard AXIsProcessTrusted() else {
            copyToPasteboard("source=\(sourceName)\ntrusted=false")
            return
        }
        guard let app = NSRunningApplication.runningApplications(withBundleIdentifier: "com.kugou.mac.Music").first else {
            copyToPasteboard("source=\(sourceName)\ntrusted=true\nkugou=running? no")
            return
        }
        let timing = "position=\(current.position)\nisPlaying=\(current.isPlaying)\nrawProgress=\(latest.map { String($0.progress) } ?? "nil")\nlastAXReadAge=\(lastGood == .distantPast ? "never" : String(format: "%.1fs", Date().timeIntervalSince(lastGood)))"
        let header = "timing:\n\(timing)\nsource=\(sourceName)\ncurrent=\(current.title) - \(current.artist)\ntrusted=true\nkugouPID=\(app.processIdentifier)"
        scanner.captureDiagnostics(processIdentifier: app.processIdentifier) { text in
            DispatchQueue.main.async {
                let pasteboard = NSPasteboard.general
                pasteboard.clearContents()
                pasteboard.setString(header + "\n" + text, forType: .string)
            }
        }
    }

    private func copyToPasteboard(_ text: String) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
    }

    func togglePlayback() {
        let targetPlaying = !current.isPlaying
        command(["播放/暂停", targetPlaying ? "播放" : "暂停", "暂停", "播放", "Play/Pause", "Play", "Pause"], optimisticPlaying: targetPlaying)
    }
    func previousTrack() { command(["上一曲", "上一首", "Previous"], optimisticPlaying: nil) }
    func nextTrack() { command(["下一曲", "下一首", "Next"], optimisticPlaying: nil) }
    func nextLine() {}

    private func command(_ titles: [String], optimisticPlaying: Bool?) {
        guard AXIsProcessTrusted(),
              let app = runningKugouApp(now: Date()) ?? NSRunningApplication.runningApplications(withBundleIdentifier: "com.kugou.mac.Music").first else { return }
        scanner.pressMenuItem(titles, processIdentifier: app.processIdentifier) { [weak self] result in
            DispatchQueue.main.async {
                guard let self else { return }
                switch result {
                case .success:
                    self.lastPoll = .distantPast
                    if let optimisticPlaying {
                        self.estimator.setOptimisticPlaying(optimisticPlaying, now: Date())
                    }
                case .menuNotFound:
                    self.sourceName = "未找到酷狗播放菜单"
                case .actionFailed:
                    self.sourceName = "酷狗控制未成功，请检查播放菜单"
                }
            }
        }
    }
}

enum LocalKugouLyrics {
    private static let hashSuffixRE = try! NSRegularExpression(pattern: #"_[0-9a-fA-F]{32}$"#)
    private static let multiSpaceRE = try! NSRegularExpression(pattern: #"\s+"#)
    private static let lineRE = try! NSRegularExpression(pattern: #"^\[(\d+),(\d+)\](.*)$"#)
    private static let wordRE = try! NSRegularExpression(pattern: #"<(\d+),(\d+),\d+>([^<]*)"#)
    private static let offsetRE = try! NSRegularExpression(pattern: #"\[offset:([+-]?\d+)\]"#)

    private static var lyricDirectories: [URL] {
        let home = FileManager.default.homeDirectoryForCurrentUser
        return ["Library/Application Support/com.kugou.mac.Music/Caches/kgLyric", "Documents/Caches/kgLyric"].map {
            home.appendingPathComponent("Library/Containers/com.kugou.mac.Music/Data/" + $0)
        }
    }

    static func latestDirectoryModDate() -> Date? {
        lyricDirectories
            .compactMap { try? $0.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate }
            .max()
    }

    private static func normalized(_ value: String) -> String {
        var text = value
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "\u{200B}", with: "")
            .replacingOccurrences(of: "\u{200C}", with: "")
            .replacingOccurrences(of: "\u{200D}", with: "")
            .replacingOccurrences(of: "\u{FEFF}", with: "")
            .replacingOccurrences(of: "\u{00A0}", with: " ")
            .replacingOccurrences(of: "\u{3000}", with: " ")
            .replacingOccurrences(of: "–", with: "-")
            .replacingOccurrences(of: "—", with: "-")
            .replacingOccurrences(of: "（", with: "(")
            .replacingOccurrences(of: "）", with: ")")
            .replacingOccurrences(of: "：", with: ":")
            .precomposedStringWithCanonicalMapping
            .lowercased()
        let range = NSRange(text.startIndex..., in: text)
        text = multiSpaceRE.stringByReplacingMatches(in: text, range: range, withTemplate: " ")
        return text
    }

    private static func filenameComparable(_ value: String) -> String {
        let stripped = value
            .components(separatedBy: CharacterSet(charactersIn: " _:/\\?*\"<>|"))
            .joined()
        return stripped
    }

    private static func stem(of url: URL) -> String {
        let raw = url.deletingPathExtension().lastPathComponent
        let range = NSRange(raw.startIndex..., in: raw)
        let withoutHash = hashSuffixRE.stringByReplacingMatches(in: raw, range: range, withTemplate: "")
        return normalized(withoutHash)
    }

    static func load(title: String, artist: String) -> [LyricLine] {
        let files = lyricDirectories.flatMap {
            (try? FileManager.default.contentsOfDirectory(at: $0, includingPropertiesForKeys: [.contentModificationDateKey])) ?? []
        }

        let expected = normalized(artist + " - " + title)
        let expectedCompact = filenameComparable(expected)
        let reversedCompact = filenameComparable(normalized(title + " - " + artist))
        let titleToken = filenameComparable(normalized(title))
        let artistTokens = normalized(artist)
            .components(separatedBy: CharacterSet(charactersIn: "、,，/&"))
            .map { filenameComparable($0) }
            .filter { !$0.isEmpty }

        let candidates = files.filter {
            guard $0.pathExtension.lowercased() == "krc" else { return false }
            let fileStem = stem(of: $0)
            let fileCompact = filenameComparable(fileStem)
            if fileStem == expected || fileCompact == expectedCompact || fileCompact == reversedCompact {
                return true
            }
            guard !titleToken.isEmpty, fileCompact.contains(titleToken) else { return false }
            return !artistTokens.isEmpty && artistTokens.allSatisfy { fileCompact.contains($0) }
        }.sorted {
            ((try? $0.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast)
                > ((try? $1.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast)
        }
        for file in candidates {
            if let data = try? Data(contentsOf: file), let lines = try? decode(data), !lines.isEmpty { return lines }
        }
        return []
    }

    enum Failure: Error { case invalid }

    static func decode(_ data: Data) throws -> [LyricLine] {
        guard data.prefix(4) == Data("krc1".utf8), data.count > 4, data.count < 4_000_000 else { throw Failure.invalid }
        let key: [UInt8] = [64, 71, 97, 119, 94, 50, 116, 71, 81, 54, 49, 45, 206, 210, 110, 105]
        let compressed = data.dropFirst(4).enumerated().map { $0.element ^ key[$0.offset % 16] }

        var capacity = min(4_000_000, max(65_536, compressed.count * 8))
        while capacity <= 4_000_000 {
            var output = [UInt8](repeating: 0, count: capacity)
            var destLen = uLong(capacity)
            let status = compressed.withUnsafeBufferPointer { src -> Int32 in
                guard let srcBase = src.baseAddress else { return Z_DATA_ERROR }
                return uncompress(&output, &destLen, srcBase, uLong(src.count))
            }
            if status == Z_OK {
                guard let text = String(bytes: output.prefix(Int(destLen)), encoding: .utf8) else {
                    throw Failure.invalid
                }
                return parse(text)
            }
            if status == Z_BUF_ERROR && capacity < 4_000_000 {
                capacity = min(4_000_000, capacity * 2)
                continue
            }
            throw Failure.invalid
        }
        throw Failure.invalid
    }

    static func parse(_ text: String) -> [LyricLine] {
        let ns = text as NSString
        let offsetMatch = offsetRE.firstMatch(in: text, range: NSRange(location: 0, length: ns.length))
        let offset = offsetMatch.flatMap { Double(ns.substring(with: $0.range(at: 1))) }.map { $0 / 1000 } ?? 0
        var result: [LyricLine] = []
        for rawLine in text.components(separatedBy: .newlines) {
            let cleaned = rawLine.trimmingCharacters(in: CharacterSet(charactersIn: "\r"))
            guard !cleaned.isEmpty else { continue }
            let line = cleaned as NSString
            guard let match = lineRE.firstMatch(in: cleaned, range: NSRange(location: 0, length: line.length)),
                  let ms = Double(line.substring(with: match.range(at: 1))),
                  let durationMs = Double(line.substring(with: match.range(at: 2))) else { continue }
            let start = max(0, ms / 1000 - offset)
            let duration = max(0.05, durationMs / 1000)
            let contentString = line.substring(with: match.range(at: 3))
            let content = contentString as NSString
            var glyphs = wordRE.matches(in: contentString, range: NSRange(location: 0, length: content.length)).compactMap { word -> TimedGlyph? in
                guard let delay = Double(content.substring(with: word.range(at: 1))),
                      let length = Double(content.substring(with: word.range(at: 2))) else { return nil }
                let text = content.substring(with: word.range(at: 3))
                guard !text.isEmpty else { return nil }
                return TimedGlyph(text: text, start: start + delay / 1000, duration: max(0.01, length / 1000))
            }
            // Fallback for plain timed lines without <delay,dur,0> word tags.
            if glyphs.isEmpty {
                let plain = contentString.trimmingCharacters(in: .whitespacesAndNewlines)
                if !plain.isEmpty {
                    let chars = Array(plain).map(String.init)
                    let step = duration / Double(max(1, chars.count))
                    glyphs = chars.enumerated().map { idx, ch in
                        TimedGlyph(text: ch, start: start + Double(idx) * step, duration: step)
                    }
                }
            }
            if !glyphs.isEmpty {
                result.append(.init(id: result.count, start: start, duration: duration, glyphs: glyphs))
            }
        }
        return result.sorted { $0.start < $1.start }
    }
}
