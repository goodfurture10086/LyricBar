import Foundation
import Metal
import IOSurface
import CoreText
import CoreGraphics
import AppKit
import simd

/// GPU uniforms layout strictly 16-byte aligned between Swift and MSL.
struct MetalLyricUniforms {
    var viewSizeAndScale: SIMD4<Float>      // (viewW, viewH, backingScale, time)
    var lyricBounds: SIMD4<Float>           // (leftInset, rightBound, overflows, isLight)
    var currentMetrics: SIMD4<Float>        // (atlasW, atlasH, baseX, baseY)
    var currentAnim: SIMD4<Float>           // (enterAlpha, enterOffsetY, enterScale, enterBlur)
    var exitingMetrics: SIMD4<Float>        // (texW, texH, baseX, baseY)
    var exitingAnim: SIMD4<Float>           // (exitAlpha, exitOffsetY, exitScale, exitBlur)
    var wavefrontAndEffects: SIMD4<Float>   // (wavefrontX, spotlightEnabled, refractionEnabled, lineEffect)
    var indicatorParams: SIMD4<Float>       // (indicatorMode, isPlaying, indicatorCenterX, audioEnergy)
    var audioBands03: SIMD4<Float>          // (band0, band1, band2, band3)
    var audioBand4AndCounts: SIMD4<Float>   // (band4, glyphCount, hasExiting, reduceMotion)
    var palette0: SIMD4<Float>              // (r, g, b, unsungAlpha)
    var palette1: SIMD4<Float>              // (r, g, b, motionStyle)
    var palette2: SIMD4<Float>              // (r, g, b, vinylAngle)
    var dustParams: SIMD4<Float>            // (transitionT, cursorCenterX, cursorHalfWidth, motionStrength)
}

/// Per-glyph isolated-cell kinetic transform (4 x float4 = 64 bytes, 16-byte aligned).
struct MetalGlyphGPU {
    var layoutAndAtlas: SIMD4<Float>        // (screenCenterX, halfWidth, atlasCenterX, progress)
    var transformA: SIMD4<Float>            // (scaleX, scaleY, yLift, shear)
    var transformB: SIMD4<Float>            // (alpha, boldBlend, glyphBlur, sustain)
    var colorAndExtras: SIMD4<Float>        // (r, g, b, sheenBoost)
}

/// Zero-copy 120fps Metal Kinetic Typography & Liquid Refraction renderer backed by
/// double-buffered IOSurfaces. Each active glyph is isolated in its own padded atlas cell
/// so elastic kerning, calligraphic shear, 3D perspective flips, and per-glyph GPU Gaussian
/// blur never bleed into neighboring characters.
@MainActor final class MetalLyricRenderer {
    static let maxGlyphs = 128
    static let atlasCellGap: CGFloat = 10.0

    private let device: MTLDevice
    private let commandQueue: MTLCommandQueue
    private let pipeline: MTLRenderPipelineState
    private let glyphBuffer: MTLBuffer

    private var surfaces: [IOSurface] = []
    private var renderTextures: [MTLTexture] = []
    private var targetPixelSize: (w: Int, h: Int) = (0, 0)
    private var currentBufferIndex = 0
    private let emptyMaskTexture: MTLTexture

    struct LineAtlas {
        let key: String
        let mediumTexture: MTLTexture        // isolated padded glyph cells for active kinetic transforms
        let boldTexture: MTLTexture          // isolated padded bold cells for optical weight bloom
        let compactTexture: MTLTexture       // tight-packed whole line for seamless exiting transitions
        let atlasWidth: CGFloat
        let atlasHeight: CGFloat
        let compactWidth: CGFloat
        let compactHeight: CGFloat
        let padding: CGFloat
        let glyphAtlasCenters: [CGFloat]     // center X of each glyph inside mediumTexture/boldTexture
    }

    init?() {
        guard let device = MTLCreateSystemDefaultDevice(),
              let queue = device.makeCommandQueue() else { return nil }
        self.device = device
        self.commandQueue = queue

        do {
            let library = try device.makeLibrary(source: Self.mslShaderSource, options: nil)
            guard let vertexFn = library.makeFunction(name: "lyricVertex"),
                  let fragmentFn = library.makeFunction(name: "lyricFragment") else { return nil }
            let desc = MTLRenderPipelineDescriptor()
            desc.vertexFunction = vertexFn
            desc.fragmentFunction = fragmentFn
            desc.colorAttachments[0].pixelFormat = .bgra8Unorm
            self.pipeline = try device.makeRenderPipelineState(descriptor: desc)
        } catch {
            return nil
        }

        guard let gBuf = device.makeBuffer(
            length: MemoryLayout<MetalGlyphGPU>.stride * Self.maxGlyphs,
            options: .storageModeShared
        ) else { return nil }
        self.glyphBuffer = gBuf

        let emptyDesc = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .r8Unorm, width: 1, height: 1, mipmapped: false)
        emptyDesc.storageMode = .shared
        emptyDesc.usage = .shaderRead
        guard let emptyTex = device.makeTexture(descriptor: emptyDesc) else { return nil }
        var zeroByte: UInt8 = 0
        emptyTex.replace(region: MTLRegionMake2D(0, 0, 1, 1), mipmapLevel: 0, withBytes: &zeroByte, bytesPerRow: 1)
        self.emptyMaskTexture = emptyTex
    }

    private func ensureRenderTargets(pixelWidth: Int, pixelHeight: Int) -> Bool {
        let w = max(2, pixelWidth)
        let h = max(2, pixelHeight)
        if targetPixelSize == (w, h), renderTextures.count == 2 {
            return true
        }
        surfaces.removeAll()
        renderTextures.removeAll()

        let bytesPerRow = ((w * 4 + 15) / 16) * 16
        let props: [IOSurfacePropertyKey: Any] = [
            .width: w,
            .height: h,
            .bytesPerElement: 4,
            .bytesPerRow: bytesPerRow,
            .allocSize: bytesPerRow * h,
            .pixelFormat: UInt32(kCVPixelFormatType_32BGRA)
        ]

        let texDesc = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: w, height: h, mipmapped: false)
        texDesc.usage = [.renderTarget, .shaderRead]
        texDesc.storageMode = .shared

        for _ in 0..<2 {
            guard let surface = IOSurface(properties: props),
                  let tex = device.makeTexture(descriptor: texDesc, iosurface: surface, plane: 0) else {
                return false
            }
            surfaces.append(surface)
            renderTextures.append(tex)
        }
        targetPixelSize = (w, h)
        currentBufferIndex = 0
        return true
    }

    /// Rasterizes a line's glyphs into isolated padded cells (for active kinetic transforms)
    /// plus a compact whole-line mask (for seamless exiting line transitions).
    func buildLineAtlas(
        key: String,
        glyphs: [(x: CGFloat, width: CGFloat, ctMedium: CTLine, ctBold: CTLine)],
        totalWidth: CGFloat,
        textHeight: CGFloat,
        ascent: CGFloat,
        scale: CGFloat
    ) -> LineAtlas? {
        let pad: CGFloat = 6.0
        let gap = Self.atlasCellGap
        let cappedGlyphs = Array(glyphs.prefix(Self.maxGlyphs))

        var cursor = pad
        var centers: [CGFloat] = []
        centers.reserveCapacity(cappedGlyphs.count)
        var drawOrigins: [CGFloat] = []
        drawOrigins.reserveCapacity(cappedGlyphs.count)
        for item in cappedGlyphs {
            drawOrigins.append(cursor)
            centers.append(cursor + item.width * 0.5)
            cursor += item.width + gap
        }

        let atlasLogicalW = max(2, ceil(cursor + pad))
        let atlasLogicalH = max(2, ceil(textHeight + pad * 2))
        let compactLogicalW = max(2, ceil(totalWidth + pad * 2))
        let compactLogicalH = atlasLogicalH

        func renderMask(width logicalW: CGFloat, height logicalH: CGFloat, origins: [CGFloat], useBold: Bool) -> MTLTexture? {
            let pw = min(8192, max(2, Int(ceil(logicalW * scale))))
            let ph = min(256, max(2, Int(ceil(logicalH * scale))))
            let colorSpace = CGColorSpaceCreateDeviceGray()
            guard let ctx = CGContext(
                data: nil,
                width: pw,
                height: ph,
                bitsPerComponent: 8,
                bytesPerRow: pw,
                space: colorSpace,
                bitmapInfo: CGImageAlphaInfo.none.rawValue
            ), let data = ctx.data else { return nil }

            ctx.setFillColor(gray: 0, alpha: 1)
            ctx.fill(CGRect(x: 0, y: 0, width: pw, height: ph))
            ctx.setShouldAntialias(true)
            ctx.setAllowsAntialiasing(true)
            ctx.setShouldSmoothFonts(true)
            ctx.setAllowsFontSubpixelPositioning(true)
            ctx.setShouldSubpixelPositionFonts(true)

            ctx.scaleBy(x: scale, y: scale)
            ctx.translateBy(x: 0, y: logicalH)
            ctx.scaleBy(x: 1, y: -1)

            ctx.setFillColor(gray: 1, alpha: 1)
            ctx.textMatrix = CGAffineTransform(scaleX: 1, y: -1)
            let baselineY = pad + ascent
            for (idx, item) in cappedGlyphs.enumerated() {
                ctx.textPosition = CGPoint(x: origins[idx], y: baselineY)
                CTLineDraw(useBold ? item.ctBold : item.ctMedium, ctx)
            }

            let desc = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .r8Unorm, width: pw, height: ph, mipmapped: false)
            desc.storageMode = .shared
            desc.usage = .shaderRead
            guard let tex = device.makeTexture(descriptor: desc) else { return nil }
            tex.replace(region: MTLRegionMake2D(0, 0, pw, ph), mipmapLevel: 0, withBytes: data, bytesPerRow: pw)
            return tex
        }

        let compactOrigins = cappedGlyphs.map { pad + $0.x }
        guard let medTex = renderMask(width: atlasLogicalW, height: atlasLogicalH, origins: drawOrigins, useBold: false),
              let boldTex = renderMask(width: atlasLogicalW, height: atlasLogicalH, origins: drawOrigins, useBold: true),
              let compactTex = renderMask(width: compactLogicalW, height: compactLogicalH, origins: compactOrigins, useBold: false) else {
            return nil
        }

        return LineAtlas(
            key: key,
            mediumTexture: medTex,
            boldTexture: boldTex,
            compactTexture: compactTex,
            atlasWidth: atlasLogicalW,
            atlasHeight: atlasLogicalH,
            compactWidth: compactLogicalW,
            compactHeight: compactLogicalH,
            padding: pad,
            glyphAtlasCenters: centers
        )
    }

    func buildTitleAtlas(key: String, title: String, font: NSFont, scale: CGFloat) -> LineAtlas? {
        let attrs: [NSAttributedString.Key: Any] = [
            .font: font,
            NSAttributedString.Key(kCTForegroundColorFromContextAttributeName as String): true
        ]
        let ctLine = CTLineCreateWithAttributedString(NSAttributedString(string: title, attributes: attrs))
        let width = CGFloat(CTLineGetTypographicBounds(ctLine, nil, nil, nil))
        let height = ceil(font.ascender - font.descender)
        return buildLineAtlas(
            key: key,
            glyphs: [(x: 0, width: width, ctMedium: ctLine, ctBold: ctLine)],
            totalWidth: width,
            textHeight: height,
            ascent: font.ascender,
            scale: scale
        )
    }

    func render(
        viewWidth: CGFloat,
        viewHeight: CGFloat,
        scale: CGFloat,
        uniforms: MetalLyricUniforms,
        glyphs: [MetalGlyphGPU],
        currentAtlas: LineAtlas?,
        exitingAtlas: LineAtlas?
    ) -> IOSurface? {
        let pw = Int(ceil(viewWidth * scale))
        let ph = Int(ceil(viewHeight * scale))
        guard ensureRenderTargets(pixelWidth: pw, pixelHeight: ph) else { return nil }

        let idx = currentBufferIndex
        currentBufferIndex = (currentBufferIndex + 1) % 2
        let targetTex = renderTextures[idx]
        let targetSurface = surfaces[idx]

        let copyCount = min(Self.maxGlyphs, glyphs.count)
        if copyCount > 0 {
            let dst = glyphBuffer.contents().bindMemory(to: MetalGlyphGPU.self, capacity: Self.maxGlyphs)
            glyphs.withUnsafeBufferPointer { src in
                if let base = src.baseAddress {
                    dst.update(from: base, count: copyCount)
                }
            }
        }

        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = targetTex
        pass.colorAttachments[0].loadAction = .clear
        pass.colorAttachments[0].storeAction = .store
        pass.colorAttachments[0].clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0)

        guard let cmd = commandQueue.makeCommandBuffer(),
              let enc = cmd.makeRenderCommandEncoder(descriptor: pass) else { return nil }

        enc.setRenderPipelineState(pipeline)
        var u = uniforms
        enc.setFragmentBytes(&u, length: MemoryLayout<MetalLyricUniforms>.stride, index: 0)
        enc.setFragmentBuffer(glyphBuffer, offset: 0, index: 1)
        enc.setFragmentTexture(currentAtlas?.mediumTexture ?? emptyMaskTexture, index: 0)
        enc.setFragmentTexture(currentAtlas?.boldTexture ?? emptyMaskTexture, index: 1)
        enc.setFragmentTexture(exitingAtlas?.compactTexture ?? emptyMaskTexture, index: 2)
        enc.setFragmentTexture(currentAtlas?.compactTexture ?? emptyMaskTexture, index: 3)
        enc.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        enc.endEncoding()

        cmd.commit()
        cmd.waitUntilCompleted()
        return targetSurface
    }

    // MARK: - 120fps Kinetic Typography, Elastic Kerning, Calligraphic Shear, 3D Flip & Liquid Refraction Shader

    private static let mslShaderSource = """
    #include <metal_stdlib>
    using namespace metal;

    struct Uniforms {
        float4 viewSizeAndScale;      // (viewW, viewH, scale, time)
        float4 lyricBounds;           // (leftInset, rightBound, overflows, isLight)
        float4 currentMetrics;        // (atlasW, atlasH, baseX, baseY)
        float4 currentAnim;           // (enterAlpha, enterOffsetY, enterScale, enterBlur)
        float4 exitingMetrics;        // (compactW, compactH, baseX, baseY)
        float4 exitingAnim;           // (exitAlpha, exitOffsetY, exitScale, exitBlur)
        float4 wavefrontAndEffects;   // (wavefrontX, spotlightEnabled, refractionEnabled, lineEffect)
        float4 indicatorParams;       // (indicatorMode, isPlaying, indicatorCenterX, audioEnergy)
        float4 audioBands03;          // (b0, b1, b2, b3)
        float4 audioBand4AndCounts;   // (b4, glyphCount, hasExiting, reduceMotion)
        float4 palette0;              // (r, g, b, unsungAlpha)
        float4 palette1;              // (r, g, b, motionStyle)
        float4 palette2;              // (r, g, b, vinylAngle)
        float4 dustParams;            // (transitionT, cursorCenterX, cursorHalfWidth, motionStrength)
    };

    struct GlyphGPU {
        float4 layoutAndAtlas;        // (screenCenterX, halfWidth, atlasCenterX, progress)
        float4 transformA;            // (scaleX, scaleY, yLift, shear)
        float4 transformB;            // (alpha, boldBlend, glyphBlur, sustain)
        float4 colorAndExtras;        // (r, g, b, sheenBoost)
    };

    struct VertexOut {
        float4 position [[position]];
        float2 uv;
    };

    vertex VertexOut lyricVertex(uint vid [[vertex_id]]) {
        float2 pos[3] = { float2(-1.0, -1.0), float2(3.0, -1.0), float2(-1.0, 3.0) };
        float2 uv[3]  = { float2(0.0, 1.0),   float2(2.0, 1.0),  float2(0.0, -1.0) };
        VertexOut out;
        out.position = float4(pos[vid], 0.0, 1.0);
        out.uv = uv[vid];
        return out;
    }

    static float sdRoundedBox(float2 p, float2 b, float r) {
        float2 q = abs(p) - b + r;
        return min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - r;
    }

    static float sampleMask(texture2d<float> tex, sampler s, float2 localPt, float2 texSize) {
        if (texSize.x <= 1.0 || texSize.y <= 1.0) return 0.0;
        float2 uv = localPt / texSize;
        if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) return 0.0;
        return tex.sample(s, uv).r;
    }

    // Cell-clamped mask sampling so Gaussian blur & refraction NEVER bleed from neighboring atlas cells
    static float sampleCellMask(texture2d<float> tex, sampler s, float2 localPt, float2 texSize, float minX, float maxX) {
        if (localPt.x < minX || localPt.x > maxX || localPt.y < 0.0 || localPt.y > texSize.y) return 0.0;
        return sampleMask(tex, s, localPt, texSize);
    }

    static float sampleBlurredCellMask(texture2d<float> tex, sampler s, float2 localPt, float2 texSize, float radius, float minX, float maxX) {
        if (radius <= 0.14) {
            return sampleCellMask(tex, s, localPt, texSize, minX, maxX);
        }
        float r = radius;
        float d = r * 0.7071;
        float acc = sampleCellMask(tex, s, localPt, texSize, minX, maxX) * 0.24;
        acc += sampleCellMask(tex, s, localPt + float2( r,  0.0), texSize, minX, maxX) * 0.12;
        acc += sampleCellMask(tex, s, localPt + float2(-r,  0.0), texSize, minX, maxX) * 0.12;
        acc += sampleCellMask(tex, s, localPt + float2( 0.0,  r), texSize, minX, maxX) * 0.12;
        acc += sampleCellMask(tex, s, localPt + float2( 0.0, -r), texSize, minX, maxX) * 0.12;
        acc += sampleCellMask(tex, s, localPt + float2( d,  d),   texSize, minX, maxX) * 0.07;
        acc += sampleCellMask(tex, s, localPt + float2(-d,  d),   texSize, minX, maxX) * 0.07;
        acc += sampleCellMask(tex, s, localPt + float2( d, -d),   texSize, minX, maxX) * 0.07;
        acc += sampleCellMask(tex, s, localPt + float2(-d, -d),   texSize, minX, maxX) * 0.07;
        return acc;
    }

    static float sampleBlurredMask(texture2d<float> tex, sampler s, float2 localPt, float2 texSize, float radius) {
        if (radius <= 0.14) return sampleMask(tex, s, localPt, texSize);
        float r = radius;
        float d = r * 0.7071;
        float acc = sampleMask(tex, s, localPt, texSize) * 0.24;
        acc += sampleMask(tex, s, localPt + float2( r,  0.0), texSize) * 0.12;
        acc += sampleMask(tex, s, localPt + float2(-r,  0.0), texSize) * 0.12;
        acc += sampleMask(tex, s, localPt + float2( 0.0,  r), texSize) * 0.12;
        acc += sampleMask(tex, s, localPt + float2( 0.0, -r), texSize) * 0.12;
        acc += sampleMask(tex, s, localPt + float2( d,  d),   texSize) * 0.07;
        acc += sampleMask(tex, s, localPt + float2(-d,  d),   texSize) * 0.07;
        acc += sampleMask(tex, s, localPt + float2( d, -d),   texSize) * 0.07;
        acc += sampleMask(tex, s, localPt + float2(-d, -d),   texSize) * 0.07;
        return acc;
    }

    static float3 samplePalette(float t, float3 c0, float3 c1, float3 c2) {
        float u = clamp(t, 0.0, 1.0);
        if (u < 0.5) return mix(c0, c1, u * 2.0);
        return mix(c1, c2, (u - 0.5) * 2.0);
    }

    static float hash21(float2 p) {
        p = fract(p * float2(123.34, 456.21));
        p += dot(p, p + 45.32);
        return fract(p.x * p.y);
    }

    static float valueNoise(float2 p) {
        float2 i = floor(p);
        float2 f = fract(p);
        f = f * f * (3.0 - 2.0 * f);
        float a = hash21(i);
        float b = hash21(i + float2(1.0, 0.0));
        float c = hash21(i + float2(0.0, 1.0));
        float d = hash21(i + float2(1.0, 1.0));
        return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
    }

    static float4 alphaOver(float4 dst, float4 src) {
        return src + dst * (1.0 - src.a);
    }

    fragment float4 lyricFragment(
        VertexOut in [[stage_in]],
        constant Uniforms &u [[buffer(0)]],
        constant GlyphGPU *glyphs [[buffer(1)]],
        texture2d<float> currentMed [[texture(0)]],
        texture2d<float> currentBold [[texture(1)]],
        texture2d<float> exitingCompact [[texture(2)]],
        texture2d<float> currentCompact [[texture(3)]]
    ) {
        constexpr sampler linearSamp(filter::linear, address::clamp_to_edge);

        float2 viewSize = u.viewSizeAndScale.xy;
        float time = u.viewSizeAndScale.w;
        float2 p = in.uv * viewSize;

        float leftInset = u.lyricBounds.x;
        float rightBound = u.lyricBounds.y;
        bool overflows = u.lyricBounds.z > 0.5;
        bool isLight = u.lyricBounds.w > 0.5;
        bool spotlightOn = u.wavefrontAndEffects.y > 0.5;
        bool refractionOn = u.wavefrontAndEffects.z > 0.5;
        int lineEffect = int(u.wavefrontAndEffects.w + 0.5);
        int indicatorMode = int(u.indicatorParams.x + 0.5);
        bool isPlaying = u.indicatorParams.y > 0.5;
        float indicatorCX = u.indicatorParams.z;
        float audioEnergy = u.indicatorParams.w;
        int glyphCount = int(u.audioBand4AndCounts.y + 0.5);
        bool hasExiting = u.audioBand4AndCounts.z > 0.5;
        bool reduceMotion = u.audioBand4AndCounts.w > 0.5;
        int motionStyle = int(u.palette1.w + 0.5);
        float transT = clamp(u.dustParams.x, 0.0, 1.0);
        bool inTransition = hasExiting && transT < 0.999;

        float3 pal0 = u.palette0.rgb;
        float3 pal1 = u.palette1.rgb;
        float3 pal2 = u.palette2.rgb;
        float unsungBaseAlpha = u.palette0.a;
        float3 baseInk = isLight ? float3(0.06, 0.07, 0.09) : float3(1.0, 1.0, 1.0);

        float4 outColor = float4(0.0);

        // 1. Leading Audio-Reactive Spectrum / Spinning Mini Vinyl
        if (indicatorMode < 2 && p.x < leftInset + 2.0) {
            float cy = viewSize.y * 0.5;
            if (indicatorMode == 0) {
                if (isPlaying) {
                    float bands[5] = {
                        u.audioBands03.x, u.audioBands03.y, u.audioBands03.z,
                        u.audioBands03.w, u.audioBand4AndCounts.x
                    };
                    float barW = 1.5;
                    float spacing = 1.3;
                    float totalW = barW * 5.0 + spacing * 4.0;
                    float startX = indicatorCX - totalW * 0.5 + barW * 0.5;
                    for (int i = 0; i < 5; i++) {
                        float bx = startX + float(i) * (barW + spacing);
                        float h = clamp(bands[i], 2.2, 11.4);
                        float dist = sdRoundedBox(p - float2(bx, cy), float2(barW * 0.5, h * 0.5), barW * 0.5);
                        float cov = smoothstep(0.65, -0.35, dist);
                        if (cov > 0.001) {
                            float3 col = samplePalette(float(i) / 4.0, pal0, pal1, pal2);
                            float a = cov * (0.74 + 0.26 * (h / 11.4));
                            outColor = alphaOver(outColor, float4(col * a, a));
                        }
                    }
                } else {
                    float2 q = p - float2(indicatorCX + 0.5, cy);
                    float d1 = -q.x - 2.6;
                    float d2 = (q.x - 3.0) * 0.55 + abs(q.y) - 1.9;
                    float tri = max(d1, d2);
                    float cov = smoothstep(0.6, -0.4, tri);
                    if (cov > 0.001) {
                        float a = cov * 0.72;
                        outColor = alphaOver(outColor, float4(pal0 * a, a));
                    }
                }
            } else if (indicatorMode == 1) {
                float2 q = p - float2(indicatorCX, cy);
                float r = length(q);
                float discR = 6.4;
                float discCov = smoothstep(discR + 0.45, discR - 0.45, r);
                if (discCov > 0.001) {
                    float angle = atan2(q.y, q.x) - u.palette2.w;
                    float sheen = pow(max(0.0, cos(angle * 2.0 - 0.8)), 6.0) * smoothstep(2.4, 5.6, r);
                    float groove = 0.04 * sin(r * 7.5) * smoothstep(2.6, 5.8, r);
                    float3 vinylCol = float3(0.11, 0.115, 0.13) + sheen * 0.26 + groove;
                    float labelCov = smoothstep(2.85, 2.25, r);
                    float3 labelCol = mix(pal0, pal1, 0.4 + 0.2 * sin(angle));
                    float3 col = mix(vinylCol, labelCol, labelCov);
                    float holeCov = smoothstep(1.15, 0.75, r);
                    col = mix(col, float3(0.05), holeCov);
                    float rim = smoothstep(0.55, 0.0, abs(r - (discR - 0.3))) * (0.20 + audioEnergy * 0.18);
                    col += pal0 * rim;
                    float a = discCov * 0.94;
                    outColor = alphaOver(outColor, float4(col * a, a));
                }
            }
        }

        // 2. Lyric Viewport
        if (p.x >= leftInset - 1.0 && p.x <= rightBound + 1.0) {
            float edgeFade = 1.0;
            if (overflows) {
                edgeFade = smoothstep(leftInset, leftInset + 10.0, p.x)
                         * smoothstep(rightBound, rightBound - 15.0, p.x);
            } else {
                edgeFade = smoothstep(leftInset - 1.0, leftInset + 1.0, p.x)
                         * smoothstep(rightBound + 1.0, rightBound - 1.0, p.x);
            }

            if (edgeFade > 0.001) {
                float4 stage = float4(0.0);
                float stageMidX = (leftInset + rightBound) * 0.5;
                float stageMidY = viewSize.y * 0.5;
                float stageW = max(1.0, rightBound - leftInset);
                float stageNormX = clamp((p.x - leftInset) / stageW, 0.0, 1.0);

                // Subtle moving ambient spotlight
                float wfX = u.wavefrontAndEffects.x;
                if (spotlightOn && !reduceMotion && isPlaying && wfX > leftInset - 24.0 && wfX < rightBound + 24.0) {
                    bool isStageCursor = (motionStyle == 6);
                    float2 spotRadius = isStageCursor ? float2(30.0, 12.0) : float2(22.0, 9.5);
                    float2 dSpot = (p - float2(wfX, stageMidY)) / spotRadius;
                    float spot = exp(-dot(dSpot, dSpot) * (isStageCursor ? 1.35 : 1.65));
                    float boost = isStageCursor ? 1.60 : (motionStyle == 7 ? (0.85 + 1.05 * audioEnergy) : 1.0);
                    float spotAlpha = spot * (isLight ? 0.09 : 0.16) * boost * u.currentAnim.x;
                    stage = alphaOver(stage, float4(pal0 * spotAlpha, spotAlpha));
                }

                // Style 6 (Stage Cursor / 剧场光针): sleek 120fps spring-gliding glowing hairline needle
                if (motionStyle == 6 && !reduceMotion && glyphCount > 0 && u.dustParams.z > 0.5) {
                    float curCX = u.dustParams.y;
                    float curHalfW = u.dustParams.z;
                    float curY = viewSize.y - 2.1;
                    float dist = sdRoundedBox(p - float2(curCX, curY), float2(curHalfW, 0.78), 0.78);
                    float cov = smoothstep(0.55, -0.35, dist) * u.currentAnim.x;
                    float2 dGlow = (p - float2(curCX, curY - 1.5)) / float2(curHalfW + 9.0, 6.5);
                    float rimGlow = exp(-dot(dGlow, dGlow) * 1.6) * (isLight ? 0.12 : 0.22) * u.currentAnim.x;
                    if (rimGlow > 0.002) stage = alphaOver(stage, float4(pal0 * rimGlow, rimGlow));
                    if (cov > 0.002) {
                        float3 needleCol = mix(pal0, float3(1.0), isLight ? 0.15 : 0.45);
                        stage = alphaOver(stage, float4(needleCol * cov, cov));
                    }
                }

                float curtainProgress = -0.20 + transT * 1.40;
                float rippleDist = length((p - float2(stageMidX, stageMidY)) / float2(stageW * 0.52, 14.0));
                float rippleFront = transT * 1.45;
                float rippleRing = inTransition && !reduceMotion && lineEffect == 4
                    ? exp(-pow((rippleDist - rippleFront) / 0.16, 2.0)) * sin(transT * 3.14159)
                    : 0.0;

                // 2A. Exiting Line (uses compact whole-line texture across all 8 GPU transitions)
                if (inTransition && u.exitingAnim.x > 0.003) {
                    float exitAlpha = u.exitingAnim.x;
                    float exitOffsetY = u.exitingAnim.y;
                    float exitScale = max(0.5, u.exitingAnim.z);
                    float exitBlur = u.exitingAnim.w;
                    float2 extraOffset = float2(0.0);

                    if (!reduceMotion) {
                        if (lineEffect == 3) {
                            float maskOut = smoothstep(curtainProgress - 0.14, curtainProgress + 0.12, stageNormX);
                            exitAlpha = maskOut * (1.0 - smoothstep(0.75, 1.0, transT));
                            exitOffsetY = 0.0; exitScale = 1.0; exitBlur = (1.0 - maskOut) * 1.8;
                        } else if (lineEffect == 4) {
                            float maskOut = smoothstep(rippleFront - 0.18, rippleFront + 0.16, rippleDist);
                            exitAlpha = maskOut * (1.0 - smoothstep(0.72, 1.0, transT));
                            exitOffsetY = 0.0; exitScale = 1.0 - 0.025 * (1.0 - maskOut); exitBlur = (1.0 - maskOut) * 2.4;
                            float2 dir = normalize((p - float2(stageMidX, stageMidY)) + float2(0.001));
                            extraOffset = dir * sin((rippleDist - rippleFront) * 18.0) * 1.2 * rippleRing;
                        } else if (lineEffect == 5) {
                            float localT = clamp((transT * 1.55) - stageNormX * 0.55, 0.0, 1.0);
                            float e = 1.0 - pow(1.0 - localT, 2.4);
                            exitAlpha = 1.0 - e; exitOffsetY = -e * 4.5; exitScale = 1.0; exitBlur = e * 2.0;
                        } else if (lineEffect == 6) {
                            float e = 1.0 - pow(1.0 - transT, 2.8);
                            exitAlpha = 1.0 - e; exitOffsetY = 0.0; extraOffset.x = -e * 5.0; exitScale = 1.0; exitBlur = e * 1.6;
                        } else if (lineEffect == 7) {
                            float e = 1.0 - pow(1.0 - transT, 2.6);
                            exitAlpha = 1.0 - e; exitOffsetY = 0.0; exitScale = 1.0 - 0.08 * e; exitBlur = e * 3.6;
                        }
                    }

                    if (exitAlpha > 0.004) {
                        float2 sp = p + extraOffset;
                        sp = (sp - float2(stageMidX, stageMidY + exitOffsetY)) / exitScale + float2(stageMidX, stageMidY + exitOffsetY);
                        float2 local = sp - float2(u.exitingMetrics.z, u.exitingMetrics.w + exitOffsetY);

                        if (lineEffect == 1 && !reduceMotion) {
                            float m = sampleBlurredMask(exitingCompact, linearSamp, local, u.exitingMetrics.xy, exitBlur);
                            float2 driftCoord = local + float2(sin(local.y * 0.5 + transT * 4.0) * 1.5 * transT, transT * 6.5);
                            float mDrift = sampleMask(exitingCompact, linearSamp, driftCoord, u.exitingMetrics.xy);
                            float h = hash21(floor(driftCoord * 0.9));
                            float sparkle = smoothstep(0.52, 0.90, h) * sin(transT * 3.14159) * mDrift;
                            float a = clamp(m * max(0.0, 1.0 - transT * 1.55) + sparkle * 0.72, 0.0, 1.0) * exitAlpha;
                            if (a > 0.001) {
                                stage = alphaOver(stage, float4(mix(pal0, float3(1.0), sparkle * 0.45) * a, a));
                            }
                        } else if (lineEffect == 6 && !reduceMotion && !isLight) {
                            float split = 1.35 * sin(transT * 3.14159);
                            float mR = sampleBlurredMask(exitingCompact, linearSamp, local + float2( split, 0.0), u.exitingMetrics.xy, exitBlur);
                            float mG = sampleBlurredMask(exitingCompact, linearSamp, local, u.exitingMetrics.xy, exitBlur);
                            float mB = sampleBlurredMask(exitingCompact, linearSamp, local + float2(-split, 0.0), u.exitingMetrics.xy, exitBlur);
                            float mAvg = (mR + mG + mB) / 3.0;
                            if (mAvg > 0.001) {
                                float tNorm = clamp(local.x / max(1.0, u.exitingMetrics.x), 0.0, 1.0);
                                float3 col = samplePalette(tNorm, pal0, pal1, pal2);
                                stage = alphaOver(stage, float4(col * float3(mR, mG, mB) * exitAlpha, mAvg * exitAlpha));
                            }
                        } else {
                            float m = sampleBlurredMask(exitingCompact, linearSamp, local, u.exitingMetrics.xy, exitBlur);
                            if (m > 0.001) {
                                float tNorm = clamp(local.x / max(1.0, u.exitingMetrics.x), 0.0, 1.0);
                                float3 col = samplePalette(tNorm, pal0, pal1, pal2);
                                float a = m * exitAlpha;
                                stage = alphaOver(stage, float4(col * a, a));
                            }
                        }
                    }
                }

                // 2B. Current / Entering Line — Full Per-Glyph Kinetic Typography Engine
                float enterAlpha = u.currentAnim.x;
                float enterOffsetY = u.currentAnim.y;
                float enterScale = max(0.5, u.currentAnim.z);
                float enterBlur = u.currentAnim.w;
                float2 enterExtraOffset = float2(0.0);
                float prismEnterSplit = 0.0;

                if (inTransition && !reduceMotion) {
                    if (lineEffect == 3) {
                        float maskIn = 1.0 - smoothstep(curtainProgress - 0.14, curtainProgress + 0.12, stageNormX);
                        enterAlpha = maskIn; enterOffsetY = 0.0; enterScale = 1.0; enterBlur = (1.0 - maskIn) * 1.4;
                    } else if (lineEffect == 4) {
                        float maskIn = 1.0 - smoothstep(rippleFront - 0.16, rippleFront + 0.18, rippleDist);
                        enterAlpha = maskIn; enterOffsetY = 0.0; enterScale = 0.97 + 0.03 * maskIn; enterBlur = (1.0 - maskIn) * 2.0;
                        float2 dir = normalize((p - float2(stageMidX, stageMidY)) + float2(0.001));
                        enterExtraOffset = -dir * sin((rippleDist - rippleFront) * 18.0) * 1.1 * rippleRing;
                    } else if (lineEffect == 5) {
                        float localT = clamp((transT * 1.60) - stageNormX * 0.60, 0.0, 1.0);
                        float e = 1.0 - pow(1.0 - localT, 3.0);
                        enterAlpha = e; enterOffsetY = (1.0 - e) * 4.5; enterScale = 0.97 + 0.03 * e; enterBlur = (1.0 - e) * 1.8;
                    } else if (lineEffect == 6) {
                        float e = 1.0 - pow(1.0 - transT, 3.2);
                        enterAlpha = e; enterOffsetY = 0.0; enterExtraOffset.x = (1.0 - e) * 5.5; enterScale = 1.0;
                        enterBlur = (1.0 - e) * 1.5; prismEnterSplit = (1.0 - e) * 1.3;
                    } else if (lineEffect == 7) {
                        float e = 1.0 - pow(1.0 - transT, 3.0);
                        enterAlpha = e; enterOffsetY = 0.0; enterScale = 1.07 - 0.07 * e; enterBlur = (1.0 - e) * 3.0;
                    }
                }

                if (enterAlpha > 0.004) {
                    float2 sp = p + enterExtraOffset;
                    if (abs(enterScale - 1.0) > 0.001) {
                        sp = (sp - float2(stageMidX, stageMidY + enterOffsetY)) / enterScale + float2(stageMidX, stageMidY + enterOffsetY);
                    }

                    float pad = 6.0;
                    float2 atlasSize = u.currentMetrics.xy;
                    float lineBaseY = u.currentMetrics.w + enterOffsetY;
                    float gcy = atlasSize.y * 0.5;
                    float glyphH = max(1.0, atlasSize.y - pad * 2.0);

                    if (glyphCount <= 0) {
                        float2 titleLocal = sp - float2(u.currentMetrics.z, lineBaseY);
                        float m = sampleBlurredMask(currentCompact, linearSamp, titleLocal, float2(atlasSize.x, atlasSize.y), enterBlur);
                        if (m > 0.001) {
                            float a = m * 0.76 * enterAlpha;
                            stage = alphaOver(stage, float4(baseInk * a, a));
                        }
                    } else {
                        // Composite every glyph whose transformed screen bounds cover sp.x
                        // (supports elastic kerning, calligraphic shear, and 3D perspective flips cleanly!)
                        for (int i = 0; i < glyphCount; i++) {
                            GlyphGPU g = glyphs[i];
                            float scx = g.layoutAndAtlas.x;
                            float halfW = g.layoutAndAtlas.y;
                            float scaleX = max(0.08, g.transformA.x);
                            float scaleY = max(0.25, g.transformA.y);
                            float shear = g.transformA.w;
                            float gAlpha = g.transformB.x * enterAlpha;

                            if (gAlpha <= 0.004) continue;
                            float reach = halfW * scaleX + abs(shear) * (glyphH * 0.6) + 5.5;
                            if (abs(sp.x - scx) > reach) continue;

                            float atlasCX = g.layoutAndAtlas.z;
                            float prog = g.layoutAndAtlas.w;
                            float yLift = g.transformA.z;
                            float boldBlend = g.transformB.y;
                            float glyphBlur = g.transformB.z;
                            float sustain = g.transformB.w;
                            float3 sungRGB = g.colorAndExtras.rgb;
                            float sheenBoost = g.colorAndExtras.a;

                            // Transform screen offset -> glyph local space (inverse lift, shear, non-uniform 3D scale)
                            float2 relScreen = float2(sp.x - scx, sp.y - (lineBaseY + gcy + yLift));
                            float2 unSheared = float2(relScreen.x + relScreen.y * shear, relScreen.y);
                            float2 localRel = float2(unSheared.x / scaleX, unSheared.y / scaleY);

                            // Strict cell isolation bounds inside mediumTexture/boldTexture
                            float cellHalf = halfW + 4.2;
                            if (abs(localRel.x) > cellHalf || abs(localRel.y) > gcy + 2.0) continue;

                            float minX = atlasCX - cellHalf;
                            float maxX = atlasCX + cellHalf;
                            float2 atlasPt = float2(atlasCX + localRel.x, gcy + localRel.y);

                            // Subtle Liquid Refraction envelope along singing wavefront
                            float wfDist = (sp.x - wfX) / 11.0;
                            float wfEnv = (refractionOn && !reduceMotion && isPlaying)
                                ? exp(-wfDist * wfDist) * (0.72 + 0.30 * audioEnergy)
                                : 0.0;
                            float2 refrOffset = float2(0.0);
                            if (wfEnv > 0.02) {
                                refrOffset = float2(
                                    cos(atlasPt.y * 0.32 - time * 1.8) * 0.22 * wfEnv,
                                    sin(atlasPt.y * 0.45 + time * 2.4) * 0.36 * wfEnv
                                );
                            }

                            float totalBlur = max(enterBlur, reduceMotion ? 0.0 : glyphBlur);
                            float2 samplePt = atlasPt + refrOffset;
                            float mMed = sampleBlurredCellMask(currentMed, linearSamp, samplePt, atlasSize, totalBlur, minX, maxX);
                            float m = mMed;
                            if (boldBlend > 0.02) {
                                float mBold = sampleBlurredCellMask(currentBold, linearSamp, samplePt, atlasSize, totalBlur, minX, maxX);
                                m = mix(mMed, mBold, boldBlend);
                            }
                            if (m <= 0.001 && prismEnterSplit <= 0.05) continue;

                            // Character normalized fill coordinates
                            float glyphW = max(1.0, halfW * 2.0);
                            float uChar = clamp((localRel.x + halfW) / glyphW, 0.0, 1.0);
                            float vFromBottom = clamp(0.5 - localRel.y / glyphH, 0.0, 1.0);

                            float fillMix = 0.0;
                            float edgeCrest = 0.0;

                            if (prog >= 0.999) {
                                fillMix = 1.0;
                            } else if (prog > 0.001) {
                                if (motionStyle == 2 && !reduceMotion) {
                                    // 行草风骨: radial organic ink soak from core outward
                                    float2 rn = localRel / float2(max(2.0, halfW * 1.15), glyphH * 0.58);
                                    float rad = length(rn);
                                    float fiber = (valueNoise(atlasPt * 0.65) - 0.5) * 0.22;
                                    float front = prog * 1.55;
                                    fillMix = 1.0 - smoothstep(front - 0.48, front + 0.06, rad + fiber);
                                    edgeCrest = exp(-pow((rad - front * 0.85) / 0.22, 2.0)) * 0.16;
                                } else if (motionStyle == 4 && !reduceMotion) {
                                    // 潮汐画卷: vertical bottom-to-top liquid rise + luminous water meniscus!
                                    float feather = 0.34;
                                    float head = prog * (1.0 + feather);
                                    float tail = max(0.0, head - feather);
                                    float ripple = sin(uChar * 6.283 + time * 4.2) * 0.05;
                                    fillMix = 1.0 - smoothstep(tail, head, vFromBottom + ripple);
                                    edgeCrest = exp(-pow((vFromBottom - prog) / 0.13, 2.0)) * (isLight ? 0.16 : 0.34);
                                } else if (motionStyle == 3 && !reduceMotion) {
                                    // 琉璃翻折: whole glyph flips smoothly from muted back-face to luminous front-face
                                    fillMix = smoothstep(0.10, 0.65, prog);
                                    edgeCrest = sheenBoost;
                                } else if (motionStyle == 0 && !reduceMotion) {
                                    // 行云流现: soft silk sweep as the newly emerged glyph blooms into full brilliance
                                    float feather = 0.45;
                                    float head = prog * (1.0 + feather);
                                    float tail = max(0.0, head - feather);
                                    fillMix = 1.0 - smoothstep(tail, head, uChar);
                                    edgeCrest = exp(-pow((uChar - prog) / 0.18, 2.0)) * (isLight ? 0.12 : 0.24);
                                } else {
                                    float feather = 0.42;
                                    float head = prog * (1.0 + feather);
                                    float tail = max(0.0, head - feather);
                                    fillMix = 1.0 - smoothstep(tail, head, uChar);
                                    edgeCrest = (spotlightOn && !reduceMotion)
                                        ? exp(-pow((uChar - prog) / 0.16, 2.0)) * (isLight ? 0.12 : 0.22)
                                        : 0.0;
                                }
                            }

                            // Subtle optical sheen & chromatic dispersion
                            float3 finalSungRGB = sungRGB;
                            float maskR = m, maskG = m, maskB = m;
                            if (!isLight) {
                                if (prismEnterSplit > 0.05) {
                                    maskR = sampleBlurredCellMask(currentMed, linearSamp, samplePt + float2( prismEnterSplit, 0.0), atlasSize, totalBlur, minX, maxX);
                                    maskB = sampleBlurredCellMask(currentMed, linearSamp, samplePt + float2(-prismEnterSplit, 0.0), atlasSize, totalBlur, minX, maxX);
                                } else if (wfEnv > 0.05 && fillMix > 0.05 && fillMix < 0.96 && totalBlur < 0.25) {
                                    float disp = 0.34 * wfEnv;
                                    maskR = mix(m, sampleCellMask(currentMed, linearSamp, samplePt + float2( disp, 0.0), atlasSize, minX, maxX), 0.24);
                                    maskB = mix(m, sampleCellMask(currentMed, linearSamp, samplePt + float2(-disp, 0.0), atlasSize, minX, maxX), 0.24);
                                }
                            }

                            float sustainLift = sustain * (isLight ? 0.08 : 0.22) * (0.85 + 0.25 * audioEnergy);
                            finalSungRGB = mix(finalSungRGB, float3(1.0), clamp(edgeCrest + sustainLift + sheenBoost, 0.0, 0.48));

                            float localUnsungA = unsungBaseAlpha;
                            if (!reduceMotion && motionStyle == 6) localUnsungA = isLight ? 0.22 : 0.24;
                            float unsungA = m * localUnsungA * gAlpha * (1.0 - fillMix);
                            float sungA = m * gAlpha * fillMix;
                            float3 sungPremul = finalSungRGB * float3(maskR, maskG, maskB) * gAlpha * fillMix;
                            float4 glyphRGBA = float4(baseInk * unsungA + sungPremul, clamp(unsungA + sungA, 0.0, 1.0));
                            stage = alphaOver(stage, glyphRGBA);
                        }
                    }
                }

                // Subtle velvet optical seam sheen for Light Curtain (3) & Liquid Ripple (4)
                if (inTransition && !reduceMotion) {
                    if (lineEffect == 3) {
                        float seam = exp(-pow((stageNormX - curtainProgress) / 0.05, 2.0)) * sin(transT * 3.14159);
                        float seamA = seam * (isLight ? 0.14 : 0.24);
                        stage = alphaOver(stage, float4(mix(pal0, float3(1.0), 0.55) * seamA, seamA));
                    } else if (lineEffect == 4 && rippleRing > 0.02) {
                        float ringA = rippleRing * (isLight ? 0.10 : 0.18);
                        stage = alphaOver(stage, float4(mix(pal0, float3(1.0), 0.45) * ringA, ringA));
                    }
                }

                stage *= edgeFade;
                outColor = alphaOver(outColor, stage);
            }
        }

        return outColor;
    }
    """
}
