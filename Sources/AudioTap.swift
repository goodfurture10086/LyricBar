import Foundation
import CoreAudio
import Accelerate
import os

/// Snapshot of real-time KuGou audio spectrum across 5 perceptual frequency bands
/// (sub-bass, bass, low-mid, vocal-mid, air-high) normalized to [0, 1].
struct AudioSpectrumFrame: Sendable {
    var bands: (Float, Float, Float, Float, Float)
    var energy: Float
    var isLive: Bool
    var updatedAt: TimeInterval

    static let silent = AudioSpectrumFrame(bands: (0, 0, 0, 0, 0), energy: 0, isLive: false, updatedAt: 0)
}

/// Captures KuGou's own process audio stream via macOS 14.2+ CoreAudio Process Tap
/// (read-only, unmuted, private tap) and computes a smooth 5-band logarithmic FFT spectrum.
/// Gracefully falls back to silent/inactive when unavailable or unauthorized.
final class KugouAudioSpectrumEngine: @unchecked Sendable {
    enum Status: String, Sendable {
        case disabled = "未启用"
        case unsupported = "需 macOS 14.2+"
        case waiting = "等待酷狗播放"
        case active = "真实音频频谱已连接"
        case fallback = "待授予音频采集权限（已回退节奏波形）"
    }

    private let stateLock = OSAllocatedUnfairLock(initialState: AudioSpectrumFrame.silent)
    private let statusLock = OSAllocatedUnfairLock(initialState: Status.disabled)
    private let controlQueue = DispatchQueue(label: "local.prototype.LyricBar.audio-tap", qos: .utility)

    // Owned exclusively on controlQueue
    private var tapID: AudioObjectID = kAudioObjectUnknown
    private var aggregateDeviceID: AudioObjectID = kAudioObjectUnknown
    private var ioProcID: AudioDeviceIOProcID?
    private var activePID: pid_t = 0
    private var isEnabled = false
    private var lastAttemptUptime: TimeInterval = 0

    // Pre-allocated real-time FFT workspace (used exclusively inside CoreAudio IO callback)
    private let fftSize = 512
    private let log2n: vDSP_Length = 9
    private var fftSetup: FFTSetup?
    private var sampleRing: [Float]
    private var ringCursor = 0
    private var windowed: [Float]
    private var hannWindow: [Float]
    private var realBuf: [Float]
    private var imagBuf: [Float]
    private var magnitudes: [Float]
    private var sampleRate: Double = 48_000
    private var agcPeak: Float = 0.08
    private var smoothBands: [Float] = [0, 0, 0, 0, 0]

    init() {
        sampleRing = [Float](repeating: 0, count: fftSize)
        windowed = [Float](repeating: 0, count: fftSize)
        hannWindow = [Float](repeating: 0, count: fftSize)
        realBuf = [Float](repeating: 0, count: fftSize / 2)
        imagBuf = [Float](repeating: 0, count: fftSize / 2)
        magnitudes = [Float](repeating: 0, count: fftSize / 2)
        vDSP_hann_window(&hannWindow, vDSP_Length(fftSize), Int32(vDSP_HANN_NORM))
        fftSetup = vDSP_create_fftsetup(log2n, FFTRadix(kFFTRadix2))
    }

    deinit {
        teardownSync()
        if let fftSetup {
            vDSP_destroy_fftsetup(fftSetup)
        }
    }

    var status: Status {
        statusLock.withLock { $0 }
    }

    /// Reads the latest smoothed 5-band spectrum frame. Returns `isLive == false` if stale.
    func latestFrame(now: TimeInterval = ProcessInfo.processInfo.systemUptime) -> AudioSpectrumFrame {
        var frame = stateLock.withLock { $0 }
        if now - frame.updatedAt > 0.65 {
            frame.isLive = false
        }
        return frame
    }

    /// Reconciles tap lifecycle with KuGou's PID and playback state.
    func update(enabled: Bool, kugouPID: pid_t?, isPlaying: Bool) {
        controlQueue.async { [weak self] in
            guard let self else { return }
            self.isEnabled = enabled
            guard enabled else {
                self.teardownSync()
                self.statusLock.withLock { $0 = .disabled }
                return
            }
            guard #available(macOS 14.2, *) else {
                self.teardownSync()
                self.statusLock.withLock { $0 = .unsupported }
                return
            }
            guard let pid = kugouPID, isPlaying else {
                if self.aggregateDeviceID != kAudioObjectUnknown {
                    self.teardownSync()
                }
                self.statusLock.withLock { $0 = .waiting }
                return
            }
            if self.activePID == pid && self.aggregateDeviceID != kAudioObjectUnknown {
                return
            }
            let now = ProcessInfo.processInfo.systemUptime
            guard now - self.lastAttemptUptime >= 3.0 else { return }
            self.lastAttemptUptime = now
            self.teardownSync()
            self.startTap(for: pid)
        }
    }

    func stop() {
        controlQueue.sync {
            self.isEnabled = false
            self.teardownSync()
            self.statusLock.withLock { $0 = .disabled }
        }
    }

    @available(macOS 14.2, *)
    private func startTap(for pid: pid_t) {
        guard let processObjectID = translatePIDToProcessObject(pid) else {
            statusLock.withLock { $0 = .waiting }
            return
        }

        let tapDescription = CATapDescription()
        tapDescription.name = "LyricBar KuGou Spectrum"
        tapDescription.uuid = UUID()
        tapDescription.processes = [processObjectID]
        tapDescription.isMono = true
        tapDescription.isMixdown = true
        tapDescription.isExclusive = false
        tapDescription.isPrivate = true
        tapDescription.muteBehavior = .unmuted

        var createdTapID: AudioObjectID = kAudioObjectUnknown
        let tapStatus = AudioHardwareCreateProcessTap(tapDescription, &createdTapID)
        guard tapStatus == noErr, createdTapID != kAudioObjectUnknown else {
            statusLock.withLock { $0 = .fallback }
            return
        }
        tapID = createdTapID

        guard let tapUID = readTapUID(createdTapID) else {
            teardownSync()
            statusLock.withLock { $0 = .fallback }
            return
        }

        let aggregateUID = "local.prototype.LyricBar.tap.\(UUID().uuidString)"
        let tapEntry: [String: Any] = [
            kAudioSubTapUIDKey: tapUID,
            kAudioSubTapDriftCompensationKey: true
        ]
        let description: [String: Any] = [
            kAudioAggregateDeviceNameKey: "LyricBar KuGou Tap",
            kAudioAggregateDeviceUIDKey: aggregateUID,
            kAudioAggregateDeviceIsPrivateKey: true,
            kAudioAggregateDeviceIsStackedKey: false,
            kAudioAggregateDeviceTapAutoStartKey: true,
            kAudioAggregateDeviceTapListKey: [tapEntry]
        ]

        var deviceID: AudioObjectID = kAudioObjectUnknown
        let aggStatus = AudioHardwareCreateAggregateDevice(description as CFDictionary, &deviceID)
        guard aggStatus == noErr, deviceID != kAudioObjectUnknown else {
            teardownSync()
            statusLock.withLock { $0 = .fallback }
            return
        }
        aggregateDeviceID = deviceID
        sampleRate = readSampleRate(deviceID) ?? 48_000

        var procID: AudioDeviceIOProcID?
        let ioStatus = AudioDeviceCreateIOProcIDWithBlock(&procID, deviceID, nil) { [weak self] _, inInputData, _, _, _ in
            self?.processAudioBufferList(inInputData)
        }
        guard ioStatus == noErr, let procID else {
            teardownSync()
            statusLock.withLock { $0 = .fallback }
            return
        }
        ioProcID = procID

        let startStatus = AudioDeviceStart(deviceID, procID)
        guard startStatus == noErr else {
            teardownSync()
            statusLock.withLock { $0 = .fallback }
            return
        }

        activePID = pid
        statusLock.withLock { $0 = .active }
    }

    private func teardownSync() {
        if let procID = ioProcID, aggregateDeviceID != kAudioObjectUnknown {
            AudioDeviceStop(aggregateDeviceID, procID)
            AudioDeviceDestroyIOProcID(aggregateDeviceID, procID)
        }
        ioProcID = nil
        if aggregateDeviceID != kAudioObjectUnknown {
            AudioHardwareDestroyAggregateDevice(aggregateDeviceID)
            aggregateDeviceID = kAudioObjectUnknown
        }
        if tapID != kAudioObjectUnknown {
            if #available(macOS 14.2, *) {
                AudioHardwareDestroyProcessTap(tapID)
            }
            tapID = kAudioObjectUnknown
        }
        activePID = 0
        smoothBands = [0, 0, 0, 0, 0]
        stateLock.withLock { $0 = .silent }
    }

    private func translatePIDToProcessObject(_ pid: pid_t) -> AudioObjectID? {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyTranslatePIDToProcessObject,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var pidValue = pid
        var processObj: AudioObjectID = kAudioObjectUnknown
        var outSize = UInt32(MemoryLayout<AudioObjectID>.size)
        let status = AudioObjectGetPropertyData(
            AudioObjectID(kAudioObjectSystemObject),
            &address,
            UInt32(MemoryLayout<pid_t>.size),
            &pidValue,
            &outSize,
            &processObj
        )
        guard status == noErr, processObj != kAudioObjectUnknown else { return nil }
        return processObj
    }

    private func readTapUID(_ tap: AudioObjectID) -> String? {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioTapPropertyUID,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var uidRef: Unmanaged<CFString>?
        var size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        let status = AudioObjectGetPropertyData(tap, &address, 0, nil, &size, &uidRef)
        guard status == noErr, let uidRef else { return nil }
        return uidRef.takeRetainedValue() as String
    }

    private func readSampleRate(_ device: AudioObjectID) -> Double? {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyNominalSampleRate,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var rate: Float64 = 48_000
        var size = UInt32(MemoryLayout<Float64>.size)
        guard AudioObjectGetPropertyData(device, &address, 0, nil, &size, &rate) == noErr, rate > 8_000 else {
            return nil
        }
        return rate
    }

    // Real-time audio callback: zero heap allocations, fixed pre-allocated FFT buffers.
    private func processAudioBufferList(_ bufferListPtr: UnsafePointer<AudioBufferList>) {
        let bufferList = UnsafeMutableAudioBufferListPointer(UnsafeMutablePointer(mutating: bufferListPtr))
        guard let first = bufferList.first, let mData = first.mData, first.mDataByteSize > 0 else { return }

        let channelCount = max(1, Int(first.mNumberChannels))
        let totalFloats = Int(first.mDataByteSize) / MemoryLayout<Float>.size
        let frameCount = totalFloats / channelCount
        guard frameCount > 0 else { return }

        let samples = mData.assumingMemoryBound(to: Float.self)
        var peakAbs: Float = 0

        for i in 0..<frameCount {
            var mono: Float = 0
            if channelCount == 1 {
                mono = samples[i]
            } else {
                let base = i * channelCount
                for ch in 0..<channelCount { mono += samples[base + ch] }
                mono /= Float(channelCount)
            }
            let absVal = abs(mono)
            if absVal > peakAbs { peakAbs = absVal }
            sampleRing[ringCursor] = mono
            ringCursor += 1
            if ringCursor >= fftSize {
                ringCursor = 0
                computeSpectrum(hasSignal: peakAbs > 0.0004)
            }
        }
    }

    private func computeSpectrum(hasSignal: Bool) {
        guard let fftSetup else { return }

        vDSP_vmul(sampleRing, 1, hannWindow, 1, &windowed, 1, vDSP_Length(fftSize))

        realBuf.withUnsafeMutableBufferPointer { rPtr in
            imagBuf.withUnsafeMutableBufferPointer { iPtr in
                guard let rBase = rPtr.baseAddress, let iBase = iPtr.baseAddress else { return }
                var split = DSPSplitComplex(realp: rBase, imagp: iBase)
                windowed.withUnsafeBufferPointer { wPtr in
                    wPtr.baseAddress?.withMemoryRebound(to: DSPComplex.self, capacity: fftSize / 2) { complexPtr in
                        vDSP_ctoz(complexPtr, 2, &split, 1, vDSP_Length(fftSize / 2))
                    }
                }
                vDSP_fft_zrip(fftSetup, &split, 1, log2n, FFTDirection(FFT_FORWARD))
                vDSP_zvmags(&split, 1, &magnitudes, 1, vDSP_Length(fftSize / 2))
            }
        }

        // Convert to 5 perceptually-weighted logarithmic frequency bands.
        let hzPerBin = Float(sampleRate) / Float(fftSize)
        let edges: [Float] = [55, 160, 420, 1200, 3200, 9500]
        let weights: [Float] = [0.78, 0.95, 1.15, 1.35, 1.55]
        var raw: [Float] = [0, 0, 0, 0, 0]
        var frameMax: Float = 0

        for b in 0..<5 {
            let startBin = max(1, min(fftSize / 2 - 2, Int(edges[b] / hzPerBin)))
            let endBin = max(startBin + 1, min(fftSize / 2 - 1, Int(edges[b + 1] / hzPerBin)))
            var sum: Float = 0
            for bin in startBin..<endBin {
                sum += sqrtf(max(0, magnitudes[bin]))
            }
            let avg = (sum / Float(endBin - startBin)) / Float(fftSize) * weights[b] * 8.0
            raw[b] = avg
            if avg > frameMax { frameMax = avg }
        }

        // Slow automatic gain follower keeps quiet piano and loud pop equally composed.
        if frameMax > agcPeak {
            agcPeak = agcPeak * 0.80 + frameMax * 0.20
        } else {
            agcPeak = max(0.035, agcPeak * 0.996)
        }

        let normScale = 1.0 / max(0.04, agcPeak * 1.15)
        var energySum: Float = 0
        for b in 0..<5 {
            let compressed = powf(min(1.0, max(0, raw[b] * normScale)), 0.78)
            // Crisp attack (0.42), silky relaxed release (0.14) — never nervous or jittery.
            let alpha: Float = compressed > smoothBands[b] ? 0.42 : 0.14
            smoothBands[b] += (compressed - smoothBands[b]) * alpha
            energySum += smoothBands[b]
        }

        let now = ProcessInfo.processInfo.systemUptime
        let live = hasSignal || (energySum > 0.03)
        let frame = AudioSpectrumFrame(
            bands: (smoothBands[0], smoothBands[1], smoothBands[2], smoothBands[3], smoothBands[4]),
            energy: min(1, energySum / 5.0),
            isLive: live,
            updatedAt: now
        )
        stateLock.withLock { $0 = frame }
    }
}
