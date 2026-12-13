import AppKit
import SwiftUI
import Combine

// MARK: - Native macOS Frosted & Liquid Glass Backing

struct GlassMaterialView: NSViewRepresentable {
    var material: NSVisualEffectView.Material = .hudWindow
    var blendingMode: NSVisualEffectView.BlendingMode = .behindWindow
    var emphasized: Bool = true

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = blendingMode
        view.state = .active
        view.isEmphasized = emphasized
        return view
    }

    func updateNSView(_ view: NSVisualEffectView, context: Context) {
        view.material = material
        view.blendingMode = blendingMode
        view.state = .active
        view.isEmphasized = emphasized
    }
}

/// Native macOS 26+ Liquid Glass vessel (`NSGlassEffectView`) hosting SwiftUI content
/// inside its official `contentView` pipeline for authentic behind-window desktop lensing,
/// dynamic Fresnel edge highlights, and adaptive contrast. Gracefully falls back to
/// `NSVisualEffectView` on macOS 13–15.
struct LiquidGlassVessel<Content: View>: NSViewRepresentable {
    var cornerRadius: CGFloat
    var isClear: Bool = false
    var tintColor: NSColor? = nil
    @ViewBuilder var content: () -> Content

    final class Coordinator {
        var hostingView: NSHostingView<Content>?
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> NSView {
        let hosting = NSHostingView(rootView: content())
        hosting.sizingOptions = []
        hosting.autoresizingMask = [.width, .height]
        context.coordinator.hostingView = hosting

        if #available(macOS 26.0, *) {
            let glass = NSGlassEffectView()
            glass.cornerRadius = cornerRadius
            glass.style = isClear ? .clear : .regular
            glass.tintColor = tintColor
            glass.contentView = hosting
            return glass
        } else {
            let vfx = NSVisualEffectView()
            vfx.material = .hudWindow
            vfx.blendingMode = .behindWindow
            vfx.state = .active
            vfx.isEmphasized = true
            vfx.wantsLayer = true
            vfx.layer?.cornerRadius = cornerRadius
            vfx.layer?.masksToBounds = true
            hosting.frame = vfx.bounds
            vfx.addSubview(hosting)
            return vfx
        }
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        context.coordinator.hostingView?.rootView = content()
        if #available(macOS 26.0, *), let glass = nsView as? NSGlassEffectView {
            if glass.cornerRadius != cornerRadius { glass.cornerRadius = cornerRadius }
            let targetStyle: NSGlassEffectView.Style = isClear ? .clear : .regular
            if glass.style != targetStyle { glass.style = targetStyle }
            glass.tintColor = tintColor
        } else if let vfx = nsView as? NSVisualEffectView {
            vfx.layer?.cornerRadius = cornerRadius
        }
    }
}

// MARK: - Precision Spinning Vinyl Disc

struct SpinningVinylDisc: View {
    let isPlaying: Bool
    let phase: Double
    let colors: [Color]
    let size: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var angleDegrees: Double {
        reduceMotion ? 0 : (phase * 38.0).truncatingRemainder(dividingBy: 360)
    }

    var body: some View {
        let primary = colors.first ?? .cyan
        let secondary = colors.last ?? primary
        ZStack {
            if isPlaying && !reduceMotion {
                Circle()
                    .fill(primary.opacity(0.32))
                    .frame(width: size * 0.96, height: size * 0.96)
                    .blur(radius: size * 0.22)
            }
            ZStack {
                // Glossy obsidian vinyl body
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [Color(white: 0.22), Color(white: 0.08), Color(white: 0.14), Color(white: 0.06)],
                            center: .center,
                            startRadius: size * 0.16,
                            endRadius: size * 0.5
                        )
                    )
                // Micro grooves
                ForEach([0.34, 0.42, 0.48], id: \.self) { ratio in
                    Circle()
                        .stroke(Color.white.opacity(0.08), lineWidth: 0.5)
                        .frame(width: size * ratio * 2, height: size * ratio * 2)
                }
                // Diagonal specular metallic sheen
                Circle()
                    .fill(
                        AngularGradient(
                            colors: [
                                .clear, .white.opacity(0.22), .clear,
                                .clear, .white.opacity(0.16), .clear
                            ],
                            center: .center
                        )
                    )
                // Center mineral-tinted label
                Circle()
                    .fill(LinearGradient(colors: [primary, secondary], startPoint: .topLeading, endPoint: .bottomTrailing))
                    .frame(width: size * 0.40, height: size * 0.40)
                    .overlay(Circle().stroke(Color.white.opacity(0.35), lineWidth: 0.5))
                // Spindle hole
                Circle()
                    .fill(Color.black.opacity(0.75))
                    .frame(width: size * 0.11, height: size * 0.11)
                    .overlay(Circle().stroke(Color.white.opacity(0.45), lineWidth: 0.5))
            }
            .frame(width: size, height: size)
            .clipShape(Circle())
            .overlay(Circle().stroke(Color.white.opacity(0.18), lineWidth: 0.6))
            .rotationEffect(.degrees(angleDegrees))
        }
        .frame(width: size, height: size)
    }
}

// MARK: - GPU Blur-to-Focus Transition & 60fps Fluid Karaoke Renderer

private struct BlurGlideModifier: AnimatableModifier {
    var progress: Double // 0 = focused, 1 = exited/entering
    let verticalTravel: CGFloat
    let scaleDelta: CGFloat

    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    func body(content: Content) -> some View {
        let p = min(1, max(0, progress))
        content
            .opacity(1 - p)
            .blur(radius: p * 4.2)
            .scaleEffect(1 - CGFloat(p) * scaleDelta)
            .offset(y: verticalTravel * CGFloat(p))
    }
}

/// 60fps GPU-accelerated fluid karaoke line for the Floating HUD, Hover Glass Card,
/// and Control Studio Live Preview Stage.
struct FluidKaraokeTextView: View {
    let line: LyricLine
    let position: TimeInterval
    let fontSize: CGFloat
    let palette: Int
    let motionStyle: Int
    let motionIntensity: Int
    let fontStyle: Int
    let spotlightGlow: Bool
    var forceDarkSurface: Bool = false
    var cinemaDropShadow: Bool = false

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var isLight: Bool { !forceDarkSurface && colorScheme == .light }
    private var colors: [Color] { paletteColors(palette, lightAppearance: isLight) }
    private var design: Font.Design { fontStyle == 1 ? .rounded : (fontStyle == 2 ? .serif : .default) }
    private var strength: Double { [0.65, 1.0, 1.38][min(2, max(0, motionIntensity))] }
    private var isPureTone: Bool { palette >= 10 }
    private var phase: Double { reduceMotion ? 0 : position * 0.28 }

    private var unsungColor: Color {
        if forceDarkSurface {
            return Color.white.opacity(motionStyle == 10 ? 0.30 : 0.36)
        }
        return Color.primary.opacity(isLight ? 0.32 : 0.36)
    }

    /// Fractional [0, 1] horizontal spotlight coordinate following the singing wavefront.
    private var spotlightFraction: CGFloat {
        let count = max(1, line.glyphs.count)
        for (i, g) in line.glyphs.enumerated() {
            let p = g.progress(at: position)
            if p < 1 {
                return CGFloat((Double(i) + p) / Double(count))
            }
        }
        return 1.0
    }

    private func smoothBell(_ glyph: TimedGlyph) -> Double {
        guard !reduceMotion else { return 0 }
        let center = glyph.start + glyph.duration * 0.48
        let spread = max(0.16, glyph.duration * 0.62)
        let d = (position - center) / spread
        guard abs(d) < 1.5 else { return 0 }
        return exp(-d * d * 2.1)
    }

    private func focusEnvelope(_ glyph: TimedGlyph) -> Double {
        guard !reduceMotion else { return 0 }
        let center = glyph.start + glyph.duration * 0.5
        let spread = max(0.20, glyph.duration * 0.72)
        let d = (position - center) / spread
        guard abs(d) < 1.6 else { return 0 }
        return exp(-d * d * 1.8)
    }

    private func waveEnvelope(_ glyph: TimedGlyph) -> Double {
        guard !reduceMotion else { return 0 }
        let center = glyph.start + glyph.duration * 0.5
        let spread = max(0.36, glyph.duration * 1.15)
        let d = (position - center) / spread
        guard abs(d) < 1.8 else { return 0 }
        return exp(-d * d * 1.35)
    }

    private func phraseColor(at fraction: Double, index: Int, bell: Double) -> Color {
        var f = fraction
        if !isPureTone && !reduceMotion && (motionStyle == 1 || motionStyle == 7) {
            f = min(1, max(0, f + 0.30 * sin(phase + Double(index) * 0.14)))
        }
        let rgbs = paletteRGBColors(palette, lightAppearance: isLight)
        var rgb = sampleRGBGradient(rgbs, at: CGFloat(f))
        if !isPureTone && !reduceMotion {
            if motionStyle == 1 {
                rgb = rgb.hueShifted(degrees: CGFloat(5 * sin(phase)))
            } else if motionStyle == 7 {
                rgb = rgb.hueShifted(degrees: CGFloat(12 * sin(phase + Double(index) * 0.22)))
            }
        }
        if motionStyle == 4 && !reduceMotion && bell > 0.02 {
            let sheen = RGBColor(r: 1, g: 1, b: 1)
            rgb = rgb.blended(with: sheen, t: CGFloat(0.62 * bell))
        }
        return rgb.swiftUIColor
    }

    @ViewBuilder
    private func featheredMask(progress: Double) -> some View {
        let feather = 0.28
        let head = progress * (1.0 + feather)
        let tail = max(0.0, head - feather)
        LinearGradient(
            stops: [
                .init(color: .black, location: 0),
                .init(color: .black, location: min(1, tail)),
                .init(color: .clear, location: min(1, head)),
                .init(color: .clear, location: 1)
            ],
            startPoint: .leading,
            endPoint: .trailing
        )
    }

    @ViewBuilder
    private func glyphView(_ glyph: TimedGlyph, index: Int, count: Int) -> some View {
        let p = glyph.progress(at: position)
        let bell = smoothBell(glyph)
        let sustain = (spotlightGlow && !reduceMotion && glyph.duration >= 0.40)
            ? bell * min(1.0, (glyph.duration - 0.32) / 0.65)
            : 0
        let focus = focusEnvelope(glyph)
        let wave = waveEnvelope(glyph)
        let fraction = Double(index) / Double(max(1, count - 1))
        let sungColor = phraseColor(at: fraction, index: index, bell: bell)
        let font = Font.system(size: fontSize, weight: .semibold, design: design)

        let scale: Double = {
            guard !reduceMotion else { return 1 }
            let base: Double
            switch motionStyle {
            case 1: base = 1 + 0.075 * strength * focus
            case 2: base = 1 + 0.032 * strength * focus
            case 3: base = 1 + 0.030 * strength * bell
            case 4: base = 1 + 0.025 * bell
            case 5: base = 1 + 0.064 * strength * wave
            case 6: base = 1 + 0.052 * strength * focus
            case 7: base = 1 + 0.085 * strength * bell
            default: base = 1
            }
            return base + 0.042 * sustain
        }()

        let yOffset: Double = {
            guard !reduceMotion else { return 0 }
            let base: Double
            switch motionStyle {
            case 1: base = -0.6 * strength * focus
            case 3: base = -1.0 * strength * bell
            case 4: base = -0.7 * strength * bell
            case 5: base = -2.6 * strength * wave
            case 6: base = -0.7 * strength * focus
            case 7: base = -2.0 * strength * bell
            default: base = 0
            }
            return base - 0.9 * sustain
        }()

        let opacity: Double = {
            guard !reduceMotion else { return 1 }
            if motionStyle == 1 {
                let base = max(0.36, 0.62 - 0.14 * strength)
                return base + (1 - base) * focus
            }
            if motionStyle == 6 {
                let base = max(0.24, 0.44 - 0.10 * strength)
                return base + (1 - base) * focus
            }
            return 1
        }()

        let glyphBlur: CGFloat = {
            guard !reduceMotion else { return 0 }
            if motionStyle == 1 {
                let baseDefocus = p >= 0.999 ? 0.55 : 1.35
                return CGFloat(baseDefocus * (1.0 - focus))
            }
            if motionStyle == 2 && p > 0.001 && p < 0.999 {
                return CGFloat((1.0 - p) * 1.5)
            }
            return 0
        }()

        let xOffset: Double = {
            guard !reduceMotion else { return 0 }
            if motionStyle == 0 {
                let raw = min(1.0, max(0.0, 1.0 - (glyph.start - position) / 0.62))
                let eased = 1.0 - pow(1.0 - raw, 3.0)
                return (1.0 - eased) * 7.5 * strength
            }
            return 0
        }()

        let scaleX: Double = {
            guard !reduceMotion else { return 1 }
            if motionStyle == 3 && p > 0.001 && p < 0.78 {
                let turn = sin((p / 0.78) * .pi)
                return max(0.32, cos(turn * 0.92 * min(1.25, strength)))
            }
            return scale
        }()

        let revealOpacity: Double = {
            if motionStyle == 0 && !reduceMotion {
                let raw = min(1.0, max(0.0, 1.0 - (glyph.start - position) / 0.62))
                return 1.0 - pow(1.0 - raw, 3.0)
            }
            return opacity
        }()

        let finalBlur: CGFloat = {
            if motionStyle == 0 && !reduceMotion {
                let raw = min(1.0, max(0.0, 1.0 - (glyph.start - position) / 0.62))
                return CGFloat(pow(1.0 - raw, 2.4) * 2.4)
            }
            return glyphBlur
        }()

        let haloR: Double = {
            guard !reduceMotion, p > 0.02 else { return 0 }
            let base: Double
            switch motionStyle {
            case 6: base = 4.6 * focus * strength
            case 7: base = 4.8 * bell * strength
            default: base = spotlightGlow ? 2.4 * bell : 0
            }
            return base + 2.8 * sustain
        }()

        Group {
            if p <= 0.001 {
                Text(glyph.text)
                    .font(font)
                    .foregroundStyle(unsungColor)
            } else if p >= 0.999 {
                Text(glyph.text)
                    .font(font)
                    .foregroundStyle(sungColor)
            } else {
                Text(glyph.text)
                    .font(font)
                    .foregroundStyle(unsungColor)
                    .overlay {
                        Text(glyph.text)
                            .font(font)
                            .foregroundStyle(sungColor)
                            .overlay {
                                if spotlightGlow && !reduceMotion {
                                    // Luminous silver wavefront crest gliding across the active glyph
                                    Text(glyph.text)
                                        .font(font)
                                        .foregroundStyle(Color.white.opacity(isLight ? 0.55 : 0.85))
                                        .mask {
                                            LinearGradient(
                                                stops: [
                                                    .init(color: .clear, location: max(0, p - 0.22)),
                                                    .init(color: .black, location: min(1, p)),
                                                    .init(color: .clear, location: min(1, p + 0.16))
                                                ],
                                                startPoint: .leading,
                                                endPoint: .trailing
                                            )
                                        }
                                }
                            }
                            .mask { featheredMask(progress: p) }
                    }
            }
        }
        .overlay {
            if motionStyle == 2, !reduceMotion, focus > 0.03 {
                Text(glyph.text)
                    .font(.system(size: fontSize, weight: .heavy, design: design))
                    .foregroundStyle(sungColor)
                    .fixedSize()
                    .opacity(min(1, focus * strength * 0.82))
                    .allowsHitTesting(false)
            }
        }
        .blur(radius: finalBlur)
        .opacity(revealOpacity)
        .scaleEffect(x: scaleX, y: scale)
        .offset(x: xOffset, y: yOffset)
        .shadow(color: haloR > 0.3 ? sungColor.opacity(isLight ? 0.32 : 0.55) : .clear, radius: haloR)
    }

    var body: some View {
        let count = line.glyphs.count
        HStack(spacing: 0) {
            ForEach(Array(line.glyphs.enumerated()), id: \.offset) { index, glyph in
                glyphView(glyph, index: index, count: count)
            }
        }
        .background {
            if spotlightGlow && !reduceMotion {
                GeometryReader { geo in
                    let spotX = geo.size.width * spotlightFraction
                    Ellipse()
                        .fill(
                            RadialGradient(
                                colors: [
                                    (colors.first ?? .white).opacity(isLight ? 0.18 : 0.30),
                                    .clear
                                ],
                                center: .center,
                                startRadius: 1,
                                endRadius: fontSize * 1.9
                            )
                        )
                        .frame(width: fontSize * 3.8, height: fontSize * 1.9)
                        .position(x: spotX, y: geo.size.height / 2)
                }
                .allowsHitTesting(false)
            }
        }
        .shadow(color: cinemaDropShadow ? Color.black.opacity(0.62) : .clear, radius: cinemaDropShadow ? 5 : 0, x: 0, y: 1.5)
        .fixedSize()
    }
}

private func formatTime(_ seconds: TimeInterval) -> String {
    let clamped = max(0, Int(seconds.rounded(.down)))
    return String(format: "%d:%02d", clamped / 60, clamped % 60)
}

// MARK: - Hover Morphing Glass Card (120fps GPU Top-Anchored Spring Physics)

@MainActor final class HoverCardPresentationState: ObservableObject {
    @Published var isPresented = false
}

private struct TactileButtonStyle: ButtonStyle {
    var hoverScale: CGFloat = 1.06
    var pressScale: CGFloat = 0.92

    func makeBody(configuration: Configuration) -> some View {
        TactileButtonBody(configuration: configuration, hoverScale: hoverScale, pressScale: pressScale)
    }

    private struct TactileButtonBody: View {
        let configuration: Configuration
        let hoverScale: CGFloat
        let pressScale: CGFloat
        @State private var isHovered = false

        var body: some View {
            configuration.label
                .scaleEffect(configuration.isPressed ? pressScale : (isHovered ? hoverScale : 1.0))
                .brightness(isHovered && !configuration.isPressed ? 0.06 : 0)
                .animation(.spring(response: 0.22, dampingFraction: 0.72), value: isHovered)
                .animation(.spring(response: 0.16, dampingFraction: 0.68), value: configuration.isPressed)
                .onHover { isHovered = $0 }
        }
    }
}

private struct HoverGlassCardView: View {
    @ObservedObject var model: LyricModel
    @ObservedObject var presentation: HoverCardPresentationState
    let onOpenSettings: () -> Void
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let isLight = colorScheme == .light
        let colors = paletteColors(model.palette, lightAppearance: isLight)
        let primary = colors.first ?? .cyan
        let secondary = colors.last ?? primary
        let shown = presentation.isPresented
        let useClearGlass = model.glassStyle == 1

        TimelineView(.animation(paused: !model.playback.isPlaying || !shown)) { _ in
            let smoothPos = model.smoothLyricPosition()
            let currentLine = model.line(at: smoothPos)
            let upcomingLine = model.nextLine(at: smoothPos)
            let lineKey = model.playback.title + "|" + (currentLine.map { String($0.id) } ?? "title")
            let rawPos = max(0, smoothPos - model.lyricsOffset)
            let progress = model.normalizedProgress(at: rawPos)

            VStack(spacing: 8) {
                // Island 1: Sculptural Native Liquid Glass Now-Playing Vessel (concentric 24pt radius)
                LiquidGlassVessel(cornerRadius: 24, isClear: useClearGlass) {
                    ZStack {
                        // Subtle ambient palette color spill (Apple Liquid Glass ambient light bleed)
                        Circle()
                            .fill(
                                RadialGradient(
                                    colors: [primary.opacity(isLight ? 0.14 : 0.22), .clear],
                                    center: .center,
                                    startRadius: 4,
                                    endRadius: 112
                                )
                            )
                            .frame(width: 224, height: 224)
                            .offset(x: -112, y: -56)
                            .allowsHitTesting(false)

                        VStack(spacing: 9) {
                            // Header: Spinning Vinyl + Track Info + Settings Button
                            HStack(spacing: 11) {
                                SpinningVinylDisc(
                                    isPlaying: model.playback.isPlaying,
                                    phase: smoothPos,
                                    colors: colors,
                                    size: 40
                                )
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(model.playback.title)
                                        .font(.system(size: 13.5, weight: .semibold))
                                        .lineLimit(1)
                                    Text(model.playback.artist.isEmpty ? model.provider.sourceName : model.playback.artist)
                                        .font(.system(size: 11))
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                }
                                Spacer(minLength: 4)

                                Button(action: onOpenSettings) {
                                    Image(systemName: "slider.horizontal.3")
                                        .font(.system(size: 12, weight: .medium))
                                        .foregroundStyle(Color.primary.opacity(0.82))
                                        .frame(width: 28, height: 28)
                                        .background(Circle().fill(Color.primary.opacity(isLight ? 0.07 : 0.10)))
                                }
                                .buttonStyle(TactileButtonStyle(hoverScale: 1.08, pressScale: 0.92))
                                .help("打开外观与动效工坊")
                            }

                            // Dual-line lyrics reading stage (concentric 12pt radius, crisp content clarity — no stacked glass)
                            VStack(spacing: 3) {
                                ZStack {
                                    if let currentLine {
                                        FluidKaraokeTextView(
                                            line: currentLine,
                                            position: smoothPos,
                                            fontSize: 14.5,
                                            palette: model.palette,
                                            motionStyle: model.motionStyle,
                                            motionIntensity: model.motionIntensity,
                                            fontStyle: model.fontStyle,
                                            spotlightGlow: model.spotlightGlow
                                        )
                                        .id(lineKey)
                                        .transition(
                                            reduceMotion
                                                ? .opacity
                                                : .asymmetric(
                                                    insertion: .modifier(
                                                        active: BlurGlideModifier(progress: 1, verticalTravel: 7, scaleDelta: 0.04),
                                                        identity: BlurGlideModifier(progress: 0, verticalTravel: 7, scaleDelta: 0.04)
                                                    ),
                                                    removal: .modifier(
                                                        active: BlurGlideModifier(progress: 1, verticalTravel: -7, scaleDelta: 0.04),
                                                        identity: BlurGlideModifier(progress: 0, verticalTravel: -7, scaleDelta: 0.04)
                                                    )
                                                )
                                        )
                                    } else {
                                        Text(model.playback.lines.isEmpty ? model.provider.sourceName : model.playback.title)
                                            .font(.system(size: 13.5, weight: .medium))
                                            .foregroundStyle(.secondary)
                                            .lineLimit(1)
                                    }
                                }
                                .frame(maxWidth: .infinity, minHeight: 22, maxHeight: 22)
                                .clipped()
                                .animation(.spring(response: 0.38, dampingFraction: 0.86), value: lineKey)

                                Text(upcomingLine?.text ?? " ")
                                    .font(.system(size: 11, weight: .regular))
                                    .foregroundStyle(.secondary.opacity(0.78))
                                    .lineLimit(1)
                                    .frame(maxWidth: .infinity, minHeight: 15, maxHeight: 15)
                            }
                            .padding(.vertical, 5)
                            .padding(.horizontal, 10)
                            .background(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(Color.primary.opacity(isLight ? 0.045 : 0.07))
                            )

                            // Hairline mineral-gradient progress bar
                            VStack(spacing: 3) {
                                GeometryReader { geo in
                                    let fillW = max(3, geo.size.width * CGFloat(progress))
                                    ZStack(alignment: .leading) {
                                        Capsule()
                                            .fill(Color.primary.opacity(0.14))
                                            .frame(height: 3)
                                        Capsule()
                                            .fill(LinearGradient(colors: [primary, secondary], startPoint: .leading, endPoint: .trailing))
                                            .frame(width: fillW, height: 3)
                                            .shadow(color: primary.opacity(0.55), radius: 3)
                                    }
                                }
                                .frame(height: 3)

                                HStack {
                                    Text(formatTime(rawPos))
                                    Spacer()
                                    Text(model.playback.duration > 0 ? formatTime(model.playback.duration) : "--:--")
                                }
                                .font(.system(size: 9.5, weight: .medium).monospacedDigit())
                                .foregroundStyle(.secondary.opacity(0.84))
                            }
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 12)
                        .opacity(shown ? 1 : 0)
                        .offset(y: (shown || reduceMotion) ? 0 : -4)
                        .animation(
                            reduceMotion
                                ? .easeInOut(duration: 0.12)
                                : (shown
                                    ? .spring(response: 0.34, dampingFraction: 0.84).delay(0.02)
                                    : .easeOut(duration: 0.11)),
                            value: shown
                        )
                    }
                }
                .frame(width: 328, height: 146)
                .shadow(
                    color: Color.black.opacity(shown ? (isLight ? 0.14 : 0.34) : 0),
                    radius: shown ? 18 : 4,
                    x: 0,
                    y: shown ? 9 : 2
                )
                .scaleEffect(
                    x: (shown || reduceMotion) ? 1.0 : 0.92,
                    y: (shown || reduceMotion) ? 1.0 : 0.84,
                    anchor: .top
                )
                .offset(y: (shown || reduceMotion) ? 0 : -10)
                .opacity(shown ? 1 : 0)
                .animation(
                    reduceMotion
                        ? .easeInOut(duration: 0.14)
                        : (shown
                            ? .spring(response: 0.32, dampingFraction: 0.78, blendDuration: 0.1)
                            : .spring(response: 0.22, dampingFraction: 0.94, blendDuration: 0.08)),
                    value: shown
                )

                // Island 2: Detached Floating Liquid Glass Transport Droplets (zero glass-on-glass, live wallpaper peeks through gap)
                HStack(spacing: 10) {
                    // Left quick-sync glass droplet
                    LiquidGlassVessel(cornerRadius: 18, isClear: useClearGlass) {
                        Button {
                            model.lyricsOffset = max(-1.0, model.lyricsOffset - 0.10)
                            model.save()
                        } label: {
                            Text("-0.1s")
                                .font(.system(size: 10.5, weight: .semibold).monospacedDigit())
                                .foregroundStyle(Color.primary.opacity(0.84))
                                .frame(width: 56, height: 36)
                                .contentShape(Capsule())
                        }
                        .buttonStyle(TactileButtonStyle(hoverScale: 1.06, pressScale: 0.92))
                        .help("歌词延后 0.1 秒")
                    }
                    .frame(width: 56, height: 36)
                    .shadow(color: Color.black.opacity(shown ? (isLight ? 0.11 : 0.28) : 0), radius: shown ? 12 : 2, y: shown ? 6 : 1)

                    Spacer(minLength: 0)

                    // Center unified Liquid Glass transport capsule
                    LiquidGlassVessel(cornerRadius: 21, isClear: useClearGlass) {
                        HStack(spacing: 14) {
                            Button(action: model.previousTrack) {
                                Image(systemName: "backward.fill")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(Color.primary.opacity(0.88))
                                    .frame(width: 32, height: 32)
                                    .contentShape(Circle())
                            }
                            .buttonStyle(TactileButtonStyle(hoverScale: 1.12, pressScale: 0.88))
                            .help("上一首")

                            Button(action: model.toggle) {
                                Image(systemName: model.playback.isPlaying ? "pause.fill" : "play.fill")
                                    .font(.system(size: 14.5, weight: .bold))
                                    .foregroundStyle(isLight ? Color.white : Color.black.opacity(0.88))
                                    .frame(width: 34, height: 34)
                                    .background(
                                        Circle()
                                            .fill(LinearGradient(colors: [primary, secondary], startPoint: .topLeading, endPoint: .bottomTrailing))
                                            .shadow(color: primary.opacity(0.45), radius: 6, y: 1.5)
                                    )
                            }
                            .buttonStyle(TactileButtonStyle(hoverScale: 1.08, pressScale: 0.90))
                            .help(model.playback.isPlaying ? "暂停" : "播放")

                            Button(action: model.nextTrack) {
                                Image(systemName: "forward.fill")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(Color.primary.opacity(0.88))
                                    .frame(width: 32, height: 32)
                                    .contentShape(Circle())
                            }
                            .buttonStyle(TactileButtonStyle(hoverScale: 1.12, pressScale: 0.88))
                            .help("下一首")
                        }
                        .padding(.horizontal, 12)
                        .frame(width: 158, height: 42)
                    }
                    .frame(width: 158, height: 42)
                    .shadow(color: Color.black.opacity(shown ? (isLight ? 0.14 : 0.34) : 0), radius: shown ? 15 : 3, y: shown ? 7 : 1)

                    Spacer(minLength: 0)

                    // Right quick-sync glass droplet
                    LiquidGlassVessel(cornerRadius: 18, isClear: useClearGlass) {
                        Button {
                            model.lyricsOffset = min(1.0, model.lyricsOffset + 0.10)
                            model.save()
                        } label: {
                            Text("+0.1s")
                                .font(.system(size: 10.5, weight: .semibold).monospacedDigit())
                                .foregroundStyle(Color.primary.opacity(0.84))
                                .frame(width: 56, height: 36)
                                .contentShape(Capsule())
                        }
                        .buttonStyle(TactileButtonStyle(hoverScale: 1.06, pressScale: 0.92))
                        .help("歌词提前 0.1 秒")
                    }
                    .frame(width: 56, height: 36)
                    .shadow(color: Color.black.opacity(shown ? (isLight ? 0.11 : 0.28) : 0), radius: shown ? 12 : 2, y: shown ? 6 : 1)
                }
                .frame(width: 328, height: 42)
                .scaleEffect((shown || reduceMotion) ? 1.0 : 0.88, anchor: .top)
                .offset(y: (shown || reduceMotion) ? 0 : -18)
                .opacity(shown ? 1 : 0)
                .animation(
                    reduceMotion
                        ? .easeInOut(duration: 0.14)
                        : (shown
                            ? .spring(response: 0.36, dampingFraction: 0.76, blendDuration: 0.1).delay(0.03)
                            : .spring(response: 0.20, dampingFraction: 0.94, blendDuration: 0.08)),
                    value: shown
                )
            }
            .padding(.top, 6)
            .frame(width: 372, height: 244, alignment: .top)
        }
    }
}

@MainActor final class HoverGlassCardController {
    private let model: LyricModel
    private let presentation = HoverCardPresentationState()
    private let onOpenSettings: () -> Void
    private var panel: NSPanel?
    private var anchorRect: NSRect = .zero
    private var cardScreenRect: NSRect = .zero
    private var openIntentWorkItem: DispatchWorkItem?
    private var closeWorkItem: DispatchWorkItem?
    private var orderOutWorkItem: DispatchWorkItem?
    private var globalMonitor: Any?
    private var localMonitor: Any?
    private(set) var isVisible = false

    private let cardSize = NSSize(width: 328, height: 196)
    private let panelSize = NSSize(width: 372, height: 244)
    private let sidePad: CGFloat = 22
    private let topPad: CGFloat = 6

    init(model: LyricModel, onOpenSettings: @escaping () -> Void) {
        self.model = model
        self.onOpenSettings = onOpenSettings
    }

    deinit {
        if let globalMonitor { NSEvent.removeMonitor(globalMonitor) }
        if let localMonitor { NSEvent.removeMonitor(localMonitor) }
    }

    func show(anchoredTo screenRect: NSRect) {
        anchorRect = screenRect
        closeWorkItem?.cancel()
        closeWorkItem = nil
        orderOutWorkItem?.cancel()
        orderOutWorkItem = nil

        if isVisible {
            positionPanel(for: screenRect)
            if !presentation.isPresented {
                // Seamlessly reverse an in-flight retract spring with velocity continuity
                presentation.isPresented = true
            }
            return
        }

        // Brief 40ms hover-intent filter prevents stray cursor brush-overs from flickering the card
        openIntentWorkItem?.cancel()
        let intent = DispatchWorkItem { [weak self] in
            guard let self else { return }
            let loc = NSEvent.mouseLocation
            guard self.anchorRect.insetBy(dx: -8, dy: -6).contains(loc) else { return }
            self.presentNow(anchoredTo: self.anchorRect)
        }
        openIntentWorkItem = intent
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.04, execute: intent)
    }

    private func presentNow(anchoredTo screenRect: NSRect) {
        let panel = ensurePanel()
        positionPanel(for: screenRect)

        isVisible = true
        presentation.isPresented = false
        panel.alphaValue = 1
        panel.orderFrontRegardless()
        installMonitors()

        // Trigger SwiftUI spring on the next runloop tick so initial collapsed state is committed first
        DispatchQueue.main.async { [weak self] in
            guard let self, self.isVisible else { return }
            self.presentation.isPresented = true
        }
    }

    private func positionPanel(for screenRect: NSRect) {
        guard let panel else { return }
        let screen = NSScreen.screens.first(where: { $0.frame.intersects(screenRect) }) ?? NSScreen.main
        let visible = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)

        var cardOriginX = round(screenRect.midX - cardSize.width / 2)
        cardOriginX = min(visible.maxX - cardSize.width - 8, max(visible.minX + 8, cardOriginX))
        let cardTopY = round(screenRect.minY - 6)
        let cardOriginY = cardTopY - cardSize.height
        cardScreenRect = NSRect(x: cardOriginX, y: cardOriginY, width: cardSize.width, height: cardSize.height)

        // Panel stays fixed at final frame (with shadow padding); card animates inside on the GPU
        let panelOriginX = cardOriginX - sidePad
        let panelTopY = cardTopY + topPad
        let panelOriginY = panelTopY - panelSize.height
        let frame = NSRect(x: panelOriginX, y: panelOriginY, width: panelSize.width, height: panelSize.height)
        if panel.frame != frame {
            panel.setFrame(frame, display: false)
        }
    }

    func hide(immediate: Bool = false) {
        openIntentWorkItem?.cancel()
        openIntentWorkItem = nil
        closeWorkItem?.cancel()
        closeWorkItem = nil
        orderOutWorkItem?.cancel()
        orderOutWorkItem = nil

        guard isVisible, let panel else { return }
        isVisible = false
        removeMonitors()

        if immediate || NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
            presentation.isPresented = false
            panel.orderOut(nil)
            return
        }

        // Smooth GPU retract back up into the menu bar
        presentation.isPresented = false
        let out = DispatchWorkItem { [weak self] in
            guard let self, !self.isVisible, !self.presentation.isPresented else { return }
            self.panel?.orderOut(nil)
        }
        orderOutWorkItem = out
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.26, execute: out)
    }

    private func ensurePanel() -> NSPanel {
        if let panel { return panel }
        let p = NSPanel(
            contentRect: NSRect(origin: .zero, size: panelSize),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        p.level = .popUpMenu
        p.isOpaque = false
        p.backgroundColor = .clear
        p.hasShadow = false // Shadow rendered inside SwiftUI so it scales & fades smoothly on GPU
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        p.contentViewController = NSHostingController(rootView: HoverGlassCardView(model: model, presentation: presentation) { [weak self] in
            self?.hide(immediate: true)
            self?.onOpenSettings()
        })
        panel = p
        return p
    }

    private func installMonitors() {
        removeMonitors()
        globalMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.mouseMoved, .leftMouseDown, .rightMouseDown]) { [weak self] event in
            Task { @MainActor [weak self] in
                self?.handlePointerEvent(event)
            }
        }
        localMonitor = NSEvent.addLocalMonitorForEvents(matching: [.mouseMoved, .leftMouseDown]) { [weak self] event in
            self?.handlePointerEvent(event)
            return event
        }
    }

    private func removeMonitors() {
        if let globalMonitor { NSEvent.removeMonitor(globalMonitor); self.globalMonitor = nil }
        if let localMonitor { NSEvent.removeMonitor(localMonitor); self.localMonitor = nil }
    }

    private func handlePointerEvent(_ event: NSEvent) {
        guard isVisible else { return }
        let loc = NSEvent.mouseLocation
        let cardArea = cardScreenRect.insetBy(dx: -8, dy: -8)
        let anchorArea = anchorRect.insetBy(dx: -6, dy: -4)
        let bridgeMinX = min(anchorArea.minX, cardArea.minX)
        let bridgeMaxX = max(anchorArea.maxX, cardArea.maxX)
        let bridgeArea = NSRect(
            x: bridgeMinX,
            y: cardScreenRect.maxY - 2,
            width: max(0, bridgeMaxX - bridgeMinX),
            height: max(0, anchorRect.minY - cardScreenRect.maxY + 8)
        )
        let inside = cardArea.contains(loc) || anchorArea.contains(loc) || bridgeArea.contains(loc)

        if event.type == .leftMouseDown || event.type == .rightMouseDown {
            if !inside { hide(immediate: true) }
            return
        }

        if inside {
            closeWorkItem?.cancel()
            closeWorkItem = nil
            orderOutWorkItem?.cancel()
            orderOutWorkItem = nil
            if !presentation.isPresented {
                presentation.isPresented = true
            }
        } else if closeWorkItem == nil {
            let work = DispatchWorkItem { [weak self] in
                self?.hide()
            }
            closeWorkItem = work
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.22, execute: work)
        }
    }
}
