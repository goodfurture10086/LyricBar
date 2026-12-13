import AppKit
import SwiftUI
import Combine
import QuartzCore

/// Native appearance-adaptive transport button with crisp hover pill feedback.
final class TransportButton: NSButton {
    var symbolName = "play.fill" { didSet { needsDisplay = true } }
    private var isButtonHovered = false
    private var hoverTracking: NSTrackingArea?

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let hoverTracking { removeTrackingArea(hoverTracking) }
        let area = NSTrackingArea(
            rect: bounds,
            options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
            owner: self
        )
        addTrackingArea(area)
        hoverTracking = area
    }

    override func mouseEntered(with event: NSEvent) {
        isButtonHovered = true
        needsDisplay = true
    }

    override func mouseExited(with event: NSEvent) {
        isButtonHovered = false
        needsDisplay = true
    }

    func clearHoverState() {
        if isButtonHovered {
            isButtonHovered = false
            needsDisplay = true
        }
    }

    override func draw(_ dirtyRect: NSRect) {
        let ink = NSColor.labelColor

        if isButtonHovered || isHighlighted {
            let pillAlpha: CGFloat = isHighlighted ? 0.22 : 0.12
            ink.withAlphaComponent(pillAlpha).setFill()
            let pillRect = bounds.insetBy(dx: 1.5, dy: 2.5)
            NSBezierPath(roundedRect: pillRect, xRadius: 5, yRadius: 5).fill()
        }

        let glyphAlpha: CGFloat = isHighlighted ? 0.72 : (isButtonHovered ? 1.0 : 0.88)
        ink.withAlphaComponent(glyphAlpha).setFill()

        let size: CGFloat = symbolName == "slider.horizontal.3" ? 13.5 : 14
        let x = bounds.midX - size / 2
        let y = bounds.midY - size / 2
        let barHeight = size * 0.78
        let barY = y + (size - barHeight) / 2

        func bar(_ left: CGFloat, _ width: CGFloat) {
            NSBezierPath(
                roundedRect: NSRect(x: x + left, y: barY, width: width, height: barHeight),
                xRadius: min(1.2, width / 2),
                yRadius: min(1.2, width / 2)
            ).fill()
        }

        func triangle(_ left: CGFloat, _ width: CGFloat, reverse: Bool = false) {
            let height = size * 0.78
            let top = y + (size - height) / 2
            let path = NSBezierPath()
            path.move(to: NSPoint(x: x + left + (reverse ? width : 0), y: top))
            path.line(to: NSPoint(x: x + left + (reverse ? 0 : width), y: top + height / 2))
            path.line(to: NSPoint(x: x + left + (reverse ? width : 0), y: top + height))
            path.close()
            path.lineJoinStyle = .round
            path.fill()
        }

        let barWidth = size * 0.22
        switch symbolName {
        case "pause.fill":
            bar(size * 0.19, barWidth)
            bar(size * 0.59, barWidth)
        case "backward.end.fill":
            bar(size * 0.06, barWidth * 0.62)
            triangle(size * 0.30, size * 0.62, reverse: true)
        case "forward.end.fill":
            triangle(size * 0.08, size * 0.62)
            bar(size * 0.80, barWidth * 0.62)
        case "slider.horizontal.3":
            let lineHeight: CGFloat = 1.4
            let lineWidth = size * 0.84
            let knob: CGFloat = size * 0.22
            let positions: [CGFloat] = [0.22, 0.68, 0.38]
            for (index, position) in positions.enumerated() {
                let lineY = y + size * (0.22 + CGFloat(index) * 0.27)
                NSBezierPath(
                    roundedRect: NSRect(x: x + size * 0.08, y: lineY, width: lineWidth, height: lineHeight),
                    xRadius: lineHeight / 2,
                    yRadius: lineHeight / 2
                ).fill()
                let centerX = x + size * 0.08 + lineWidth * position
                NSBezierPath(
                    ovalIn: NSRect(x: centerX - knob / 2, y: lineY + lineHeight / 2 - knob / 2, width: knob, height: knob)
                ).fill()
            }
        default:
            triangle(size * 0.24, size * 0.58)
        }
    }
}

/// Hairline separator between transport controls and the settings button.
private final class ControlsDividerView: NSView {
    override func draw(_ dirtyRect: NSRect) {
        NSColor.labelColor.withAlphaComponent(0.18).setFill()
        NSBezierPath(roundedRect: bounds, xRadius: 0.5, yRadius: 0.5).fill()
    }
}

/// Supports both the Hover Morphing Glass Card (hoverMode == 0) and centered anti-misclick
/// inline transport buttons (hoverMode == 1).
final class HoverLyricsView: NSView {
    private let model: LyricModel
    private let lyrics: LyricsCanvasView
    private let controls = NSView()
    private let divider = ControlsDividerView()
    private var tracking: NSTrackingArea?
    private var subscriptions = Set<AnyCancellable>()
    private var buttons: [TransportButton] = []
    private var hovered = false
    private var globalMouseMonitor: Any?
    private var lastCommandUptime: TimeInterval = 0
    private let onOpenSettings: () -> Void
    private let onShowHoverCard: (NSRect) -> Void
    private let onHideHoverCard: () -> Void

    init(
        model: LyricModel,
        onOpenSettings: @escaping () -> Void,
        onShowHoverCard: @escaping (NSRect) -> Void,
        onHideHoverCard: @escaping () -> Void
    ) {
        self.model = model
        self.onOpenSettings = onOpenSettings
        self.onShowHoverCard = onShowHoverCard
        self.onHideHoverCard = onHideHoverCard
        lyrics = LyricsCanvasView(model: model)
        super.init(frame: NSRect(x: 0, y: 0, width: model.maxWidth, height: NSStatusBar.system.thickness))
        lyrics.wantsLayer = true
        addSubview(lyrics)
        controls.wantsLayer = true
        addSubview(controls)
        controls.addSubview(divider)

        for (symbol, label, action) in [
            ("backward.end.fill", "上一首", #selector(previous)),
            ("pause.fill", "暂停", #selector(toggle)),
            ("forward.end.fill", "下一首", #selector(next)),
            ("slider.horizontal.3", "控制面板", #selector(openSettings))
        ] {
            let button = TransportButton(frame: .zero)
            button.symbolName = symbol
            button.target = self
            button.action = action
            button.title = ""
            button.isBordered = false
            button.bezelStyle = .regularSquare
            button.imageScaling = .scaleProportionallyDown
            button.toolTip = label
            button.setAccessibilityLabel(label)
            controls.addSubview(button)
            buttons.append(button)
        }
        controls.alphaValue = 0

        model.$playback.sink { [weak self] snapshot in
            guard let self else { return }
            let symbol = snapshot.isPlaying ? "pause.fill" : "play.fill"
            let label = snapshot.isPlaying ? "暂停" : "播放"
            if self.buttons[1].symbolName != symbol { self.buttons[1].symbolName = symbol }
            self.buttons[1].toolTip = label
            self.buttons[1].setAccessibilityLabel(label)
        }.store(in: &subscriptions)

        model.$hoverMode.sink { [weak self] _ in
            guard let self else { return }
            self.setInlineHovered(false)
            self.onHideHoverCard()
        }.store(in: &subscriptions)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    deinit {
        removeGlobalMouseMonitor()
    }

    override func layout() {
        super.layout()
        lyrics.frame = bounds
        controls.frame = bounds

        let h = bounds.height
        let w = bounds.width
        let gap: CGFloat = 5
        let settingsWidth: CGFloat = 24
        let dividerWidth: CGFloat = 1
        let dividerHeight: CGFloat = 11

        if w >= 166 {
            let prevWidth: CGFloat = 28
            let playWidth: CGFloat = 30
            let nextWidth: CGFloat = 28
            let centerX = bounds.midX

            buttons[1].frame = NSRect(x: round(centerX - playWidth / 2), y: 0, width: playWidth, height: h)
            buttons[0].frame = NSRect(x: buttons[1].frame.minX - gap - prevWidth, y: 0, width: prevWidth, height: h)
            buttons[2].frame = NSRect(x: buttons[1].frame.maxX + gap, y: 0, width: nextWidth, height: h)

            let settingsX = w - settingsWidth - 5
            buttons[3].frame = NSRect(x: settingsX, y: 0, width: settingsWidth, height: h)
            let dividerX = round((buttons[2].frame.maxX + settingsX) / 2)
            divider.isHidden = false
            divider.frame = NSRect(x: dividerX, y: round((h - dividerHeight) / 2), width: dividerWidth, height: dividerHeight)
        } else {
            let transportWidth: CGFloat = 26
            let playWidth: CGFloat = 28
            let compactGap: CGFloat = 4
            let dividerGap: CGFloat = 5
            let totalWidth = transportWidth + compactGap + playWidth + compactGap + transportWidth + dividerGap + dividerWidth + dividerGap + settingsWidth
            var cursor = round((w - totalWidth) / 2)

            buttons[0].frame = NSRect(x: cursor, y: 0, width: transportWidth, height: h)
            cursor += transportWidth + compactGap
            buttons[1].frame = NSRect(x: cursor, y: 0, width: playWidth, height: h)
            cursor += playWidth + compactGap
            buttons[2].frame = NSRect(x: cursor, y: 0, width: transportWidth, height: h)
            cursor += transportWidth + dividerGap
            divider.isHidden = false
            divider.frame = NSRect(x: cursor, y: round((h - dividerHeight) / 2), width: dividerWidth, height: dividerHeight)
            cursor += dividerWidth + dividerGap
            buttons[3].frame = NSRect(x: cursor, y: 0, width: settingsWidth, height: h)
        }
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        let area = NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self)
        addTrackingArea(area)
        tracking = area
        if model.hoverMode == 1, let window {
            setInlineHovered(bounds.contains(convert(window.mouseLocationOutsideOfEventStream, from: nil)))
        }
    }

    private func screenAnchorRect() -> NSRect? {
        guard let window else { return nil }
        let inWindow = convert(bounds, to: nil)
        return window.convertToScreen(inWindow)
    }

    private func installGlobalMouseMonitor() {
        guard globalMouseMonitor == nil else { return }
        globalMouseMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.mouseMoved, .leftMouseDown]) { [weak self] _ in
            guard let self, self.hovered, let window = self.window else { return }
            let paddedFrame = window.frame.insetBy(dx: -4, dy: -4)
            if !paddedFrame.contains(NSEvent.mouseLocation) {
                self.setInlineHovered(false)
            }
        }
    }

    private func removeGlobalMouseMonitor() {
        if let monitor = globalMouseMonitor {
            NSEvent.removeMonitor(monitor)
            globalMouseMonitor = nil
        }
    }

    private func setInlineHovered(_ value: Bool) {
        guard hovered != value else { return }
        hovered = value
        if value {
            installGlobalMouseMonitor()
        } else {
            removeGlobalMouseMonitor()
            for button in buttons { button.clearHoverState() }
        }
        let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        if value && !reduceMotion {
            controls.alphaValue = 0.25
            lyrics.alphaValue = 0.30
        }
        NSAnimationContext.runAnimationGroup { context in
            context.duration = reduceMotion ? 0 : (value ? 0.11 : 0.15)
            context.timingFunction = CAMediaTimingFunction(name: value ? .easeOut : .easeInEaseOut)
            controls.animator().alphaValue = value ? 1 : 0
            lyrics.animator().alphaValue = value ? 0.08 : 1
        }
    }

    override func mouseEntered(with event: NSEvent) {
        if model.hoverMode == 0 {
            if let anchor = screenAnchorRect() {
                onShowHoverCard(anchor)
            }
        } else {
            setInlineHovered(true)
        }
    }

    override func mouseExited(with event: NSEvent) {
        if model.hoverMode == 1 {
            setInlineHovered(false)
        }
        // In hoverMode == 0, HoverGlassCardController manages leave timing across the anchor+card bridge.
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        if NSApp.currentEvent?.modifierFlags.contains(.command) == true { return nil }
        guard let hit = super.hitTest(point) else { return nil }
        if model.hoverMode == 0 {
            return self
        }
        return (hovered && controls.alphaValue > 0.35) ? hit : self
    }

    override func mouseDown(with event: NSEvent) {
        if model.hoverMode == 0 {
            if let anchor = screenAnchorRect() {
                onShowHoverCard(anchor)
            }
        } else {
            setInlineHovered(true)
        }
    }

    private func allowCommand() -> Bool {
        let now = ProcessInfo.processInfo.systemUptime
        guard now - lastCommandUptime >= 0.18 else { return false }
        lastCommandUptime = now
        return true
    }

    @objc private func previous() {
        guard allowCommand() else { return }
        model.previousTrack()
    }
    @objc private func toggle() {
        guard allowCommand() else { return }
        model.toggle()
    }
    @objc private func next() {
        guard allowCommand() else { return }
        model.nextTrack()
    }
    @objc private func openSettings() {
        setInlineHovered(false)
        onOpenSettings()
    }
}

@MainActor final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private var statusItem: NSStatusItem!
    private var model: LyricModel!
    private var subscription: AnyCancellable?
    private var settingsItem: NSStatusItem!
    private var controlsWindow: NSWindow?
    private var hoverCard: HoverGlassCardController!

    func applicationDidFinishLaunching(_ notification: Notification) {
        if let identifier = Bundle.main.bundleIdentifier {
            for other in NSRunningApplication.runningApplications(withBundleIdentifier: identifier)
                where other.processIdentifier != ProcessInfo.processInfo.processIdentifier {
                other.terminate()
            }
        }
        model = LyricModel(provider: KugouPlaybackProvider())
        hoverCard = HoverGlassCardController(model: model) { [weak self] in
            self?.showControls()
        }

        settingsItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        settingsItem.autosaveName = "LyricBar.Settings"
        if let button = settingsItem.button {
            button.image = NSImage(systemSymbolName: "music.note.list", accessibilityDescription: "流光歌词工坊")
            button.target = self
            button.action = #selector(showControls)
            button.toolTip = "流光歌词 · 打开外观与动效工坊"
        }

        statusItem = NSStatusBar.system.statusItem(withLength: model.maxWidth)
        statusItem.autosaveName = "LyricBar.StatusItem"
        guard let button = statusItem.button else { return }
        let hosting = HoverLyricsView(
            model: model,
            onOpenSettings: { [weak self] in self?.showControls() },
            onShowHoverCard: { [weak self] anchor in self?.hoverCard.show(anchoredTo: anchor) },
            onHideHoverCard: { [weak self] in self?.hoverCard.hide() }
        )
        hosting.frame = NSRect(x: 0, y: 0, width: model.maxWidth, height: NSStatusBar.system.thickness)
        hosting.autoresizingMask = [.width, .height]
        button.addSubview(hosting)
        button.toolTip = "流光歌词 · 悬停展开灵动浮卡"
        button.setAccessibilityLabel("流光歌词，悬停展开控制浮卡或播放按钮")

        subscription = model.$maxWidth.sink { [weak self] width in
            self?.statusItem.length = width
        }
    }

    @objc private func showControls() {
        model?.ensureActive()
        hoverCard?.hide(immediate: true)
        if controlsWindow == nil {
            let controller = NSHostingController(rootView: ControlsView(model: model))
            let window = NSWindow(contentViewController: controller)
            window.title = "流光歌词 · 工坊"
            window.styleMask = [.titled, .closable, .miniaturizable, .fullSizeContentView]
            window.titlebarAppearsTransparent = true
            window.titleVisibility = .hidden
            window.isMovableByWindowBackground = true
            window.backgroundColor = .clear
            window.isOpaque = false
            window.isReleasedWhenClosed = false
            window.delegate = self
            window.center()
            controlsWindow = window
        }
        NSApp.activate(ignoringOtherApps: true)
        controlsWindow?.makeKeyAndOrderFront(nil)
    }

    func windowWillClose(_ notification: Notification) {
        if (notification.object as? NSWindow) === controlsWindow {
            controlsWindow?.delegate = nil
            controlsWindow = nil
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showControls()
        return true
    }

    func applicationWillTerminate(_ notification: Notification) {
        hoverCard?.hide(immediate: true)
        model?.stop()
    }
}

@main struct LyricBarApplication {
    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        withExtendedLifetime(delegate) { app.run() }
    }
}
