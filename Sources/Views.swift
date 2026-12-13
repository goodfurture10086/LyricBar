import SwiftUI
import AppKit
import Combine
import CoreText
import CoreVideo

// MARK: - Curated Mineral & Apple-Inspired Adaptive Palettes

struct RGBColor {
    let r: CGFloat
    let g: CGFloat
    let b: CGFloat

    var nsColor: NSColor { NSColor(srgbRed: r, green: g, blue: b, alpha: 1) }
    var swiftUIColor: Color { Color(red: r, green: g, blue: b) }

    func blended(with other: RGBColor, t: CGFloat) -> RGBColor {
        let u = min(1, max(0, t))
        return RGBColor(r: r + (other.r - r) * u, g: g + (other.g - g) * u, b: b + (other.b - b) * u)
    }

    func hueShifted(degrees: CGFloat) -> RGBColor {
        guard abs(degrees) > 0.1 else { return self }
        var h: CGFloat = 0, s: CGFloat = 0, br: CGFloat = 0, a: CGFloat = 0
        nsColor.getHue(&h, saturation: &s, brightness: &br, alpha: &a)
        let shifted = (h + degrees / 360.0).truncatingRemainder(dividingBy: 1.0)
        let normalizedHue = shifted < 0 ? shifted + 1.0 : shifted
        let c = NSColor(hue: normalizedHue, saturation: s, brightness: br, alpha: 1).usingColorSpace(.sRGB) ?? nsColor
        return RGBColor(r: c.redComponent, g: c.greenComponent, b: c.blueComponent)
    }
}

func paletteRGBColors(_ palette: Int, lightAppearance: Bool) -> [RGBColor] {
    if palette == 15 {
        return lightAppearance
            ? [RGBColor(r: 0.10, g: 0.11, b: 0.13), RGBColor(r: 0.10, g: 0.11, b: 0.13)]
            : [RGBColor(r: 0.96, g: 0.97, b: 0.99), RGBColor(r: 0.96, g: 0.97, b: 0.99)]
    }
    if lightAppearance {
        switch palette {
        case 10: return [RGBColor(r: 0.16, g: 0.37, b: 0.56), RGBColor(r: 0.16, g: 0.37, b: 0.56)]
        case 11: return [RGBColor(r: 0.20, g: 0.33, b: 0.48), RGBColor(r: 0.20, g: 0.33, b: 0.48)]
        case 12: return [RGBColor(r: 0.14, g: 0.43, b: 0.36), RGBColor(r: 0.14, g: 0.43, b: 0.36)]
        case 13: return [RGBColor(r: 0.12, g: 0.42, b: 0.45), RGBColor(r: 0.12, g: 0.42, b: 0.45)]
        case 14: return [RGBColor(r: 0.21, g: 0.36, b: 0.43), RGBColor(r: 0.21, g: 0.36, b: 0.43)]
        case 1: return [RGBColor(r: 0.72, g: 0.35, b: 0.24), RGBColor(r: 0.62, g: 0.24, b: 0.32), RGBColor(r: 0.48, g: 0.25, b: 0.38)]
        case 2: return [RGBColor(r: 0.10, g: 0.12, b: 0.16), RGBColor(r: 0.26, g: 0.32, b: 0.40)]
        case 3: return [RGBColor(r: 0.56, g: 0.42, b: 0.18), RGBColor(r: 0.45, g: 0.32, b: 0.13), RGBColor(r: 0.62, g: 0.48, b: 0.24)]
        case 4: return [RGBColor(r: 0.13, g: 0.42, b: 0.38), RGBColor(r: 0.10, g: 0.34, b: 0.40), RGBColor(r: 0.19, g: 0.48, b: 0.44)]
        case 5: return [RGBColor(r: 0.52, g: 0.37, b: 0.12), RGBColor(r: 0.36, g: 0.25, b: 0.08), RGBColor(r: 0.60, g: 0.45, b: 0.18)]
        case 6: return [RGBColor(r: 0.16, g: 0.33, b: 0.56), RGBColor(r: 0.12, g: 0.26, b: 0.48), RGBColor(r: 0.24, g: 0.41, b: 0.62)]
        case 7: return [RGBColor(r: 0.36, g: 0.29, b: 0.52), RGBColor(r: 0.48, g: 0.31, b: 0.45), RGBColor(r: 0.30, g: 0.28, b: 0.48)]
        case 8: return [RGBColor(r: 0.68, g: 0.28, b: 0.38), RGBColor(r: 0.74, g: 0.38, b: 0.36), RGBColor(r: 0.58, g: 0.24, b: 0.35)]
        case 9: return [RGBColor(r: 0.09, g: 0.40, b: 0.48), RGBColor(r: 0.10, g: 0.28, b: 0.50), RGBColor(r: 0.16, g: 0.46, b: 0.54)]
        default: return [RGBColor(r: 0.12, g: 0.44, b: 0.46), RGBColor(r: 0.18, g: 0.32, b: 0.60), RGBColor(r: 0.38, g: 0.28, b: 0.58)]
        }
    }

    switch palette {
    case 10: return [RGBColor(r: 0.76, g: 0.85, b: 0.93), RGBColor(r: 0.76, g: 0.85, b: 0.93)]
    case 11: return [RGBColor(r: 0.64, g: 0.74, b: 0.85), RGBColor(r: 0.64, g: 0.74, b: 0.85)]
    case 12: return [RGBColor(r: 0.70, g: 0.85, b: 0.80), RGBColor(r: 0.70, g: 0.85, b: 0.80)]
    case 13: return [RGBColor(r: 0.65, g: 0.84, b: 0.85), RGBColor(r: 0.65, g: 0.84, b: 0.85)]
    case 14: return [RGBColor(r: 0.77, g: 0.85, b: 0.88), RGBColor(r: 0.77, g: 0.85, b: 0.88)]
    case 1: return [RGBColor(r: 0.97, g: 0.82, b: 0.70), RGBColor(r: 0.92, g: 0.65, b: 0.62), RGBColor(r: 0.84, g: 0.66, b: 0.76)]
    case 2: return [RGBColor(r: 0.99, g: 0.99, b: 1.00), RGBColor(r: 0.84, g: 0.89, b: 0.95)]
    case 3: return [RGBColor(r: 0.98, g: 0.93, b: 0.82), RGBColor(r: 0.89, g: 0.78, b: 0.58), RGBColor(r: 0.99, g: 0.96, b: 0.88)]
    case 4: return [RGBColor(r: 0.76, g: 0.90, b: 0.86), RGBColor(r: 0.58, g: 0.79, b: 0.78), RGBColor(r: 0.85, g: 0.93, b: 0.94)]
    case 5: return [RGBColor(r: 0.96, g: 0.87, b: 0.66), RGBColor(r: 0.82, g: 0.68, b: 0.42), RGBColor(r: 0.99, g: 0.94, b: 0.81)]
    case 6: return [RGBColor(r: 0.76, g: 0.85, b: 0.96), RGBColor(r: 0.58, g: 0.73, b: 0.91), RGBColor(r: 0.87, g: 0.92, b: 0.98)]
    case 7: return [RGBColor(r: 0.84, g: 0.81, b: 0.94), RGBColor(r: 0.92, g: 0.83, b: 0.89), RGBColor(r: 0.77, g: 0.76, b: 0.91)]
    case 8: return [RGBColor(r: 0.98, g: 0.81, b: 0.85), RGBColor(r: 0.99, g: 0.89, b: 0.86), RGBColor(r: 0.94, g: 0.72, b: 0.79)]
    case 9: return [RGBColor(r: 0.55, g: 0.85, b: 0.89), RGBColor(r: 0.48, g: 0.69, b: 0.89), RGBColor(r: 0.74, g: 0.91, b: 0.95)]
    default: return [RGBColor(r: 0.64, g: 0.88, b: 0.86), RGBColor(r: 0.62, g: 0.76, b: 0.96), RGBColor(r: 0.80, g: 0.74, b: 0.96)]
    }
}

func paletteColors(_ palette: Int, lightAppearance: Bool = false) -> [Color] {
    paletteRGBColors(palette, lightAppearance: lightAppearance).map(\.swiftUIColor)
}

func sampleRGBGradient(_ colors: [RGBColor], at t: CGFloat) -> RGBColor {
    guard colors.count > 1 else { return colors.first ?? RGBColor(r: 1, g: 1, b: 1) }
    let clamped = min(1, max(0, t))
    let scaled = clamped * CGFloat(colors.count - 1)
    let index = min(colors.count - 2, Int(floor(scaled)))
    let localT = scaled - CGFloat(index)
    return colors[index].blended(with: colors[index + 1], t: localT)
}

private func makeNSFont(size: Double, style: Int, weight: NSFont.Weight = .medium) -> NSFont {
    let base = NSFont.systemFont(ofSize: size, weight: weight)
    let design: NSFontDescriptor.SystemDesign = style == 1 ? .rounded : (style == 2 ? .serif : .default)
    return base.fontDescriptor.withDesign(design).flatMap { NSFont(descriptor: $0, size: size) } ?? base
}

/// Zero-allocation raw-byte glyph silhouette sampler for Stardust Drift transitions.
private enum GlyphDust {
    private final class PointBox {
        let points: [CGPoint]
        init(_ points: [CGPoint]) { self.points = points }
    }

    private static let cache: NSCache<NSString, PointBox> = {
        let cache = NSCache<NSString, PointBox>()
        cache.countLimit = 32
        return cache
    }()

    static func points(text: String, fontSize: Double, fontStyle: Int) -> [CGPoint] {
        let key = "\(fontSize)|\(fontStyle)|\(text)" as NSString
        if let saved = cache.object(forKey: key) { return saved.points }

        let font = makeNSFont(size: fontSize, style: fontStyle, weight: .medium)
        let size = (text as NSString).size(withAttributes: [.font: font])
        let width = min(2048, max(1, Int(ceil(size.width))))
        let height = max(1, Int(ceil(size.height)))
        guard let bitmap = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: width,
            pixelsHigh: height,
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: width * 4,
            bitsPerPixel: 32
        ),
        let context = NSGraphicsContext(bitmapImageRep: bitmap),
        let data = bitmap.bitmapData else { return [] }

        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = context
        (text as NSString).draw(at: .zero, withAttributes: [.font: font, .foregroundColor: NSColor.white])
        NSGraphicsContext.restoreGraphicsState()

        var samples: [CGPoint] = []
        samples.reserveCapacity(256)
        let rowBytes = bitmap.bytesPerRow
        for y in stride(from: 0, to: height, by: 2) {
            let rowOffset = y * rowBytes
            for x in stride(from: 0, to: width, by: 2) {
                if data[rowOffset + x * 4 + 3] > 80 {
                    samples.append(CGPoint(x: Double(x) - size.width / 2, y: Double(y) - size.height / 2))
                }
            }
        }
        let step = max(1, Int(ceil(Double(samples.count) / 160)))
        let result = stride(from: 0, to: samples.count, by: step).map { samples[$0] }
        cache.setObject(PointBox(result), forKey: key)
        return result
    }
}

// MARK: - Native 120fps ProMotion VSync CoreText Menu Bar Renderer

/// Hardware VSync-locked (up to 120fps ProMotion) CoreText + CoreGraphics renderer
/// featuring cached CTLine glyphs, Apple Music Sing long-note sustain bloom,
/// spring-damped active-glyph camera scrolling, and optical motion-blur transitions.
@MainActor final class LyricsCanvasView: NSView {
    private static let deviceRGB = CGColorSpaceCreateDeviceRGB()

    private struct MeasuredGlyph {
        let glyph: TimedGlyph
        let x: CGFloat
        let width: CGFloat
        let ctMedium: CTLine
        let ctBold: CTLine
    }

    private struct MeasuredLine {
        let key: String
        let line: LyricLine
        let glyphs: [MeasuredGlyph]
        let totalWidth: CGFloat
        let textHeight: CGFloat
        let ascent: CGFloat
    }

    private struct ExitingState {
        let measured: MeasuredLine?
        let titleFallback: String?
        let atlas: MetalLyricRenderer.LineAtlas?
        let baseX: CGFloat
        let baseY: CGFloat
        let position: TimeInterval
        let scrollOffset: CGFloat
        let startedAt: TimeInterval
        let duration: TimeInterval
    }

    private let model: LyricModel
    private let metalRenderer = MetalLyricRenderer()
    private var subscriptions = Set<AnyCancellable>()
    private var cachedLine: MeasuredLine?
    private var cachedAtlas: MetalLyricRenderer.LineAtlas?
    private var cachedTitleAtlas: MetalLyricRenderer.LineAtlas?
    private var cachedFontKey = ""
    private var cachedMediumFont: NSFont = makeNSFont(size: 13, style: 0, weight: .medium)
    private var cachedBoldFont: NSFont = makeNSFont(size: 13, style: 0, weight: .bold)
    private var lastLineIdentity = ""
    private var exiting: ExitingState?
    private var lastAtlasScale: CGFloat = 0

    // Hardware VSync display link (auto-stops when paused & settled for 0.0% idle CPU)
    private var displayLink: CVDisplayLink?
    private var isDisplayLinkRunning = false
    private var lastFrameUptime: TimeInterval = 0
    private var lastDrawUptime: TimeInterval = 0

    // Reusable Retina bitmap backing buffer -> assigned directly to layer.contents
    // Eliminates duplicate draw(_:) calls from NSStatusItem multi-display replicants.
    private var backingContext: CGContext?
    private var backingPixelSize: (w: Int, h: Int, scale: CGFloat) = (0, 0, 0)

    // 120fps spring physics state
    private var smoothScrollX: CGFloat = 0
    private var scrollVelocity: CGFloat = 0
    private var barHeights: [CGFloat] = [3.5, 5.5, 7.5, 5.5, 3.5]
    private var cursorCenterX: CGFloat = 0
    private var cursorHalfWidth: CGFloat = 0
    private var hasCursorInit = false

    // Preview-stage mode (reuses exact Metal GPU shader inside Control Studio!)
    private let isPreviewStage: Bool
    var previewDarkOverride: Bool? { didSet { renderFrame() } }
    private var previewLineToggle = false
    private var previewClockStart = ProcessInfo.processInfo.systemUptime
    private var lastObservedLineEffect: Int

    private static let previewDemoLines: [LyricLine] = {
        let phrases = ["把晚风写进今天的流光旋律", "让微光停在夜色温柔的眼睛里"]
        return phrases.enumerated().map { lineIdx, phrase in
            let chars = Array(phrase).map(String.init)
            let start = Double(lineIdx) * 4.4
            return LyricLine(
                id: 990 + lineIdx,
                start: start,
                duration: 4.4,
                glyphs: chars.enumerated().map { idx, ch in
                    TimedGlyph(text: ch, start: start + 0.16 + Double(idx) * 0.28, duration: idx == chars.count - 1 ? 0.85 : 0.34)
                }
            )
        }
    }()

    override var isFlipped: Bool { true }
    override var isOpaque: Bool { false }

    init(model: LyricModel, isPreviewStage: Bool = false, previewDarkOverride: Bool? = nil) {
        self.model = model
        self.isPreviewStage = isPreviewStage
        self.previewDarkOverride = previewDarkOverride
        self.lastObservedLineEffect = model.lineEffect
        super.init(frame: NSRect(x: 0, y: 0, width: model.maxWidth, height: NSStatusBar.system.thickness))
        wantsLayer = true
        layer?.contentsGravity = .resize
        setupDisplayLink()
        subscribe()
        updateDisplayLinkState()
        renderFrame()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    deinit {
        if let link = displayLink {
            CVDisplayLinkStop(link)
        }
    }

    override func layout() {
        super.layout()
        renderFrame()
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        renderFrame()
    }

    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        backingContext = nil
        cachedAtlas = nil
        cachedTitleAtlas = nil
        renderFrame()
    }

    private func ensureBackingContext() -> (ctx: CGContext, scale: CGFloat)? {
        let scale = window?.backingScaleFactor ?? NSScreen.main?.backingScaleFactor ?? 2.0
        let pw = max(1, Int(ceil(bounds.width * scale)))
        let ph = max(1, Int(ceil(bounds.height * scale)))
        if let ctx = backingContext, backingPixelSize == (pw, ph, scale) {
            return (ctx, scale)
        }
        guard let ctx = CGContext(
            data: nil,
            width: pw,
            height: ph,
            bitsPerComponent: 8,
            bytesPerRow: pw * 4,
            space: Self.deviceRGB,
            bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
        ) else { return nil }
        ctx.setShouldAntialias(true)
        ctx.setAllowsAntialiasing(true)
        ctx.setShouldSmoothFonts(true)
        ctx.setAllowsFontSubpixelPositioning(true)
        ctx.setShouldSubpixelPositionFonts(true)
        // Flip once to top-left logical points
        ctx.scaleBy(x: scale, y: scale)
        ctx.translateBy(x: 0, y: bounds.height)
        ctx.scaleBy(x: 1, y: -1)
        backingContext = ctx
        backingPixelSize = (pw, ph, scale)
        layer?.contentsScale = scale
        return (ctx, scale)
    }

    private func setupDisplayLink() {
        var link: CVDisplayLink?
        guard CVDisplayLinkCreateWithActiveCGDisplays(&link) == kCVReturnSuccess, let link else { return }
        CVDisplayLinkSetOutputHandler(link) { [weak self] _, _, _, _, _ in
            DispatchQueue.main.async {
                self?.handleVSyncTick()
            }
            return kCVReturnSuccess
        }
        displayLink = link
    }

    private func startDisplayLink() {
        guard !isDisplayLinkRunning, let link = displayLink else { return }
        if CVDisplayLinkStart(link) == kCVReturnSuccess {
            isDisplayLinkRunning = true
            lastFrameUptime = ProcessInfo.processInfo.systemUptime
        }
    }

    private func stopDisplayLink() {
        guard isDisplayLinkRunning, let link = displayLink else { return }
        CVDisplayLinkStop(link)
        isDisplayLinkRunning = false
    }

    private func updateDisplayLinkState() {
        let needsAnimation = isPreviewStage || (!model.isSuspended && (model.playback.isPlaying || exiting != nil))
        if needsAnimation {
            startDisplayLink()
        } else {
            stopDisplayLink()
        }
    }

    private func handleVSyncTick() {
        guard isDisplayLinkRunning else { return }
        let now = ProcessInfo.processInfo.systemUptime
        let fps = Double(max(30, model.targetFPS))
        let minDelta = (1.0 / fps) * 0.84
        guard now - lastDrawUptime >= minDelta else { return }

        if !isPreviewStage && !model.playback.isPlaying && exiting == nil {
            stopDisplayLink()
            return
        }

        lastDrawUptime = now
        renderFrame()
    }

    private func subscribe() {
        model.objectWillChange
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                guard let self else { return }
                if self.isPreviewStage && self.lastObservedLineEffect != self.model.lineEffect {
                    self.lastObservedLineEffect = self.model.lineEffect
                    // Immediately trigger a live line transition when user clicks a transition chip!
                    self.previewLineToggle.toggle()
                    self.previewClockStart = ProcessInfo.processInfo.systemUptime - (self.previewLineToggle ? 4.4 : 0.0)
                }
                self.renderFrame()
                self.updateDisplayLinkState()
            }
            .store(in: &subscriptions)
    }

    private func ensureFonts() {
        let key = "\(model.fontSize)|\(model.fontStyle)"
        guard cachedFontKey != key else { return }
        cachedFontKey = key
        cachedMediumFont = makeNSFont(size: model.fontSize, style: model.fontStyle, weight: .medium)
        cachedBoldFont = makeNSFont(size: model.fontSize, style: model.fontStyle, weight: .bold)
        cachedLine = nil
        cachedAtlas = nil
        cachedTitleAtlas = nil
    }

    private func measure(_ line: LyricLine) -> MeasuredLine {
        ensureFonts()
        let key = "\(model.playback.title)|\(line.id)|\(model.fontSize)|\(model.fontStyle)|\(line.text)"
        if let cachedLine, cachedLine.key == key {
            return cachedLine
        }
        let mediumAttrs: [NSAttributedString.Key: Any] = [
            .font: cachedMediumFont,
            NSAttributedString.Key(kCTForegroundColorFromContextAttributeName as String): true
        ]
        let boldAttrs: [NSAttributedString.Key: Any] = [
            .font: cachedBoldFont,
            NSAttributedString.Key(kCTForegroundColorFromContextAttributeName as String): true
        ]
        var cursor: CGFloat = 0
        var measuredGlyphs: [MeasuredGlyph] = []
        measuredGlyphs.reserveCapacity(line.glyphs.count)
        let ascent = cachedMediumFont.ascender
        let lineHeight = ceil(cachedMediumFont.ascender - cachedMediumFont.descender)

        for glyph in line.glyphs {
            let ctMedium = CTLineCreateWithAttributedString(NSAttributedString(string: glyph.text, attributes: mediumAttrs))
            let ctBold = CTLineCreateWithAttributedString(NSAttributedString(string: glyph.text, attributes: boldAttrs))
            let width = CGFloat(CTLineGetTypographicBounds(ctMedium, nil, nil, nil))
            measuredGlyphs.append(MeasuredGlyph(glyph: glyph, x: cursor, width: width, ctMedium: ctMedium, ctBold: ctBold))
            cursor += width
        }
        let result = MeasuredLine(key: key, line: line, glyphs: measuredGlyphs, totalWidth: cursor, textHeight: lineHeight, ascent: ascent)
        cachedLine = result
        return result
    }

    /// Computes camera scroll target that tracks the currently singing syllable around
    /// the golden focal zone (~40% across the bar) instead of robotic linear scrolling.
    private func targetScrollOffset(for measured: MeasuredLine, available: CGFloat, position: TimeInterval, reduceMotion: Bool) -> CGFloat {
        let overflow = max(0, measured.totalWidth - available + 14)
        guard overflow > 0 else { return 0 }
        if reduceMotion {
            let progress = min(1, max(0, (position - measured.line.start - 0.5) / max(0.3, measured.line.duration - 1.0)))
            return -overflow * (progress < 0.5 ? 0 : 1)
        }
        // Locate exact horizontal wavefront of the active syllable
        var activeX: CGFloat = 0
        var foundActive = false
        for item in measured.glyphs {
            let p = item.glyph.progress(at: position)
            if p < 1 {
                activeX = item.x + item.width * CGFloat(p)
                foundActive = true
                break
            }
        }
        if !foundActive { activeX = measured.totalWidth }
        let focalX = available * 0.42
        let desired = -(activeX - focalX)
        return min(0, max(-overflow, desired))
    }

    private func ensureLineAtlas(for measured: MeasuredLine, scale: CGFloat) -> MetalLyricRenderer.LineAtlas? {
        guard let metalRenderer else { return nil }
        let atlasKey = "\(measured.key)@\(scale)"
        if let cachedAtlas, cachedAtlas.key == atlasKey {
            return cachedAtlas
        }
        let entries = measured.glyphs.map { (x: $0.x, width: $0.width, ctMedium: $0.ctMedium, ctBold: $0.ctBold) }
        let atlas = metalRenderer.buildLineAtlas(
            key: atlasKey,
            glyphs: entries,
            totalWidth: measured.totalWidth,
            textHeight: measured.textHeight,
            ascent: measured.ascent,
            scale: scale
        )
        cachedAtlas = atlas
        return atlas
    }

    private func ensureTitleAtlas(title: String, scale: CGFloat) -> MetalLyricRenderer.LineAtlas? {
        guard let metalRenderer else { return nil }
        let key = "TITLE|\(title)|\(cachedFontKey)@\(scale)"
        if let cachedTitleAtlas, cachedTitleAtlas.key == key {
            return cachedTitleAtlas
        }
        let atlas = metalRenderer.buildTitleAtlas(key: key, title: title, font: cachedMediumFont, scale: scale)
        cachedTitleAtlas = atlas
        return atlas
    }

    /// Updates 120fps spring-smoothed 5-band heights from real CoreAudio FFT (with seamless KRC fallback).
    private func updateSpectrumBars(phase: Double, dt: TimeInterval, reduceMotion: Bool) -> Float {
        let audio = model.audioSpectrum.latestFrame(now: ProcessInfo.processInfo.systemUptime)
        let energy: Double = audio.isLive ? Double(audio.energy) : model.rhythmicEnergy(at: phase)
        let fallbackHeights: [CGFloat] = [3.5, 6.2, 8.6, 6.0, 3.5]

        if !model.playback.isPlaying {
            let decay = CGFloat(min(1.0, dt * 14.0))
            for i in 0..<5 { barHeights[i] += (2.4 - barHeights[i]) * decay }
            return 0
        }

        if audio.isLive && !reduceMotion {
            let b: [Float] = [audio.bands.0, audio.bands.1, audio.bands.2, audio.bands.3, audio.bands.4]
            let bellWeights: [CGFloat] = [0.76, 0.94, 1.0, 0.92, 0.74]
            let attack = CGFloat(min(1.0, dt * 32.0))
            let release = CGFloat(min(1.0, dt * 11.0))
            for i in 0..<5 {
                let target = 2.3 + CGFloat(b[i]) * 8.4 * bellWeights[i]
                let rate = target > barHeights[i] ? attack : release
                barHeights[i] += (target - barHeights[i]) * rate
            }
            return audio.energy
        }

        // Graceful KRC rhythmic cadence fallback when real audio capture is disabled or unauthorized
        let rates: [Double] = [2.4, 3.3, 4.1, 2.9, 2.1]
        let offsets: [Double] = [0.2, 1.3, 2.4, 3.6, 4.7]
        let bellWeights: [Double] = [0.58, 0.88, 1.0, 0.84, 0.54]
        let speedScale = 0.78 + energy * 0.80
        let lerpFactor = CGFloat(min(1.0, dt * 18.0))
        for i in 0..<5 {
            let target: CGFloat
            if reduceMotion {
                target = fallbackHeights[i]
            } else {
                let w1 = (sin(phase * rates[i] * speedScale + offsets[i]) + 1) * 0.5
                let w2 = (sin(phase * (rates[i] * 1.65) + offsets[i] * 0.7) + 1) * 0.5
                let maxH = 3.0 + (7.4 * bellWeights[i] * (0.45 + 0.55 * energy))
                target = CGFloat(2.3 + (w1 * 0.7 + w2 * 0.3) * maxH)
            }
            barHeights[i] += (target - barHeights[i]) * lerpFactor
        }
        return Float(energy)
    }

    private func renderFrame() {
        guard bounds.width > 1, bounds.height > 1 else { return }
        ensureFonts()

        let nowUptime = ProcessInfo.processInfo.systemUptime
        let dt = min(1.0 / 24.0, max(1.0 / 240.0, nowUptime - lastFrameUptime))
        lastFrameUptime = nowUptime

        let scale = window?.backingScaleFactor ?? NSScreen.main?.backingScaleFactor ?? 2.0
        if lastAtlasScale != scale {
            lastAtlasScale = scale
            cachedAtlas = nil
            cachedTitleAtlas = nil
        }

        let isLight: Bool = if let darkOverride = previewDarkOverride {
            !darkOverride
        } else {
            effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .aqua
        }
        let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        let colors = paletteRGBColors(model.palette, lightAppearance: isLight)

        let useDemoPreview = isPreviewStage && !(model.playback.isPlaying && model.line != nil)
        let position: TimeInterval
        let currentLine: LyricLine?
        let currentIdentity: String
        let effectivePlaying: Bool
        if useDemoPreview {
            let elapsed = (nowUptime - previewClockStart).truncatingRemainder(dividingBy: 8.8)
            position = elapsed < 0 ? elapsed + 8.8 : elapsed
            let demoLine = position < 4.4 ? Self.previewDemoLines[0] : Self.previewDemoLines[1]
            currentLine = demoLine
            currentIdentity = "PREVIEW|\(demoLine.id)"
            effectivePlaying = true
        } else {
            position = model.smoothLyricPosition(at: nowUptime)
            currentLine = model.line(at: position)
            currentIdentity = model.playback.title + "|" + (currentLine.map { String($0.id) } ?? "title")
            effectivePlaying = model.playback.isPlaying
        }

        let showIndicator = model.menuBarIndicator != 2
        let horizontalPadding: CGFloat = 8
        let iconWidth: CGFloat = showIndicator ? 14 : 0
        let iconSpacing: CGFloat = showIndicator ? 6 : 0
        let leftInset = horizontalPadding + iconWidth + iconSpacing
        let rightInset = showIndicator ? (horizontalPadding + 6) : horizontalPadding
        let lyricRect = CGRect(
            x: leftInset,
            y: 0,
            width: max(10, bounds.width - leftInset - rightInset),
            height: bounds.height
        )

        let audioEnergy = updateSpectrumBars(phase: position, dt: dt, reduceMotion: reduceMotion)

        if !lastLineIdentity.isEmpty && lastLineIdentity != currentIdentity {
            let duration: TimeInterval = {
                if reduceMotion { return 0.16 }
                switch model.lineEffect {
                case 0: return 0.42 // 焦外上浮
                case 1: return 0.62 // 星尘消散
                case 2: return 0.56 // 薄雾溶解
                case 3: return 0.52 // 光幕揭晓
                case 4: return 0.56 // 涟漪折射
                case 5: return 0.58 // 墨韵渐显
                case 6: return 0.42 // 棱镜转场
                case 7: return 0.48 // 呼吸景深
                default: return 0.44
                }
            }()
            let prevMeasured = cachedLine
            let prevAtlas = prevMeasured != nil ? cachedAtlas : cachedTitleAtlas
            let prevBaseX: CGFloat
            let prevBaseY: CGFloat
            if let pm = prevMeasured {
                let ov = pm.totalWidth + 8 > lyricRect.width
                prevBaseX = (ov ? lyricRect.minX + smoothScrollX : lyricRect.midX - pm.totalWidth / 2) - 6
                prevBaseY = lyricRect.midY - pm.textHeight / 2 - 6
            } else if let pa = prevAtlas {
                prevBaseX = lyricRect.midX - pa.compactWidth / 2
                prevBaseY = lyricRect.midY - pa.compactHeight / 2
            } else {
                prevBaseX = lyricRect.minX
                prevBaseY = 0
            }
            exiting = ExitingState(
                measured: prevMeasured,
                titleFallback: prevMeasured == nil ? model.playback.title : nil,
                atlas: prevAtlas,
                baseX: prevBaseX,
                baseY: prevBaseY,
                position: position,
                scrollOffset: smoothScrollX,
                startedAt: nowUptime,
                duration: duration
            )
            smoothScrollX = 0
            scrollVelocity = 0
            startDisplayLink()
        }
        lastLineIdentity = currentIdentity

        var transitionT: CGFloat = 1
        if let exitingState = exiting {
            let elapsed = nowUptime - exitingState.startedAt
            if elapsed >= exitingState.duration {
                exiting = nil
                transitionT = 1
            } else {
                transitionT = CGFloat(max(0, min(1, elapsed / exitingState.duration)))
            }
        }
        let easedIn = 1 - pow(1 - transitionT, 3.4)

        let currentMeasured = currentLine.map { measure($0) }
        if let measured = currentMeasured {
            let targetScroll = targetScrollOffset(for: measured, available: lyricRect.width, position: position, reduceMotion: reduceMotion)
            if reduceMotion {
                smoothScrollX = targetScroll
                scrollVelocity = 0
            } else {
                let stiffness: CGFloat = 34.0
                let damping: CGFloat = 11.8
                let force = (targetScroll - smoothScrollX) * stiffness
                scrollVelocity += (force - scrollVelocity * damping) * CGFloat(dt)
                smoothScrollX += scrollVelocity * CGFloat(dt)
                if abs(targetScroll - smoothScrollX) < 0.08 && abs(scrollVelocity) < 0.4 {
                    smoothScrollX = targetScroll
                    scrollVelocity = 0
                }
            }
        } else {
            smoothScrollX = 0
            scrollVelocity = 0
        }

        // Primary GPU Path: Custom Metal Liquid Refraction + True GPU Gaussian Blur-to-Focus
        if let metalRenderer {
            let activeAtlas: MetalLyricRenderer.LineAtlas?
            let baseX: CGFloat
            let baseY: CGFloat
            var wavefrontX: CGFloat = -999
            var gpuGlyphs: [MetalGlyphGPU] = []

            let motionStyle = model.motionStyle
            let isPureTone = model.palette >= 10
            let strength: Double = [0.65, 1.0, 1.38][min(2, max(0, model.motionIntensity))]
            let phase = reduceMotion ? 0 : position * 0.24

            if let measured = currentMeasured, let atlas = ensureLineAtlas(for: measured, scale: scale) {
                activeAtlas = atlas
                let overflows = measured.totalWidth + 8 > lyricRect.width
                let textLeft = overflows ? lyricRect.minX + smoothScrollX : lyricRect.midX - measured.totalWidth / 2
                baseX = textLeft - atlas.padding
                baseY = lyricRect.midY - measured.textHeight / 2 - atlas.padding
                let totalW = max(1, measured.totalWidth)

                // Compute continuous floating-point active glyph index for inter-character choreography
                // (elastic kerning, longitudinal wave, slope shear, and audio beat repulsion).
                var activeIndexFloat: Double = -2.0
                var foundActiveIdx = false
                for (i, item) in measured.glyphs.enumerated() {
                    let p = item.glyph.progress(at: position)
                    if p < 1.0 {
                        activeIndexFloat = Double(i) + p
                        foundActiveIdx = true
                        break
                    }
                }
                if !foundActiveIdx, !measured.glyphs.isEmpty {
                    activeIndexFloat = Double(measured.glyphs.count - 1) + 0.85
                }

                var activeCursorTargetX: CGFloat?
                var activeCursorTargetHalfW: CGFloat = 0
                let audioE = Double(audioEnergy)

                let cappedCount = min(MetalLyricRenderer.maxGlyphs, min(measured.glyphs.count, atlas.glyphAtlasCenters.count))
                gpuGlyphs.reserveCapacity(cappedCount)
                for index in 0..<cappedCount {
                    let item = measured.glyphs[index]
                    let g = item.glyph
                    let p = g.progress(at: position)
                    let bell = smoothBell(g, at: position, reduceMotion: reduceMotion)
                    let focus = focusEnvelope(g, at: position, reduceMotion: reduceMotion)
                    let wave = waveEnvelope(g, at: position, reduceMotion: reduceMotion)
                    let signedDist = Double(index) - activeIndexFloat

                    // Tasteful Long-Note Sustain Bloom
                    let sustain: Double = (model.spotlightGlow && !reduceMotion && g.duration >= 0.42 && bell > 0)
                        ? bell * min(1.0, (g.duration - 0.34) / 0.70)
                        : 0

                    var xShift: Double = 0.0
                    var scaleX: Double = 1.0
                    var scaleY: Double = 1.0
                    var yLift: Double = 0.0
                    var shear: Double = 0.0
                    var gAlpha: Double = 1.0
                    var boldBlend: Double = 0.0
                    var glyphBlur: Double = 0.0
                    var sheenBoost: Double = 0.0

                    if !reduceMotion {
                        switch motionStyle {
                        case 0:
                            // 行云流现 (Kinetic Flow Reveal): glyphs emerge sequentially just ahead of voice
                            // with forward calligraphic lean, horizontal slide-in, and focus-in!
                            let leadWindow = 0.62
                            let timeUntil = g.start - position
                            let rawReveal = min(1.0, max(0.0, 1.0 - timeUntil / leadWindow))
                            let eased = 1.0 - pow(1.0 - rawReveal, 3.0)
                            gAlpha = eased
                            xShift = (1.0 - eased) * 8.5 * strength
                            yLift = (1.0 - eased) * 2.2 - 0.45 * bell
                            shear = -(1.0 - eased) * 0.24 * strength - 0.08 * bell * strength
                            glyphBlur = (1.0 - eased) * 2.2
                            let sc = 0.94 + 0.06 * eased + 0.03 * bell
                            scaleX = sc; scaleY = sc

                        case 1:
                            // 呼吸字距 (Cinema Tracking Breath): neighbors physically part to frame active glyph
                            // while camera racks GPU focus sharply onto the singing syllable!
                            let repel = exp(-(signedDist * signedDist) / 4.2)
                            let dir: Double = signedDist == 0 ? 0 : (signedDist > 0 ? 1.0 : -1.0)
                            let sustainSpread = 1.0 + 0.55 * sustain
                            xShift = dir * (signedDist > 0 ? 2.8 : 2.3) * repel * min(1.0, abs(signedDist)) * strength * sustainSpread
                            let minFocusA = max(0.42, 0.66 - 0.14 * strength)
                            gAlpha = minFocusA + (1.0 - minFocusA) * focus
                            let sc = 1.0 + 0.085 * strength * focus
                            scaleX = sc; scaleY = sc
                            yLift = -0.55 * strength * focus
                            let baseDefocus = p >= 0.999 ? 0.45 : 1.25
                            glyphBlur = baseDefocus * (1.0 - focus) * (0.75 + 0.25 * strength)

                        case 2:
                            // 行草风骨 (Calligraphic Momentum): song cadence speed drives italic lean & brush weight!
                            let cadence = min(1.65, max(0.45, 0.42 / max(0.14, g.duration)))
                            let strike = (p > 0 && p < 1) ? sin(p * .pi) * (1.0 - 0.30 * p) : 0
                            shear = -0.26 * cadence * strength * strike - 0.06 * bell * cadence
                            boldBlend = min(0.88, focus * strength * 0.92)
                            let sc = 1.0 + 0.045 * focus * strength
                            scaleX = sc; scaleY = sc
                            yLift = -0.50 * strike * cadence
                            if p > 0.001 && p < 0.999 {
                                glyphBlur = (1.0 - p) * 1.45
                            }

                        case 3:
                            // 琉璃翻折 (3D Kinetic Flip): optical glass tile smoothly flips along Y-axis with specular flash!
                            if p > 0.001 && p < 0.78 {
                                let flipT = p / 0.78
                                let turn = sin(flipT * .pi)
                                let theta = turn * (0.96 * min(1.25, strength))
                                scaleX = max(0.28, cos(theta))
                                scaleY = 1.0 + 0.055 * turn
                                yLift = -1.1 * turn
                                shear = -0.10 * sin(flipT * .pi * 2.0) * 0.5
                                sheenBoost = turn * turn * 0.36
                                glyphBlur = turn * 0.75
                            } else if p >= 0.78 {
                                let settle = bell * 0.03
                                scaleX = 1.0 + settle; scaleY = 1.0 + settle
                            }

                        case 4:
                            // 潮汐画卷 (Tidal Scroll): vertical bottom-to-top tide rise + gentle scroll unfurl!
                            if p <= 0.001 {
                                let ahead = min(1.0, max(0.0, (g.start - position) / 1.2))
                                yLift = 1.6 * ahead
                                glyphBlur = 0.55 * ahead
                                gAlpha = 0.85 - 0.30 * ahead
                            } else {
                                yLift = -1.05 * strength * bell
                                let sc = 1.0 + 0.038 * strength * bell
                                scaleX = sc; scaleY = sc
                                if p >= 0.999 {
                                    // Far past glyphs soften subtly so the rising tide crest leads the eye
                                    let age = min(1.0, max(0.0, (position - (g.start + g.duration)) / 2.2))
                                    gAlpha = 1.0 - 0.24 * age
                                }
                            }

                        case 5:
                            // 引力纵波 (Magnetic Ripple): 3D ocean swell = vertical arc + longitudinal kerning + slope shear!
                            let env = exp(-(signedDist * signedDist) / 4.8)
                            yLift = -2.75 * strength * wave
                            let sc = 1.0 + 0.062 * strength * wave
                            scaleX = sc; scaleY = sc
                            // Longitudinal accordion compression/stretch along X + wave-slope lean!
                            xShift = signedDist * 1.15 * env * strength
                            shear = signedDist * 0.095 * env * strength

                        case 6:
                            // 剧场光针 (Stage Cursor): dramatic followspot chiaroscuro + 120fps gliding hairline needle!
                            let minSpotA = max(0.24, 0.44 - 0.10 * strength)
                            gAlpha = minSpotA + (1.0 - minSpotA) * focus
                            let sc = 1.0 + 0.052 * strength * focus
                            scaleX = sc; scaleY = sc
                            yLift = -0.65 * strength * focus

                        case 7:
                            // 声浪共鸣 (Audio Resonance): real KuGou FFT drives active bloom + neighbor acoustic push!
                            let drive = 0.22 + 0.98 * audioE
                            let sc = 1.0 + 0.095 * drive * strength * bell
                            scaleX = sc; scaleY = sc
                            yLift = -2.15 * drive * strength * bell
                            sheenBoost = 0.26 * audioE * bell
                            // Acoustic shockwave subtly parts adjacent characters on beats!
                            let pushEnv = exp(-(signedDist * signedDist) / 3.6)
                            let dir: Double = signedDist == 0 ? 0 : (signedDist > 0 ? 1.0 : -1.0)
                            xShift = dir * 2.2 * audioE * pushEnv * min(1.0, abs(signedDist)) * strength

                        default:
                            break
                        }

                        if sustain > 0.02 {
                            scaleX += 0.040 * sustain
                            scaleY += 0.040 * sustain
                            yLift -= 0.78 * sustain
                        }
                    }

                    let screenCenterX = textLeft + item.x + item.width * 0.5 + CGFloat(xShift)
                    if wavefrontX < -500 && p > 0 && p < 1 {
                        wavefrontX = screenCenterX - item.width * 0.5 + item.width * CGFloat(p)
                        activeCursorTargetX = screenCenterX
                        activeCursorTargetHalfW = max(4.5, item.width * 0.44)
                    }

                    var normPos = (item.x + item.width / 2) / totalW
                    if !isPureTone && !reduceMotion && (motionStyle == 0 || motionStyle == 5) {
                        normPos = min(1, max(0, normPos + CGFloat(0.24 * sin(phase + Double(index) * 0.14))))
                    }
                    let rgb = sampleRGBGradient(colors, at: normPos)

                    gpuGlyphs.append(MetalGlyphGPU(
                        layoutAndAtlas: SIMD4<Float>(Float(screenCenterX), Float(item.width * 0.5), Float(atlas.glyphAtlasCenters[index]), Float(p)),
                        transformA: SIMD4<Float>(Float(scaleX), Float(scaleY), Float(yLift), Float(shear)),
                        transformB: SIMD4<Float>(Float(gAlpha), Float(boldBlend), Float(glyphBlur), Float(sustain)),
                        colorAndExtras: SIMD4<Float>(Float(rgb.r), Float(rgb.g), Float(rgb.b), Float(sheenBoost))
                    ))
                }

                // Smooth 120fps spring tracking for Stage Cursor (style 6)
                if let targetCX = activeCursorTargetX {
                    if !hasCursorInit || abs(targetCX - cursorCenterX) > lyricRect.width * 0.65 {
                        cursorCenterX = targetCX
                        cursorHalfWidth = activeCursorTargetHalfW
                        hasCursorInit = true
                    } else {
                        let follow = CGFloat(min(1.0, dt * 22.0))
                        cursorCenterX += (targetCX - cursorCenterX) * follow
                        cursorHalfWidth += (activeCursorTargetHalfW - cursorHalfWidth) * follow
                    }
                } else if let last = measured.glyphs.last, last.glyph.progress(at: position) >= 0.999 {
                    let targetCX = textLeft + last.x + last.width * 0.5
                    cursorCenterX += (targetCX - cursorCenterX) * CGFloat(min(1.0, dt * 16.0))
                    cursorHalfWidth += (max(4.5, last.width * 0.44) - cursorHalfWidth) * CGFloat(min(1.0, dt * 16.0))
                    hasCursorInit = true
                } else {
                    hasCursorInit = false
                    cursorHalfWidth = 0
                }
            } else {
                activeAtlas = ensureTitleAtlas(title: model.playback.title, scale: scale)
                let atlasW = activeAtlas?.compactWidth ?? 0
                let atlasH = activeAtlas?.compactHeight ?? 0
                baseX = (atlasW - 12 > lyricRect.width) ? (lyricRect.minX - 6) : (lyricRect.midX - atlasW / 2)
                baseY = lyricRect.midY - atlasH / 2
                hasCursorInit = false
                cursorHalfWidth = 0
            }

            let needsEdgeFade = (currentMeasured.map { $0.totalWidth + 8 > lyricRect.width } ?? false)
                || (exiting?.measured.map { $0.totalWidth + 8 > lyricRect.width } ?? false)

            let easeOut = 1 - pow(1 - transitionT, 2.8)
            let exitAlpha: CGFloat = exiting == nil ? 0 : max(0, 1 - easeOut)
            let exitTravel: CGFloat = reduceMotion ? 0 : (model.lineEffect == 2 ? -3.6 : -6.0)
            let exitOffsetY: CGFloat = exiting == nil ? 0 : easeOut * exitTravel
            let exitScale: CGFloat = (exiting == nil || reduceMotion) ? 1 : (1 - 0.042 * easeOut)
            let exitBlur: CGFloat = (exiting == nil || reduceMotion) ? 0 : easeOut * (model.lineEffect == 2 ? 3.2 : 2.4)

            let enterAlpha: CGFloat = exiting == nil ? 1 : easedIn
            let enterOffsetY: CGFloat = (exiting == nil || reduceMotion) ? 0 : (1 - easedIn) * 6.0
            let enterScale: CGFloat = (exiting == nil || reduceMotion) ? 1 : (0.965 + 0.035 * easedIn)
            let enterBlur: CGFloat = (exiting == nil || reduceMotion) ? 0 : (1 - easedIn) * 2.2

            let p0 = colors.first ?? RGBColor(r: 1, g: 1, b: 1)
            let p1 = colors.count > 1 ? colors[1] : p0
            let p2 = colors.last ?? p1
            let unsungBaseAlpha: Float = isLight ? 0.34 : 0.38
            let vinylAngle: Float = (effectivePlaying && !reduceMotion) ? Float(position * 1.15) : 0

            let currentW = Float(gpuGlyphs.isEmpty ? (activeAtlas?.compactWidth ?? 0) : (activeAtlas?.atlasWidth ?? 0))
            let currentH = Float(gpuGlyphs.isEmpty ? (activeAtlas?.compactHeight ?? 0) : (activeAtlas?.atlasHeight ?? 0))

            let uniforms = MetalLyricUniforms(
                viewSizeAndScale: SIMD4<Float>(Float(bounds.width), Float(bounds.height), Float(scale), Float(nowUptime.truncatingRemainder(dividingBy: 3600))),
                lyricBounds: SIMD4<Float>(Float(lyricRect.minX), Float(lyricRect.maxX), needsEdgeFade ? 1 : 0, isLight ? 1 : 0),
                currentMetrics: SIMD4<Float>(currentW, currentH, Float(baseX), Float(baseY)),
                currentAnim: SIMD4<Float>(Float(enterAlpha), Float(enterOffsetY), Float(enterScale), Float(enterBlur)),
                exitingMetrics: SIMD4<Float>(Float(exiting?.atlas?.compactWidth ?? 0), Float(exiting?.atlas?.compactHeight ?? 0), Float(exiting?.baseX ?? 0), Float(exiting?.baseY ?? 0)),
                exitingAnim: SIMD4<Float>(Float(exitAlpha), Float(exitOffsetY), Float(exitScale), Float(exitBlur)),
                wavefrontAndEffects: SIMD4<Float>(Float(wavefrontX), model.spotlightGlow ? 1 : 0, model.liquidRefraction ? 1 : 0, Float(model.lineEffect)),
                indicatorParams: SIMD4<Float>(Float(model.menuBarIndicator), effectivePlaying ? 1 : 0, Float(horizontalPadding + iconWidth / 2), audioEnergy),
                audioBands03: SIMD4<Float>(Float(barHeights[0]), Float(barHeights[1]), Float(barHeights[2]), Float(barHeights[3])),
                audioBand4AndCounts: SIMD4<Float>(Float(barHeights[4]), Float(gpuGlyphs.count), exiting?.atlas != nil ? 1 : 0, reduceMotion ? 1 : 0),
                palette0: SIMD4<Float>(Float(p0.r), Float(p0.g), Float(p0.b), unsungBaseAlpha),
                palette1: SIMD4<Float>(Float(p1.r), Float(p1.g), Float(p1.b), Float(motionStyle)),
                palette2: SIMD4<Float>(Float(p2.r), Float(p2.g), Float(p2.b), vinylAngle),
                dustParams: SIMD4<Float>(Float(transitionT), Float(cursorCenterX), Float(hasCursorInit ? cursorHalfWidth : 0), Float(strength))
            )

            if let surface = metalRenderer.render(
                viewWidth: bounds.width,
                viewHeight: bounds.height,
                scale: scale,
                uniforms: uniforms,
                glyphs: gpuGlyphs,
                currentAtlas: activeAtlas,
                exitingAtlas: exiting?.atlas
            ) {
                CATransaction.begin()
                CATransaction.setDisableActions(true)
                layer?.contentsScale = scale
                layer?.contents = surface
                CATransaction.commit()
                if !isPreviewStage && !model.playback.isPlaying && exiting == nil {
                    stopDisplayLink()
                }
                return
            }
        }

        // Software CoreGraphics fallback (only used if Metal device is unavailable)
        guard let (ctx, cgScale) = ensureBackingContext() else { return }
        ctx.clear(bounds)

        if showIndicator {
            let indicatorRect = CGRect(x: horizontalPadding, y: (bounds.height - 13) / 2, width: iconWidth, height: 13)
            if model.menuBarIndicator == 1 {
                drawMiniVinyl(in: ctx, rect: indicatorRect, colors: colors, phase: position, reduceMotion: reduceMotion)
            } else {
                drawOrganicWave(in: ctx, rect: indicatorRect, colors: colors, phase: position, energy: Double(audioEnergy), dt: dt, reduceMotion: reduceMotion)
            }
        }

        let needsEdgeFade = (currentMeasured.map { $0.totalWidth + 8 > lyricRect.width } ?? false)
            || (exiting?.measured.map { $0.totalWidth + 8 > lyricRect.width } ?? false)

        ctx.saveGState()
        ctx.clip(to: lyricRect)
        if needsEdgeFade {
            ctx.beginTransparencyLayer(in: lyricRect, auxiliaryInfo: nil)
        }

        if let exitingState = exiting {
            drawExiting(exitingState, progress: transitionT, in: ctx, lyricRect: lyricRect, colors: colors, isLight: isLight, reduceMotion: reduceMotion)
        }

        let enterAlpha: CGFloat = exiting == nil ? 1 : easedIn
        let enterOffsetY: CGFloat = (exiting == nil || reduceMotion) ? 0 : (1 - easedIn) * 5.8
        let enterScale: CGFloat = (exiting == nil || reduceMotion) ? 1 : (0.95 + 0.05 * easedIn)
        if let measured = currentMeasured {
            drawKaraokeLine(
                measured,
                position: position,
                scrollOffset: smoothScrollX,
                verticalShift: enterOffsetY,
                lineScale: enterScale,
                overallAlpha: enterAlpha,
                in: ctx,
                lyricRect: lyricRect,
                colors: colors,
                isLight: isLight,
                reduceMotion: reduceMotion
            )
        } else {
            drawTitleFallback(
                model.playback.title,
                verticalShift: enterOffsetY,
                alpha: enterAlpha,
                in: ctx,
                lyricRect: lyricRect
            )
        }

        if needsEdgeFade {
            applyHorizontalEdgeFade(in: ctx, rect: lyricRect, leadingFade: 9, trailingFade: 13)
            ctx.endTransparencyLayer()
        }
        ctx.restoreGState()

        if let image = ctx.makeImage() {
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            layer?.contentsScale = cgScale
            layer?.contents = image
            CATransaction.commit()
        }

        if !model.playback.isPlaying && exiting == nil {
            stopDisplayLink()
        }
    }

    private func drawOrganicWave(in ctx: CGContext, rect: CGRect, colors: [RGBColor], phase: Double, energy: Double, dt: TimeInterval, reduceMotion: Bool) {
        let primary = colors.first?.nsColor ?? NSColor.labelColor

        if model.playback.isPlaying {
            let count = 5
            let barWidth: CGFloat = 1.5
            let spacing: CGFloat = 1.3
            let totalWidth = barWidth * CGFloat(count) + spacing * CGFloat(count - 1)
            let startX = rect.midX - totalWidth / 2
            let rates: [Double] = [2.4, 3.3, 4.1, 2.9, 2.1]
            let offsets: [Double] = [0.2, 1.3, 2.4, 3.6, 4.7]
            let bellWeights: [Double] = [0.55, 0.88, 1.0, 0.84, 0.52]
            let fallbackHeights: [CGFloat] = [3.5, 6.5, 9.0, 6.0, 3.5]
            let speedScale = 0.78 + energy * 0.85
            let lerpFactor = CGFloat(min(1.0, dt * 18.0))

            ctx.saveGState()
            for i in 0..<count {
                let targetH: CGFloat
                if reduceMotion {
                    targetH = fallbackHeights[i]
                } else {
                    let w1 = (sin(phase * rates[i] * speedScale + offsets[i]) + 1) * 0.5
                    let w2 = (sin(phase * (rates[i] * 1.7) + offsets[i] * 0.7) + 1) * 0.5
                    let combined = w1 * 0.7 + w2 * 0.3
                    let maxH = 3.2 + (8.0 * bellWeights[i] * (0.42 + 0.58 * energy))
                    targetH = CGFloat(2.3 + combined * maxH)
                }
                barHeights[i] += (targetH - barHeights[i]) * lerpFactor
                let height = barHeights[i]
                let barRect = CGRect(
                    x: startX + CGFloat(i) * (barWidth + spacing),
                    y: rect.midY - height / 2,
                    width: barWidth,
                    height: height
                )
                let t = CGFloat(i) / CGFloat(count - 1)
                let rgb = sampleRGBGradient(colors, at: t)
                let alpha = 0.72 + 0.28 * CGFloat(bellWeights[i])
                ctx.setFillColor(rgb.nsColor.withAlphaComponent(alpha).cgColor)
                let path = CGPath(roundedRect: barRect, cornerWidth: barWidth / 2, cornerHeight: barWidth / 2, transform: nil)
                ctx.addPath(path)
                ctx.fillPath()
            }
            ctx.restoreGState()
        } else {
            let h: CGFloat = 7.6
            let w: CGFloat = 6.0
            let x = rect.midX - w / 2 + 0.5
            let y = rect.midY - h / 2
            ctx.saveGState()
            ctx.setFillColor(primary.withAlphaComponent(0.72).cgColor)
            ctx.beginPath()
            ctx.move(to: CGPoint(x: x, y: y))
            ctx.addLine(to: CGPoint(x: x + w, y: y + h / 2))
            ctx.addLine(to: CGPoint(x: x, y: y + h))
            ctx.closePath()
            ctx.fillPath()
            ctx.restoreGState()
        }
    }

    private func drawMiniVinyl(in ctx: CGContext, rect: CGRect, colors: [RGBColor], phase: Double, reduceMotion: Bool) {
        let size: CGFloat = 13.0
        let cx = rect.midX
        let cy = rect.midY
        let r = size / 2
        let primary = colors.first?.nsColor ?? NSColor.labelColor
        let angle: CGFloat = (model.playback.isPlaying && !reduceMotion) ? CGFloat(phase * 1.15) : 0

        ctx.saveGState()
        ctx.translateBy(x: cx, y: cy)
        ctx.rotate(by: angle)

        ctx.setFillColor(NSColor(white: 0.12, alpha: 0.92).cgColor)
        ctx.fillEllipse(in: CGRect(x: -r, y: -r, width: size, height: size))

        ctx.setStrokeColor(NSColor.white.withAlphaComponent(0.32).cgColor)
        ctx.setLineWidth(1.0)
        ctx.addArc(center: .zero, radius: r - 1.7, startAngle: 0.3, endAngle: 1.35, clockwise: false)
        ctx.strokePath()
        ctx.addArc(center: .zero, radius: r - 1.7, startAngle: .pi + 0.3, endAngle: .pi + 1.35, clockwise: false)
        ctx.strokePath()

        let labelR = r * 0.44
        ctx.setFillColor(primary.cgColor)
        ctx.fillEllipse(in: CGRect(x: -labelR, y: -labelR, width: labelR * 2, height: labelR * 2))

        ctx.setFillColor(NSColor.black.withAlphaComponent(0.75).cgColor)
        ctx.fillEllipse(in: CGRect(x: -1.0, y: -1.0, width: 2.0, height: 2.0))

        ctx.setStrokeColor(NSColor.white.withAlphaComponent(0.24).cgColor)
        ctx.setLineWidth(0.5)
        ctx.strokeEllipse(in: CGRect(x: -r + 0.25, y: -r + 0.25, width: size - 0.5, height: size - 0.5))
        ctx.restoreGState()
    }

    private func drawExiting(
        _ exitingState: ExitingState,
        progress t: CGFloat,
        in ctx: CGContext,
        lyricRect: CGRect,
        colors: [RGBColor],
        isLight: Bool,
        reduceMotion: Bool
    ) {
        let easeOut = 1 - pow(1 - t, 2.5)
        let alpha = max(0, 1 - easeOut)

        if let measured = exitingState.measured {
            if model.lineEffect == 1 && !reduceMotion {
                let textAlpha = max(0, 1 - t * 1.65)
                if textAlpha > 0.01 {
                    drawKaraokeLine(
                        measured,
                        position: exitingState.position,
                        scrollOffset: exitingState.scrollOffset,
                        verticalShift: -t * 1.4,
                        lineScale: 1,
                        overallAlpha: textAlpha,
                        in: ctx,
                        lyricRect: lyricRect,
                        colors: colors,
                        isLight: isLight,
                        reduceMotion: true
                    )
                }
                let points = GlyphDust.points(text: measured.line.text, fontSize: model.fontSize, fontStyle: model.fontStyle)
                let overflows = measured.totalWidth + 8 > lyricRect.width
                let centerX = overflows
                    ? lyricRect.minX + measured.totalWidth / 2 + exitingState.scrollOffset
                    : lyricRect.midX
                let centerY = lyricRect.midY
                let particleColor = (colors.first ?? RGBColor(r: 1, g: 1, b: 1)).nsColor
                let dustAlpha = CGFloat(pow(sin(Double(t) * .pi), 0.85) * 0.82)
                if dustAlpha > 0.01 {
                    ctx.saveGState()
                    ctx.setFillColor(particleColor.withAlphaComponent(dustAlpha).cgColor)
                    for (idx, pt) in points.enumerated() {
                        let seed = CGFloat((idx * 73 + 19) % 101) / 100
                        let px = centerX + pt.x + (seed - 0.5) * 14 * t
                        let py = centerY + pt.y - (1.8 + seed * 5.2) * t
                        let r = (0.45 + seed * 0.45) * (1 - t * 0.45)
                        ctx.fillEllipse(in: CGRect(x: px - r, y: py - r, width: r * 2, height: r * 2))
                    }
                    ctx.restoreGState()
                }
            } else {
                // Optical motion-blur Silk Glide (0) or Mist Dissolve (2)
                let travel: CGFloat = reduceMotion ? 0 : (model.lineEffect == 2 ? -3.8 : -5.8)
                let exitScale: CGFloat = reduceMotion ? 1 : (1 - 0.05 * easeOut)
                let baseY = easeOut * travel

                // Soft vertical motion-blur echo for silky cinema defocus at 120fps
                if !reduceMotion && alpha > 0.05 {
                    let blurSpread = (model.lineEffect == 2 ? 1.8 : 1.3) * easeOut
                    drawKaraokeLine(
                        measured,
                        position: exitingState.position,
                        scrollOffset: exitingState.scrollOffset,
                        verticalShift: baseY - blurSpread,
                        lineScale: exitScale,
                        overallAlpha: alpha * 0.24,
                        in: ctx,
                        lyricRect: lyricRect,
                        colors: colors,
                        isLight: isLight,
                        reduceMotion: true
                    )
                    drawKaraokeLine(
                        measured,
                        position: exitingState.position,
                        scrollOffset: exitingState.scrollOffset,
                        verticalShift: baseY + blurSpread,
                        lineScale: exitScale,
                        overallAlpha: alpha * 0.20,
                        in: ctx,
                        lyricRect: lyricRect,
                        colors: colors,
                        isLight: isLight,
                        reduceMotion: true
                    )
                }

                drawKaraokeLine(
                    measured,
                    position: exitingState.position,
                    scrollOffset: exitingState.scrollOffset,
                    verticalShift: baseY,
                    lineScale: exitScale,
                    overallAlpha: alpha * (reduceMotion ? 1 : 0.78),
                    in: ctx,
                    lyricRect: lyricRect,
                    colors: colors,
                    isLight: isLight,
                    reduceMotion: true
                )
            }
        } else if let title = exitingState.titleFallback, alpha > 0.01 {
            drawTitleFallback(title, verticalShift: reduceMotion ? 0 : -easeOut * 3.5, alpha: alpha, in: ctx, lyricRect: lyricRect)
        }
    }

    private func drawTitleFallback(
        _ title: String,
        verticalShift: CGFloat,
        alpha: CGFloat,
        in ctx: CGContext,
        lyricRect: CGRect
    ) {
        let isLight = effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .aqua
        let ink = (isLight ? NSColor.black : NSColor.white).withAlphaComponent(0.75 * alpha)
        let attrs: [NSAttributedString.Key: Any] = [
            .font: cachedMediumFont,
            NSAttributedString.Key(kCTForegroundColorFromContextAttributeName as String): true
        ]
        let ctLine = CTLineCreateWithAttributedString(NSAttributedString(string: title, attributes: attrs))
        let width = CGFloat(CTLineGetTypographicBounds(ctLine, nil, nil, nil))
        let height = ceil(cachedMediumFont.ascender - cachedMediumFont.descender)
        let drawX = width > lyricRect.width ? lyricRect.minX : lyricRect.midX - width / 2
        let baselineY = lyricRect.midY - height / 2 + cachedMediumFont.ascender + verticalShift
        drawCTLine(ctLine, atX: drawX, baselineY: baselineY, color: ink.cgColor, in: ctx)
    }

    private func drawCTLine(_ line: CTLine, atX x: CGFloat, baselineY: CGFloat, color: CGColor, in ctx: CGContext) {
        ctx.setFillColor(color)
        ctx.textMatrix = CGAffineTransform(scaleX: 1, y: -1)
        ctx.textPosition = CGPoint(x: x, y: baselineY)
        CTLineDraw(line, ctx)
    }

    private func drawKaraokeLine(
        _ measured: MeasuredLine,
        position: TimeInterval,
        scrollOffset: CGFloat,
        verticalShift: CGFloat,
        lineScale: CGFloat,
        overallAlpha: CGFloat,
        in ctx: CGContext,
        lyricRect: CGRect,
        colors: [RGBColor],
        isLight: Bool,
        reduceMotion: Bool
    ) {
        guard overallAlpha > 0.01 else { return }

        let motionStyle = model.motionStyle
        let isPureTone = model.palette >= 10
        let strength: Double = [0.65, 1.0, 1.38][min(2, max(0, model.motionIntensity))]
        let phase = reduceMotion ? 0 : position * 0.26
        let overflows = measured.totalWidth + 8 > lyricRect.width
        let baseX = overflows
            ? lyricRect.minX + scrollOffset
            : lyricRect.midX - measured.totalWidth / 2
        let baseY = lyricRect.midY - measured.textHeight / 2 + verticalShift
        let baselineBaseY = baseY + measured.ascent
        let totalW = max(1, measured.totalWidth)

        // Sub-pixel moving radial ambient spotlight following the singing wavefront at 120fps
        if model.spotlightGlow && !reduceMotion && model.playback.isPlaying {
            var spotX: CGFloat?
            for item in measured.glyphs {
                let p = item.glyph.progress(at: position)
                if p > 0 && p < 1 {
                    spotX = baseX + item.x + item.width * CGFloat(p)
                    break
                }
            }
            if let spotX, spotX >= lyricRect.minX - 20, spotX <= lyricRect.maxX + 20 {
                let spotColor = (colors.first ?? RGBColor(r: 1, g: 1, b: 1)).nsColor
                let spotAlpha: CGFloat = (isLight ? 0.14 : 0.26) * overallAlpha
                if let grad = CGGradient(
                    colorsSpace: Self.deviceRGB,
                    colors: [spotColor.withAlphaComponent(spotAlpha).cgColor, spotColor.withAlphaComponent(0).cgColor] as CFArray,
                    locations: [0, 1]
                ) {
                    let center = CGPoint(x: spotX, y: lyricRect.midY + verticalShift)
                    ctx.drawRadialGradient(grad, startCenter: center, startRadius: 0, endCenter: center, endRadius: 24, options: [])
                }
            }
        }

        let unsungBaseAlpha: CGFloat = (motionStyle == 10 && !reduceMotion)
            ? (isLight ? 0.30 : 0.32)
            : (isLight ? 0.34 : 0.38)
        let unsungCGColor = (isLight ? NSColor.black : NSColor.white).withAlphaComponent(unsungBaseAlpha * overallAlpha).cgColor

        ctx.saveGState()
        if abs(lineScale - 1) > 0.002 {
            ctx.translateBy(x: lyricRect.midX, y: lyricRect.midY + verticalShift)
            ctx.scaleBy(x: lineScale, y: lineScale)
            ctx.translateBy(x: -lyricRect.midX, y: -(lyricRect.midY + verticalShift))
        }

        for (index, item) in measured.glyphs.enumerated() {
            let drawX = baseX + item.x
            if drawX + item.width < lyricRect.minX - 6 || drawX > lyricRect.maxX + 6 {
                continue
            }

            let glyph = item.glyph
            let p = glyph.progress(at: position)
            let bell = smoothBell(glyph, at: position, reduceMotion: reduceMotion)
            let focus = (motionStyle == 8 || motionStyle == 10) ? focusEnvelope(glyph, at: position, reduceMotion: reduceMotion) : 0
            let wave = motionStyle == 9 ? waveEnvelope(glyph, at: position, reduceMotion: reduceMotion) : 0

            // Apple Music Sing Long-Note Sustain Bloom: sustained syllables gently swell & glow!
            let sustain: Double = (model.spotlightGlow && !reduceMotion && glyph.duration >= 0.40 && bell > 0)
                ? bell * min(1.0, (glyph.duration - 0.32) / 0.65)
                : 0

            var scale: CGFloat = 1
            var yLift: CGFloat = 0
            var itemAlpha: CGFloat = overallAlpha
            var haloBlur: CGFloat = 0
            var haloNSColor: NSColor?

            if !reduceMotion {
                switch motionStyle {
                case 2:
                    if p > 0.02 && bell > 0 {
                        haloBlur = CGFloat(2.6 * bell)
                        haloNSColor = colors[0].nsColor.withAlphaComponent(CGFloat(0.46 * bell * (isLight ? 0.55 : 1.0)) * overallAlpha)
                    }
                case 3:
                    scale = CGFloat(1 + 0.040 * bell)
                    yLift = CGFloat(-0.85 * bell)
                case 5:
                    scale = CGFloat(1 + 0.034 * bell)
                    yLift = CGFloat(-0.55 * bell)
                    if p > 0.02 && bell > 0 {
                        let c = colors.count > 1 ? colors[1] : colors[0]
                        haloBlur = CGFloat(3.5 * bell)
                        haloNSColor = c.nsColor.withAlphaComponent(CGFloat(0.50 * bell * (isLight ? 0.55 : 1.0)) * overallAlpha)
                    }
                case 6:
                    scale = CGFloat(1 + 0.055 * bell)
                    yLift = CGFloat(-1.55 * bell)
                    if p > 0.02 && bell > 0 {
                        haloBlur = CGFloat(2.6 * bell)
                        haloNSColor = colors[0].nsColor.withAlphaComponent(CGFloat(0.40 * bell * (isLight ? 0.55 : 1.0)) * overallAlpha)
                    }
                case 7:
                    scale = CGFloat(1 + 0.036 * bell)
                    yLift = CGFloat(-0.70 * bell)
                    if p > 0.02 && bell > 0 {
                        let c = colors.count > 1 ? colors[1] : colors[0]
                        haloBlur = CGFloat(2.8 * bell)
                        haloNSColor = c.nsColor.withAlphaComponent(CGFloat(0.42 * bell * (isLight ? 0.55 : 1.0)) * overallAlpha)
                    }
                case 9:
                    scale = CGFloat(1 + 0.050 * strength * wave)
                    yLift = CGFloat(-1.70 * strength * wave)
                case 10:
                    let minFocusAlpha = max(0.42, 0.72 - 0.15 * strength)
                    itemAlpha *= CGFloat(minFocusAlpha + (1 - minFocusAlpha) * focus)
                    scale = CGFloat(1 + 0.062 * strength * focus)
                    yLift = CGFloat(-0.55 * strength * focus)
                    if p > 0.02 && focus > 0 {
                        haloBlur = CGFloat(2.2 * focus * strength)
                        haloNSColor = colors[0].nsColor.withAlphaComponent(CGFloat(0.32 * focus * (isLight ? 0.55 : 1.0)) * overallAlpha)
                    }
                default:
                    break
                }

                // Layer Long-Note Sustain Bloom on top of any style
                if sustain > 0.02 {
                    scale += CGFloat(0.052 * sustain)
                    yLift -= CGFloat(1.0 * sustain)
                    if p > 0.02 {
                        haloBlur = max(haloBlur, CGFloat(3.2 * sustain))
                        if haloNSColor == nil {
                            haloNSColor = colors[0].nsColor.withAlphaComponent(CGFloat(0.42 * sustain * (isLight ? 0.50 : 1.0)) * overallAlpha)
                        }
                    }
                }
            }

            var normPos = (item.x + item.width / 2) / totalW
            if !isPureTone && !reduceMotion && (motionStyle == 1 || motionStyle == 7) {
                let drift = CGFloat(0.32 * sin(phase + Double(index) * 0.14))
                normPos = min(1, max(0, normPos + drift))
            }
            var rgb = sampleRGBGradient(colors, at: normPos)
            if !isPureTone && !reduceMotion {
                if motionStyle == 1 {
                    rgb = rgb.hueShifted(degrees: CGFloat(4.5 * sin(phase)))
                } else if motionStyle == 7 {
                    rgb = rgb.hueShifted(degrees: CGFloat(10.0 * sin(phase + Double(index) * 0.22)))
                }
            }
            if motionStyle == 4 && !reduceMotion && bell > 0 {
                let sheenTarget = isLight ? RGBColor(r: 1, g: 0.99, b: 0.96) : RGBColor(r: 1, g: 1, b: 1)
                rgb = rgb.blended(with: sheenTarget, t: CGFloat(0.62 * bell))
            }
            if sustain > 0.02 && !isLight {
                rgb = rgb.blended(with: RGBColor(r: 1, g: 1, b: 1), t: CGFloat(0.28 * sustain))
            }

            let sungCGColor = rgb.nsColor.withAlphaComponent(itemAlpha).cgColor
            let localUnsungCG = itemAlpha == overallAlpha
                ? unsungCGColor
                : (isLight ? NSColor.black : NSColor.white).withAlphaComponent(unsungBaseAlpha * itemAlpha).cgColor

            let baselineY = baselineBaseY + yLift
            let needsTransform = abs(scale - 1) > 0.002

            // Fast radial ambient glow behind active/sustained glyph (avoids slow vImage shadow convolution at 120fps)
            if let haloNSColor, haloBlur >= 0.4 {
                let cx = drawX + item.width / 2
                let cy = baseY + measured.textHeight / 2 + yLift
                let glowGradColors = [
                    haloNSColor.withAlphaComponent(haloNSColor.alphaComponent * 0.72).cgColor,
                    haloNSColor.withAlphaComponent(0).cgColor
                ] as CFArray
                if let glowGrad = CGGradient(colorsSpace: Self.deviceRGB, colors: glowGradColors, locations: [0, 1]) {
                    ctx.drawRadialGradient(
                        glowGrad,
                        startCenter: CGPoint(x: cx, y: cy),
                        startRadius: 0,
                        endCenter: CGPoint(x: cx, y: cy),
                        endRadius: max(8, item.width * 0.65 + haloBlur * 2.2),
                        options: []
                    )
                }
            }

            ctx.saveGState()
            if needsTransform {
                let cx = drawX + item.width / 2
                let cy = baseY + measured.textHeight / 2 + yLift
                ctx.translateBy(x: cx, y: cy)
                ctx.scaleBy(x: scale, y: scale)
                ctx.translateBy(x: -cx, y: -cy)
            }

            if p <= 0.001 {
                drawCTLine(item.ctMedium, atX: drawX, baselineY: baselineY, color: localUnsungCG, in: ctx)
            } else if p >= 0.999 {
                drawCTLine(item.ctMedium, atX: drawX, baselineY: baselineY, color: sungCGColor, in: ctx)
            } else {
                drawCTLine(item.ctMedium, atX: drawX, baselineY: baselineY, color: localUnsungCG, in: ctx)

                let glyphRect = CGRect(x: drawX - 2, y: baseY + yLift - 2, width: item.width + 4, height: measured.textHeight + 4)
                ctx.beginTransparencyLayer(in: glyphRect, auxiliaryInfo: nil)
                drawCTLine(item.ctMedium, atX: drawX, baselineY: baselineY, color: sungCGColor, in: ctx)

                // Crisp silk specular wavefront glint gliding across the active glyph
                if model.spotlightGlow && !reduceMotion && !isLight {
                    let edgeX = drawX + item.width * CGFloat(p)
                    ctx.saveGState()
                    ctx.setBlendMode(.sourceAtop)
                    let glintColors = [
                        NSColor.white.withAlphaComponent(0).cgColor,
                        NSColor.white.withAlphaComponent(0.76 * itemAlpha).cgColor,
                        NSColor.white.withAlphaComponent(0).cgColor
                    ] as CFArray
                    if let glint = CGGradient(colorsSpace: Self.deviceRGB, colors: glintColors, locations: [0, 0.5, 1]) {
                        ctx.drawLinearGradient(glint, start: CGPoint(x: edgeX - 3.2, y: 0), end: CGPoint(x: edgeX + 2.8, y: 0), options: [])
                    }
                    ctx.restoreGState()
                }

                // Wide silky 36% feathered horizontal mask
                let feather: CGFloat = 0.36
                let head = CGFloat(p) * (1.0 + feather)
                let tail = max(0, head - feather)
                let maskColors = [
                    NSColor.black.cgColor,
                    NSColor.black.cgColor,
                    NSColor.clear.cgColor,
                    NSColor.clear.cgColor
                ] as CFArray
                let locations: [CGFloat] = [0, min(1, tail), min(1, head), 1]
                if let gradient = CGGradient(colorsSpace: Self.deviceRGB, colors: maskColors, locations: locations) {
                    ctx.setBlendMode(.destinationIn)
                    ctx.drawLinearGradient(
                        gradient,
                        start: CGPoint(x: drawX, y: 0),
                        end: CGPoint(x: drawX + max(1, item.width), y: 0),
                        options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
                    )
                }
                ctx.endTransparencyLayer()
            }

            if motionStyle == 8 && !reduceMotion && focus > 0.04 {
                let weightAlpha = CGFloat(min(1, focus * strength)) * itemAlpha
                drawCTLine(item.ctBold, atX: drawX, baselineY: baselineY, color: rgb.nsColor.withAlphaComponent(weightAlpha).cgColor, in: ctx)
            }

            ctx.restoreGState()
        }
        ctx.restoreGState()
    }

    private func applyHorizontalEdgeFade(in ctx: CGContext, rect: CGRect, leadingFade: CGFloat, trailingFade: CGFloat) {
        let w = max(1, rect.width)
        let lStop = min(0.25, leadingFade / w)
        let rStop = max(0.75, 1.0 - trailingFade / w)
        let colors = [
            NSColor.clear.cgColor,
            NSColor.black.cgColor,
            NSColor.black.cgColor,
            NSColor.clear.cgColor
        ] as CFArray
        let locations: [CGFloat] = [0, lStop, rStop, 1]
        guard let gradient = CGGradient(colorsSpace: Self.deviceRGB, colors: colors, locations: locations) else { return }
        ctx.saveGState()
        ctx.setBlendMode(.destinationIn)
        ctx.drawLinearGradient(
            gradient,
            start: CGPoint(x: rect.minX, y: rect.midY),
            end: CGPoint(x: rect.maxX, y: rect.midY),
            options: []
        )
        ctx.restoreGState()
    }

    private func smoothBell(_ glyph: TimedGlyph, at position: TimeInterval, reduceMotion: Bool) -> Double {
        guard !reduceMotion else { return 0 }
        let center = glyph.start + glyph.duration * 0.48
        let spread = max(0.16, glyph.duration * 0.62)
        let d = (position - center) / spread
        guard abs(d) < 1.35 else { return 0 }
        let v = exp(-d * d * 2.2)
        return v < 0.04 ? 0 : v
    }

    private func focusEnvelope(_ glyph: TimedGlyph, at position: TimeInterval, reduceMotion: Bool) -> Double {
        guard !reduceMotion else { return 0 }
        let center = glyph.start + glyph.duration * 0.5
        let spread = max(0.20, glyph.duration * 0.72)
        let d = (position - center) / spread
        guard abs(d) < 1.45 else { return 0 }
        let v = exp(-d * d * 1.85)
        return v < 0.04 ? 0 : v
    }

    private func waveEnvelope(_ glyph: TimedGlyph, at position: TimeInterval, reduceMotion: Bool) -> Double {
        guard !reduceMotion else { return 0 }
        let center = glyph.start + glyph.duration * 0.5
        let spread = max(0.36, glyph.duration * 1.15)
        let d = (position - center) / spread
        guard abs(d) < 1.65 else { return 0 }
        let v = exp(-d * d * 1.35)
        return v < 0.04 ? 0 : v
    }
}

// MARK: - Redesigned Native macOS Control Studio (Frosted Glass + Live Stage + Swatches)

private struct PaletteMeta: Identifiable {
    let id: Int
    let name: String
    let isPure: Bool
}

private let curatedPalettes: [PaletteMeta] = [
    .init(id: 2, name: "月霜琉璃", isPure: false),
    .init(id: 4, name: "汝窑天青", isPure: false),
    .init(id: 3, name: "鎏金香槟", isPure: false),
    .init(id: 6, name: "钛蓝冰河", isPure: false),
    .init(id: 7, name: "星云紫雾", isPure: false),
    .init(id: 0, name: "极光丝绒", isPure: false),
    .init(id: 1, name: "落霞琥珀", isPure: false),
    .init(id: 5, name: "黑金丝缎", isPure: false),
    .init(id: 8, name: "绯樱薄纱", isPure: false),
    .init(id: 9, name: "深海极夜", isPure: false),
    .init(id: 12, name: "青瓷玉", isPure: true),
    .init(id: 13, name: "雨过天青", isPure: true),
    .init(id: 10, name: "冰川银蓝", isPure: true),
    .init(id: 11, name: "钛灰静蓝", isPure: true),
    .init(id: 14, name: "月白松岚", isPure: true),
    .init(id: 15, name: "原生墨韵", isPure: true)
]

private struct ThemePresetMeta: Identifiable {
    let id: Int
    let name: String
    let subtitle: String
    let previewPalette: Int
}

private let curatedThemes: [ThemePresetMeta] = [
    .init(id: 1, name: "月霜流现", subtitle: "行云逐字生长", previewPalette: 2),
    .init(id: 2, name: "汝窑引浪", subtitle: "丝绸引力纵波", previewPalette: 4),
    .init(id: 3, name: "鎏金翻折", subtitle: "3D 琉璃铭牌", previewPalette: 3),
    .init(id: 4, name: "钛蓝字距", subtitle: "电影呼吸让位", previewPalette: 6),
    .init(id: 5, name: "暮霭潮汐", subtitle: "纵向升墨画卷", previewPalette: 7),
    .init(id: 6, name: "宣纸行草", subtitle: "语速斜切水墨", previewPalette: 15),
    .init(id: 7, name: "剧场光针", subtitle: "明暗追光游标", previewPalette: 3),
    .init(id: 8, name: "声浪共鸣", subtitle: "真频谱推波", previewPalette: 9)
]

private struct MotionMeta: Identifiable {
    let id: Int
    let name: String
    let subtitle: String
}

private let curatedMotions: [MotionMeta] = [
    .init(id: 0, name: "行云流现", subtitle: "随歌声逐字滑入生长"),
    .init(id: 1, name: "呼吸字距", subtitle: "邻字弹性让位 + 拉焦"),
    .init(id: 2, name: "行草风骨", subtitle: "语速斜切笔锋 + 晕墨"),
    .init(id: 3, name: "琉璃翻折", subtitle: "3D 透视翻转 + 镜面光"),
    .init(id: 4, name: "潮汐画卷", subtitle: "由底升墨 + 画卷展收"),
    .init(id: 5, name: "引力纵波", subtitle: "纵横弹性海浪 + 顺坡斜"),
    .init(id: 6, name: "剧场光针", subtitle: "舞台暗部追光 + 弹簧针"),
    .init(id: 7, name: "声浪共鸣", subtitle: "真音频鼓点推动邻字")
]

private struct LineEffectMeta: Identifiable {
    let id: Int
    let name: String
    let tag: String
}

private let curatedLineEffects: [LineEffectMeta] = [
    .init(id: 0, name: "焦外上浮", tag: "经典"),
    .init(id: 7, name: "呼吸景深", tag: "微距拉焦"),
    .init(id: 3, name: "光幕揭晓", tag: "丝绒扫光"),
    .init(id: 4, name: "涟漪折射", tag: "水波纹"),
    .init(id: 5, name: "墨韵渐显", tag: "逐字级联"),
    .init(id: 6, name: "棱镜转场", tag: "轻色散"),
    .init(id: 1, name: "星尘消散", tag: "微粒"),
    .init(id: 2, name: "薄雾溶解", tag: "柔焦")
]

/// Embeds the exact 120fps Metal GPU renderer inside the Control Studio so all 8
/// line transitions and 8 kinetic motion mechanisms preview 100% WYSIWYG.
private struct MetalPreviewStageRepresentable: NSViewRepresentable {
    let model: LyricModel
    let previewDark: Bool

    func makeNSView(context: Context) -> LyricsCanvasView {
        LyricsCanvasView(model: model, isPreviewStage: true, previewDarkOverride: previewDark)
    }

    func updateNSView(_ view: LyricsCanvasView, context: Context) {
        if view.previewDarkOverride != previewDark {
            view.previewDarkOverride = previewDark
        }
    }
}

// MARK: - Native macOS 26 Liquid Glass Studio Primitives

private struct LiquidGlassGroup<Content: View>: View {
    var spacing: CGFloat = 8
    @ViewBuilder var content: () -> Content

    var body: some View {
        if #available(macOS 26.0, *) {
            GlassEffectContainer(spacing: spacing) {
                content()
            }
        } else {
            content()
        }
    }
}

private extension View {
    @ViewBuilder
    func studioGlassCapsule(tint: Color? = nil, interactive: Bool = true, isClear: Bool = false) -> some View {
        if #available(macOS 26.0, *) {
            let base: Glass = isClear ? .clear : .regular
            let tinted = tint.map { base.tint($0) } ?? base
            self.glassEffect(interactive ? tinted.interactive() : tinted, in: Capsule())
        } else {
            self
                .background(Capsule().fill((tint ?? Color.primary).opacity(tint == nil ? 0.08 : 0.20)))
                .overlay(Capsule().strokeBorder(Color.white.opacity(0.18), lineWidth: 0.6))
        }
    }

    @ViewBuilder
    func studioGlassCircle(tint: Color? = nil, interactive: Bool = true, isClear: Bool = false) -> some View {
        if #available(macOS 26.0, *) {
            let base: Glass = isClear ? .clear : .regular
            let tinted = tint.map { base.tint($0) } ?? base
            self.glassEffect(interactive ? tinted.interactive() : tinted, in: Circle())
        } else {
            self
                .background(Circle().fill((tint ?? Color.primary).opacity(tint == nil ? 0.09 : 0.22)))
                .overlay(Circle().strokeBorder(Color.white.opacity(0.20), lineWidth: 0.6))
        }
    }

    @ViewBuilder
    func studioSelectedCardGlass(
        selected: Bool,
        cornerRadius: CGFloat,
        accent: Color,
        lightAppearance: Bool,
        morphID: String,
        namespace: Namespace.ID
    ) -> some View {
        if #available(macOS 26.0, *) {
            if selected {
                self
                    .glassEffect(
                        .regular.tint(accent.opacity(lightAppearance ? 0.24 : 0.30)).interactive(),
                        in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    )
                    .glassEffectID(morphID, in: namespace)
            } else {
                self
                    .background(
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .fill(Color.primary.opacity(lightAppearance ? 0.04 : 0.055))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .strokeBorder(Color.primary.opacity(0.06), lineWidth: 0.5)
                    )
            }
        } else {
            self
                .background(
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(Color.primary.opacity(selected ? 0.12 : 0.045))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .strokeBorder(selected ? accent : Color.primary.opacity(0.07), lineWidth: selected ? 1.3 : 0.6)
                )
        }
    }
}

private struct LiquidGlassSegmentedTabs: View {
    @Binding var selection: Int
    let titles: [String]
    let accent: Color
    @Namespace private var tabGlassNS
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let isLight = colorScheme == .light
        if #available(macOS 26.0, *) {
            GlassEffectContainer(spacing: 4) {
                HStack(spacing: 4) {
                    ForEach(Array(titles.enumerated()), id: \.offset) { idx, title in
                        let isSelected = selection == idx
                        Button {
                            withAnimation(.spring(response: 0.36, dampingFraction: 0.78)) {
                                selection = idx
                            }
                        } label: {
                            Text(title)
                                .font(.system(size: 12, weight: isSelected ? .semibold : .medium))
                                .foregroundStyle(isSelected ? Color.primary : Color.secondary)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 7)
                                .contentShape(Capsule())
                        }
                        .buttonStyle(.plain)
                        .background {
                            if isSelected {
                                Capsule()
                                    .fill(.clear)
                                    .glassEffect(
                                        .regular.tint(accent.opacity(isLight ? 0.22 : 0.28)).interactive(),
                                        in: Capsule()
                                    )
                                    .glassEffectID("studioActiveTab", in: tabGlassNS)
                                    .glassEffectTransition(.matchedGeometry)
                            }
                        }
                    }
                }
                .padding(4)
                .glassEffect(.regular, in: Capsule())
            }
        } else {
            Picker("", selection: $selection) {
                ForEach(Array(titles.enumerated()), id: \.offset) { idx, title in
                    Text(title).tag(idx)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
        }
    }
}

private struct LivePreviewStageView: View {
    @ObservedObject var model: LyricModel
    @State private var previewDark = true

    var body: some View {
        let colors = paletteColors(model.palette, lightAppearance: !previewDark)
        let primary = colors.first ?? .cyan
        let useLive = model.playback.isPlaying && model.line != nil

        ZStack {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: previewDark
                            ? [Color(red: 0.08, green: 0.10, blue: 0.14), Color(red: 0.13, green: 0.16, blue: 0.23)]
                            : [Color(red: 0.89, green: 0.92, blue: 0.96), Color(red: 0.95, green: 0.97, blue: 0.99)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .overlay(
                    Ellipse()
                        .fill(RadialGradient(colors: [primary.opacity(previewDark ? 0.22 : 0.16), .clear], center: .center, startRadius: 5, endRadius: 140))
                        .frame(width: 240, height: 80)
                        .offset(x: -40, y: -12)
                )

            VStack(spacing: 6) {
                HStack {
                    HStack(spacing: 5) {
                        Circle()
                            .fill(model.playback.isPlaying ? Color.green : primary.opacity(0.8))
                            .frame(width: 6, height: 6)
                        Text(useLive ? "Metal 实机预览 · \(model.playback.title)" : "Metal 实机预览 · 点选换句立即触发")
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundStyle(previewDark ? Color.white.opacity(0.68) : Color.black.opacity(0.58))
                            .lineLimit(1)
                    }
                    Spacer()
                    Button {
                        withAnimation(.easeInOut(duration: 0.22)) { previewDark.toggle() }
                    } label: {
                        Image(systemName: previewDark ? "moon.fill" : "sun.max.fill")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(previewDark ? Color.white.opacity(0.85) : Color.black.opacity(0.72))
                            .frame(width: 24, height: 24)
                            .contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .studioGlassCircle(interactive: true, isClear: true)
                    .help("切换深色 / 浅色菜单栏预览底色")
                }

                // True 120fps Metal GPU preview matching the live menu bar pixel-for-pixel
                MetalPreviewStageRepresentable(model: model, previewDark: previewDark)
                    .frame(height: 28)
            }
            .padding(.horizontal, 13)
            .padding(.vertical, 10)
        }
        .frame(height: 80)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        colors: [Color.white.opacity(previewDark ? 0.18 : 0.55), Color.primary.opacity(0.08)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 0.7
                )
        )
    }
}

struct ControlsView: View {
    @ObservedObject var model: LyricModel
    @State private var selectedTab = 0
    @Namespace private var themeGlassNS
    @Namespace private var paletteGlassNS
    @Namespace private var motionGlassNS
    @Namespace private var transitionGlassNS
    @Environment(\.colorScheme) private var colorScheme

    private var accentColor: Color {
        paletteColors(model.palette, lightAppearance: colorScheme == .light).first ?? .cyan
    }

    var body: some View {
        let isLight = colorScheme == .light
        ZStack {
            GlassMaterialView(material: .underWindowBackground, blendingMode: .behindWindow)
                .ignoresSafeArea()

            // Delicate top-edge mineral aurora so floating Liquid Glass controls refract subtle ambient light
            Ellipse()
                .fill(
                    RadialGradient(
                        colors: [accentColor.opacity(isLight ? 0.13 : 0.20), .clear],
                        center: .center,
                        startRadius: 10,
                        endRadius: 210
                    )
                )
                .frame(width: 420, height: 200)
                .offset(x: -60, y: -235)
                .allowsHitTesting(false)

            VStack(spacing: 12) {
                // Header
                HStack(alignment: .center) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("流光歌词 · 工坊")
                            .font(.system(size: 16, weight: .bold))
                        Text(model.provider.sourceName)
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    HStack(spacing: 5) {
                        Circle()
                            .fill(model.playback.isPlaying ? Color.green : accentColor.opacity(0.75))
                            .frame(width: 6, height: 6)
                        Text("酷狗")
                            .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                    }
                    .foregroundStyle(Color.primary.opacity(0.84))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .studioGlassCapsule(interactive: true)
                }
                .padding(.top, 28) // space for transparent fused titlebar
                .padding(.horizontal, 18)

                // Real-time 120fps Live Preview Stage
                LivePreviewStageView(model: model)
                    .padding(.horizontal, 18)

                // Floating Morphing Liquid Glass Workspace Tabs
                LiquidGlassSegmentedTabs(
                    selection: $selectedTab,
                    titles: ["外观与配色", "动效与交互", "同步与连接"],
                    accent: accentColor
                )
                .padding(.horizontal, 18)

                // Scrollable Tab Content
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        if selectedTab == 0 {
                            appearanceTab
                        } else if selectedTab == 1 {
                            motionTab
                        } else {
                            syncAndConnectionTab
                        }
                    }
                    .padding(.horizontal, 18)
                    .padding(.bottom, 18)
                }
            }
        }
        .frame(width: 416, height: 604)
        .onChange(of: model.maxWidth) { _ in model.save() }
        .onChange(of: model.fontSize) { _ in model.save() }
        .onChange(of: model.lyricsOffset) { _ in model.save() }
        .onChange(of: model.motionIntensity) { _ in model.save() }
        .onChange(of: model.menuBarIndicator) { _ in model.save() }
        .onChange(of: model.spotlightGlow) { _ in model.save() }
        .onChange(of: model.liquidRefraction) { _ in model.save() }
        .onChange(of: model.audioSpectrumEnabled) { _ in model.save() }
        .onChange(of: model.hoverMode) { _ in model.save() }
        .onChange(of: model.glassStyle) { _ in model.save() }
        .onChange(of: model.targetFPS) { _ in model.save() }
    }

    // MARK: Tab 0 - Appearance & Palettes

    private var appearanceTab: some View {
        let isLight = colorScheme == .light
        return VStack(alignment: .leading, spacing: 14) {
            sectionHeader("精选主题")
            LiquidGlassGroup(spacing: 8) {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 112), spacing: 8)], spacing: 8) {
                    ForEach(curatedThemes) { item in
                        let selected = model.theme == item.id
                        let swatch = paletteColors(item.previewPalette, lightAppearance: false)
                        Button {
                            withAnimation(.spring(response: 0.34, dampingFraction: 0.78)) {
                                model.applyTheme(item.id)
                            }
                        } label: {
                            VStack(alignment: .leading, spacing: 6) {
                                Capsule()
                                    .fill(LinearGradient(colors: swatch, startPoint: .leading, endPoint: .trailing))
                                    .frame(height: 5)
                                Text(item.name)
                                    .font(.system(size: 12, weight: .semibold))
                                Text(item.subtitle)
                                    .font(.system(size: 10))
                                    .foregroundStyle(.secondary)
                            }
                            .padding(9)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .studioSelectedCardGlass(
                                selected: selected,
                                cornerRadius: 12,
                                accent: swatch.first ?? .cyan,
                                lightAppearance: isLight,
                                morphID: "themeLens",
                                namespace: themeGlassNS
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            sectionHeader("矿物配色")
            LiquidGlassGroup(spacing: 8) {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 84), spacing: 8)], spacing: 8) {
                    ForEach(curatedPalettes) { item in
                        let selected = model.palette == item.id
                        let swatch = paletteColors(item.id, lightAppearance: isLight)
                        Button {
                            withAnimation(.spring(response: 0.32, dampingFraction: 0.80)) {
                                model.palette = item.id
                                model.markCustomThemeIfNeeded()
                                model.save()
                            }
                        } label: {
                            HStack(spacing: 6) {
                                Circle()
                                    .fill(LinearGradient(colors: swatch, startPoint: .topLeading, endPoint: .bottomTrailing))
                                    .frame(width: 14, height: 14)
                                    .overlay(Circle().stroke(Color.white.opacity(0.35), lineWidth: 0.5))
                                Text(item.name)
                                    .font(.system(size: 11, weight: selected ? .semibold : .regular))
                                    .lineLimit(1)
                                Spacer(minLength: 0)
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 6)
                            .studioSelectedCardGlass(
                                selected: selected,
                                cornerRadius: 10,
                                accent: swatch.first ?? .cyan,
                                lightAppearance: isLight,
                                morphID: "paletteLens",
                                namespace: paletteGlassNS
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            sectionHeader("菜单栏质感与光学")
            cardBox {
                VStack(spacing: 10) {
                    Toggle("Metal 液态微折射与柔和色散", isOn: $model.liquidRefraction)
                    Divider().opacity(0.4)
                    Toggle("柔和聚光灯、丝绒光刃与长音绽放", isOn: $model.spotlightGlow)
                    Divider().opacity(0.4)
                    VStack(alignment: .leading, spacing: 3) {
                        Toggle("真实音频频谱律动（仅采集酷狗音频）", isOn: $model.audioSpectrumEnabled)
                        Text(model.audioSpectrum.status.rawValue)
                            .font(.system(size: 10))
                            .foregroundStyle(.secondary)
                    }
                    Divider().opacity(0.4)
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("悬停卡液态玻璃")
                            Text(model.glassStyle == 0 ? "均衡折射与对比度（Apple .regular）" : "高透水晶折射感（Apple .clear）")
                                .font(.system(size: 10))
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Picker("", selection: $model.glassStyle) {
                            Text("均衡").tag(0)
                            Text("晶莹").tag(1)
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()
                        .frame(width: 132)
                    }
                    Divider().opacity(0.4)
                    HStack {
                        Text("左侧律动徽章")
                        Spacer()
                        Picker("", selection: $model.menuBarIndicator) {
                            Text("音浪").tag(0)
                            Text("黑胶").tag(1)
                            Text("隐藏").tag(2)
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()
                        .frame(width: 150)
                    }
                    Divider().opacity(0.4)
                    HStack {
                        Text("字体风格")
                        Spacer()
                        Picker("", selection: Binding(
                            get: { model.fontStyle },
                            set: { model.fontStyle = $0; model.markCustomThemeIfNeeded(); model.save() }
                        )) {
                            Text("简约").tag(0)
                            Text("圆润").tag(1)
                            Text("衬线").tag(2)
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()
                        .frame(width: 150)
                    }
                    Divider().opacity(0.4)
                    VStack(spacing: 4) {
                        HStack { Text("菜单栏宽度"); Spacer(); Text("\(Int(model.maxWidth)) pt").foregroundStyle(.secondary).monospacedDigit() }
                        Slider(value: $model.maxWidth, in: 140...320, step: 10)
                    }
                    VStack(spacing: 4) {
                        HStack { Text("菜单栏字号"); Spacer(); Text("\(Int(model.fontSize)) pt").foregroundStyle(.secondary).monospacedDigit() }
                        Slider(value: $model.fontSize, in: 11...16, step: 1)
                    }
                }
                .font(.system(size: 12))
            }
        }
    }

    // MARK: Tab 1 - Motion & Interaction

    private var motionTab: some View {
        let isLight = colorScheme == .light
        return VStack(alignment: .leading, spacing: 14) {
            sectionHeader("刷新率与悬停交互")
            cardBox {
                VStack(spacing: 10) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("渲染帧率（VSync 硬件同步）").font(.system(size: 12, weight: .medium))
                            Text(model.targetFPS >= 120 ? "最高 120fps ProMotion 丝滑渲染" : "锁定 60fps，更省电")
                                .font(.system(size: 10.5))
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Picker("", selection: $model.targetFPS) {
                            Text("120 fps").tag(120)
                            Text("60 fps").tag(60)
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()
                        .frame(width: 140)
                    }
                    Divider().opacity(0.4)
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("悬停展开形式").font(.system(size: 12, weight: .medium))
                            Text(model.hoverMode == 0 ? "下方弹簧展开原生液态玻璃双岛浮卡（含双行歌词与进度）" : "菜单栏原地切换为居中防误触按钮")
                                .font(.system(size: 10.5))
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Picker("", selection: $model.hoverMode) {
                            Text("液态浮卡").tag(0)
                            Text("内联按钮").tag(1)
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()
                        .frame(width: 140)
                    }
                }
            }

            sectionHeader("字体流动形态（8 种物理动态编排）")
            LiquidGlassGroup(spacing: 8) {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                    ForEach(curatedMotions) { item in
                        let selected = model.motionStyle == item.id
                        Button {
                            withAnimation(.spring(response: 0.34, dampingFraction: 0.78)) {
                                model.motionStyle = item.id
                                model.markCustomThemeIfNeeded()
                                model.save()
                            }
                        } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.name)
                                    .font(.system(size: 12, weight: .semibold))
                                Text(item.subtitle)
                                    .font(.system(size: 9.5))
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 8)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .studioSelectedCardGlass(
                                selected: selected,
                                cornerRadius: 11,
                                accent: accentColor,
                                lightAppearance: isLight,
                                morphID: "motionLens",
                                namespace: motionGlassNS
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            cardBox {
                HStack {
                    Text("动态幅度").font(.system(size: 12))
                    Spacer()
                    Picker("", selection: $model.motionIntensity) {
                        Text("轻柔").tag(0)
                        Text("标准").tag(1)
                        Text("明显").tag(2)
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .frame(width: 165)
                }
            }

            sectionHeader("换句过渡效果（Metal GPU 光学渲染）")
            LiquidGlassGroup(spacing: 7) {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 112), spacing: 7)], spacing: 7) {
                    ForEach(curatedLineEffects) { item in
                        let selected = model.lineEffect == item.id
                        Button {
                            withAnimation(.spring(response: 0.34, dampingFraction: 0.78)) {
                                model.lineEffect = item.id
                                model.markCustomThemeIfNeeded()
                                model.save()
                            }
                        } label: {
                            HStack {
                                Text(item.name)
                                    .font(.system(size: 11.5, weight: selected ? .semibold : .regular))
                                Spacer(minLength: 2)
                                Text(item.tag)
                                    .font(.system(size: 9.5))
                                    .foregroundStyle(.secondary)
                            }
                            .padding(.horizontal, 9)
                            .padding(.vertical, 7)
                            .studioSelectedCardGlass(
                                selected: selected,
                                cornerRadius: 10,
                                accent: accentColor,
                                lightAppearance: isLight,
                                morphID: "transitionLens",
                                namespace: transitionGlassNS
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    // MARK: Tab 2 - Sync & KuGou Connection

    private var syncAndConnectionTab: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionHeader("当前播放")
            cardBox {
                HStack(spacing: 12) {
                    SpinningVinylDisc(
                        isPlaying: model.playback.isPlaying,
                        phase: model.lyricPosition,
                        colors: paletteColors(model.palette, lightAppearance: colorScheme == .light),
                        size: 42
                    )
                    VStack(alignment: .leading, spacing: 3) {
                        Text(model.playback.title).font(.system(size: 13.5, weight: .bold)).lineLimit(1)
                        Text(model.playback.artist.isEmpty ? model.provider.sourceName : model.playback.artist)
                            .font(.system(size: 11)).foregroundStyle(.secondary).lineLimit(1)
                    }
                    Spacer()
                    LiquidGlassGroup(spacing: 6) {
                        HStack(spacing: 6) {
                            Button(action: model.previousTrack) {
                                Image(systemName: "backward.fill")
                                    .font(.system(size: 11, weight: .semibold))
                                    .frame(width: 28, height: 28)
                                    .contentShape(Circle())
                            }
                            .buttonStyle(.plain)
                            .studioGlassCircle(interactive: true)

                            Button(action: model.toggle) {
                                Image(systemName: model.playback.isPlaying ? "pause.fill" : "play.fill")
                                    .font(.system(size: 12, weight: .bold))
                                    .frame(width: 32, height: 32)
                                    .contentShape(Circle())
                            }
                            .buttonStyle(.plain)
                            .studioGlassCircle(tint: accentColor.opacity(0.32), interactive: true)

                            Button(action: model.nextTrack) {
                                Image(systemName: "forward.fill")
                                    .font(.system(size: 11, weight: .semibold))
                                    .frame(width: 28, height: 28)
                                    .contentShape(Circle())
                            }
                            .buttonStyle(.plain)
                            .studioGlassCircle(interactive: true)
                        }
                    }
                }
            }

            sectionHeader("逐字时间校准")
            cardBox {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("同步偏移").font(.system(size: 12, weight: .medium))
                        Spacer()
                        LiquidGlassGroup(spacing: 5) {
                            HStack(spacing: 5) {
                                studioPillButton("-0.10s") { model.lyricsOffset = max(-1.0, model.lyricsOffset - 0.10) }
                                studioPillButton("归零") { model.lyricsOffset = 0 }
                                studioPillButton("+0.10s") { model.lyricsOffset = min(1.0, model.lyricsOffset + 0.10) }
                            }
                        }
                        Text(String(format: "%+.2fs", model.lyricsOffset))
                            .font(.system(size: 11.5, weight: .medium).monospacedDigit())
                            .foregroundStyle(.secondary)
                            .frame(width: 48, alignment: .trailing)
                    }
                    Slider(value: $model.lyricsOffset, in: -1.0...1.0, step: 0.02)
                    Text("正值 = 歌词提前，负值 = 歌词延后。优化后的 AX 锚点建议在 +0.00s ~ +0.30s 间微调。")
                        .font(.system(size: 10.5))
                        .foregroundStyle(.secondary)
                }
            }

            sectionHeader("酷狗连接与工具")
            cardBox {
                VStack(alignment: .leading, spacing: 10) {
                    Text("首次使用请在「系统设置 → 隐私与安全性 → 辅助功能」启用流光歌词；按住 ⌘ 可拖动菜单栏位置。")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                    LiquidGlassGroup(spacing: 8) {
                        HStack(spacing: 8) {
                            if let kugou = model.provider as? KugouPlaybackProvider {
                                studioPillButton("重连并显示酷狗") { kugou.reconnectAndShowKugou() }
                                studioPillButton("复制 AX 诊断") { kugou.copyDiagnosticsToPasteboard() }
                            }
                            studioPillButton("在 Finder 中显示") {
                                NSWorkspace.shared.activateFileViewerSelecting([Bundle.main.bundleURL])
                            }
                        }
                    }
                }
            }

            HStack {
                Text("流光歌词 · Metal 120fps · 原生液态玻璃")
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
                Spacer()
                Button("退出流光歌词") { NSApp.terminate(nil) }
                    .buttonStyle(.plain)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
            }
            .padding(.top, 4)
        }
    }

    private func studioPillButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(Color.primary.opacity(0.88))
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .studioGlassCapsule(interactive: true)
    }

    private func sectionHeader(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 11.5, weight: .semibold))
            .foregroundStyle(.secondary)
            .padding(.leading, 2)
    }

    private func cardBox<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        content()
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color.primary.opacity(colorScheme == .light ? 0.04 : 0.055))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.07), lineWidth: 0.6)
            )
    }
}
