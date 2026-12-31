import Foundation
import AVFoundation
import LittleStrokesCore

/// Zero-dependency low-latency procedural audio synthesizer built on AVAudioEngine.
/// Tuned for toddler ear safety with soft envelopes, gentle volume ceiling,
/// wind-down softening, and soothing music-box lullaby chimes for the sleeping state.
@MainActor
public final class SoundEngine {
    private let engine = AVAudioEngine()
    private let format: AVAudioFormat
    private var players: [AVAudioPlayerNode] = []
    private var nextPlayerIndex: Int = 0
    private var isStarted: Bool = false

    private var marimbaBuffers: [AVAudioPCMBuffer] = []
    private var lullabyBuffers: [AVAudioPCMBuffer] = []
    private var effectBuffers: [PlayEffectKind: AVAudioPCMBuffer] = [:]
    private var lullabyCursor: Int = 0

    public var isMuted: Bool = false {
        didSet { updateMixerVolume() }
    }

    public var maxVolume: Float = 0.65 {
        didSet { updateMixerVolume() }
    }

    /// 0.0 during storytime -> 1.0 during full wind-down (softens audio smoothly by 55%)
    public var windDownAttenuation: Float = 0.0 {
        didSet { updateMixerVolume() }
    }

    private let sampleRate: Double = 44100.0

    public init() {
        self.format = AVAudioFormat(standardFormatWithSampleRate: 44100.0, channels: 1)!
        setupEngine()
        precomputeBuffers()
    }

    private func setupEngine() {
        for _ in 0..<12 {
            let player = AVAudioPlayerNode()
            engine.attach(player)
            engine.connect(player, to: engine.mainMixerNode, format: format)
            players.append(player)
        }
        updateMixerVolume()
        startIfNeeded()
    }

    private func updateMixerVolume() {
        let clampedMax = max(0.10, min(1.0, maxVolume))
        let calmScale = 1.0 - (max(0.0, min(1.0, windDownAttenuation)) * 0.55)
        engine.mainMixerNode.outputVolume = isMuted ? 0 : (clampedMax * calmScale)
    }

    public func startIfNeeded() {
        guard !isStarted else { return }
        do {
            try engine.start()
            isStarted = true
        } catch {
            isStarted = false
        }
    }

    public func stop() {
        for player in players {
            player.stop()
        }
    }

    public func playNote(for keyCode: UInt16) {
        guard !isMuted else { return }
        startIfNeeded()
        guard isStarted, !marimbaBuffers.isEmpty else { return }
        let idx = KeyboardLayout.pentatonicNoteIndex(for: keyCode) % marimbaBuffers.count
        playBuffer(marimbaBuffers[idx], gain: 0.62)
    }

    /// Plays a warm two-note harmony for toddler palm smashes (calm piano/marimba feel).
    public func playWarmChord(for keyCode: UInt16) {
        guard !isMuted else { return }
        startIfNeeded()
        guard isStarted, marimbaBuffers.count >= 5 else { return }
        let root = KeyboardLayout.pentatonicNoteIndex(for: keyCode) % (marimbaBuffers.count - 3)
        playBuffer(marimbaBuffers[root], gain: 0.48)
        playBuffer(marimbaBuffers[root + 2], gain: 0.42)
    }

    /// Soft hushed music-box twinkle played when keys are touched during the "All Done / Sleeping" phase.
    public func playLullabyTwinkle() {
        guard !isMuted else { return }
        startIfNeeded()
        guard isStarted, !lullabyBuffers.isEmpty else { return }
        let buf = lullabyBuffers[lullabyCursor % lullabyBuffers.count]
        lullabyCursor += 1
        playBuffer(buf, gain: 0.34)
    }

    public func playEffect(_ effect: PlayEffectKind) {
        guard !isMuted else { return }
        startIfNeeded()
        guard isStarted, let buffer = effectBuffers[effect] else { return }
        let gain: Float = effect == .letterJump ? 0.35 : 0.78
        playBuffer(buffer, gain: gain)
    }

    private func playBuffer(_ buffer: AVAudioPCMBuffer, gain: Float) {
        let player = players[nextPlayerIndex % players.count]
        nextPlayerIndex = (nextPlayerIndex + 1) % players.count
        player.stop()
        player.volume = gain
        player.scheduleBuffer(buffer, at: nil, options: [], completionHandler: nil)
        player.play()
    }

    // MARK: - Buffer Precomputation

    private func precomputeBuffers() {
        // Warm C major pentatonic across gentle mid-register octaves (never shrill)
        let freqs: [Double] = [
            261.63, 293.66, 329.63, 392.00, 440.00,
            523.25, 587.33, 659.25, 783.99, 880.00,
            1046.50, 1174.66, 1318.51, 783.99, 659.25
        ]
        marimbaBuffers = freqs.map { synthesizeWarmMarimba(freq: $0, duration: 0.44) }

        // Twinkle / Brahms-inspired gentle lullaby music-box notes
        let lullabyNotes: [Double] = [392.00, 329.63, 261.63, 293.66, 329.63, 261.63]
        lullabyBuffers = lullabyNotes.map { synthesizeLullabyBox(freq: $0, duration: 0.85) }

        effectBuffers[.letterJump] = synthesizeSoftHop(duration: 0.24)
        effectBuffers[.car] = synthesizeCarVroomHonk(duration: 0.95)
        effectBuffers[.fireTruck] = synthesizeGentleFireTruck(duration: 1.0)
        effectBuffers[.bus] = synthesizeBusHonk(duration: 0.75)
        effectBuffers[.train] = synthesizeTrainWhistle(duration: 1.05)
        effectBuffers[.sheep] = synthesizeSheepBleat(baseFreq: 250.0, duration: 0.75)
        effectBuffers[.sheepFlock] = synthesizeSheepFlock(duration: 1.05)
        effectBuffers[.cow] = synthesizeCowMoo(duration: 0.95)
        effectBuffers[.duck] = synthesizeDuckQuack(duration: 0.65)
        effectBuffers[.dog] = synthesizeDogWoof(duration: 0.62)
        effectBuffers[.cat] = synthesizeCatMeow(duration: 0.72)
        effectBuffers[.frog] = synthesizeFrogRibbit(duration: 0.60)
        effectBuffers[.lion] = synthesizeLionRoar(duration: 0.85)
        effectBuffers[.elephant] = synthesizeElephantTrumpet(duration: 0.92)
        effectBuffers[.rainbowBurst] = synthesizeLullabyArpeggio(duration: 0.95)
    }

    private func makeBuffer(duration: Double, generator: (Double, Double) -> Double) -> AVAudioPCMBuffer {
        let frameCount = AVAudioFrameCount(duration * sampleRate)
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount)!
        buffer.frameLength = frameCount
        let channel = buffer.floatChannelData![0]
        for i in 0..<Int(frameCount) {
            let t = Double(i) / sampleRate
            let sample = max(-0.90, min(0.90, generator(t, duration)))
            channel[i] = Float(sample)
        }
        return buffer
    }

    private func synthesizeWarmMarimba(freq: Double, duration: Double) -> AVAudioPCMBuffer {
        makeBuffer(duration: duration) { t, dur in
            // Gentle attack avoids harsh clicks on toddler ears
            let attack = min(1.0, t / 0.015)
            let decay = exp(-t * 7.2)
            let env = attack * decay * (1.0 - max(0.0, (t - (dur - 0.04)) / 0.04))
            let f1 = sin(2.0 * .pi * freq * t)
            let f2 = 0.18 * sin(2.0 * .pi * freq * 2.0 * t) * exp(-t * 14.0)
            let f3 = 0.08 * sin(2.0 * .pi * freq * 3.98 * t) * exp(-t * 24.0)
            return (f1 + f2 + f3) * env * 0.42
        }
    }

    private func synthesizeLullabyBox(freq: Double, duration: Double) -> AVAudioPCMBuffer {
        makeBuffer(duration: duration) { t, dur in
            let attack = min(1.0, t / 0.025)
            let decay = exp(-t * 4.2)
            let env = attack * decay * min(1.0, (dur - t) / 0.08)
            let fundamental = sin(2.0 * .pi * freq * t)
            let shimmer = 0.20 * sin(2.0 * .pi * freq * 2.0 * t) * exp(-t * 9.0)
            return (fundamental + shimmer) * env * 0.34
        }
    }

    private func synthesizeSoftHop(duration: Double) -> AVAudioPCMBuffer {
        var phase = 0.0
        return makeBuffer(duration: duration) { t, dur in
            let p = t / dur
            let freq = 230.0 + 260.0 * sin(p * .pi * 0.85)
            phase += 2.0 * .pi * freq / self.sampleRate
            let env = min(1.0, t / 0.018) * exp(-t * 8.0)
            return sin(phase) * env * 0.32
        }
    }

    private func synthesizeCarVroomHonk(duration: Double) -> AVAudioPCMBuffer {
        var enginePhase = 0.0
        return makeBuffer(duration: duration) { t, _ in
            var sample = 0.0
            if t < 0.52 {
                let p = t / 0.52
                let freq = 75.0 + 115.0 * sin(p * .pi)
                enginePhase += 2.0 * .pi * freq / self.sampleRate
                let raw = sin(enginePhase) + 0.45 * sin(2 * enginePhase) + 0.25 * sin(3 * enginePhase)
                let env = min(1.0, t / 0.05) * min(1.0, (0.52 - t) / 0.08)
                sample += raw * env * 0.20
            }
            let beep1 = (t >= 0.46 && t <= 0.63) ? sin((t - 0.46) / 0.17 * .pi) : 0.0
            let beep2 = (t >= 0.69 && t <= 0.88) ? sin((t - 0.69) / 0.19 * .pi) : 0.0
            let hornEnv = max(beep1, beep2)
            if hornEnv > 0 {
                let h1 = sin(2.0 * .pi * 440.0 * t) + 0.25 * sin(2.0 * .pi * 880.0 * t)
                let h2 = sin(2.0 * .pi * 554.37 * t) + 0.25 * sin(2.0 * .pi * 1108.74 * t)
                sample += (h1 + h2) * 0.18 * hornEnv
            }
            return sample
        }
    }

    /// Warm, gentle storybook fire-truck bell/two-tone chime (never shrill or startling).
    private func synthesizeGentleFireTruck(duration: Double) -> AVAudioPCMBuffer {
        var phase = 0.0
        return makeBuffer(duration: duration) { t, dur in
            let sweep = 0.5 - 0.5 * cos(2.0 * .pi * 1.4 * t)
            let freq = 440.0 + 210.0 * sweep
            phase += 2.0 * .pi * freq / self.sampleRate
            let env = min(1.0, t / 0.06) * min(1.0, (dur - t) / 0.14)
            let tone = sin(phase) + 0.18 * sin(2.0 * phase)
            return tone * env * 0.22
        }
    }

    private func synthesizeBusHonk(duration: Double) -> AVAudioPCMBuffer {
        makeBuffer(duration: duration) { t, _ in
            let b1 = (t >= 0.02 && t <= 0.28) ? min(1.0, (t - 0.02) / 0.03) * min(1.0, (0.28 - t) / 0.04) : 0.0
            let b2 = (t >= 0.36 && t <= 0.68) ? min(1.0, (t - 0.36) / 0.03) * min(1.0, (0.68 - t) / 0.05) : 0.0
            let env = max(b1, b2)
            let tone = sin(2.0 * .pi * 277.18 * t) + 0.85 * sin(2.0 * .pi * 349.23 * t)
                + 0.25 * sin(2.0 * .pi * 554.37 * t)
            return tone * env * 0.21
        }
    }

    private func synthesizeTrainWhistle(duration: Double) -> AVAudioPCMBuffer {
        makeBuffer(duration: duration) { t, _ in
            let w1 = (t >= 0.02 && t <= 0.38) ? min(1.0, (t - 0.02) / 0.05) * min(1.0, (0.38 - t) / 0.07) : 0.0
            let w2 = (t >= 0.46 && t <= 0.98) ? min(1.0, (t - 0.46) / 0.05) * min(1.0, (0.98 - t) / 0.12) : 0.0
            let env = max(w1, w2)
            let chord = sin(2.0 * .pi * 523.25 * t)
                + 0.80 * sin(2.0 * .pi * 659.25 * t)
                + 0.65 * sin(2.0 * .pi * 783.99 * t)
            return chord * env * 0.16
        }
    }

    private func synthesizeSheepBleat(baseFreq: Double, duration: Double) -> AVAudioPCMBuffer {
        var phase = 0.0
        return makeBuffer(duration: duration) { t, dur in
            let p = t / dur
            let vibrato = sin(2.0 * .pi * 14.0 * t)
            let freq = baseFreq * (1.10 - 0.20 * p) * (1.0 + 0.042 * vibrato)
            phase += 2.0 * .pi * freq / self.sampleRate

            let vocal = 0.55 * sin(phase)
                + 0.65 * sin(2.0 * phase)
                + 0.80 * sin(3.0 * phase)
                + 0.50 * sin(4.0 * phase)
                + 0.25 * sin(5.0 * phase)

            let tremolo = 0.74 + 0.26 * sin(2.0 * .pi * 14.0 * t)
            let env = min(1.0, t / 0.04) * min(1.0, (dur - t) / 0.14)
            return vocal * tremolo * env * 0.18
        }
    }

    private func synthesizeSheepFlock(duration: Double) -> AVAudioPCMBuffer {
        let mama = synthesizeSheepBleat(baseFreq: 230.0, duration: 0.70)
        let lamb = synthesizeSheepBleat(baseFreq: 335.0, duration: 0.58)
        let frameCount = AVAudioFrameCount(duration * sampleRate)
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount)!
        buffer.frameLength = frameCount
        let dst = buffer.floatChannelData![0]
        let mSrc = mama.floatChannelData![0]
        let lSrc = lamb.floatChannelData![0]
        let lambOffset = Int(0.28 * sampleRate)

        for i in 0..<Int(frameCount) {
            var v: Float = 0
            if i < Int(mama.frameLength) { v += mSrc[i] * 0.82 }
            let li = i - lambOffset
            if li >= 0 && li < Int(lamb.frameLength) { v += lSrc[li] * 0.82 }
            dst[i] = max(-0.90, min(0.90, v))
        }
        return buffer
    }

    private func synthesizeCowMoo(duration: Double) -> AVAudioPCMBuffer {
        var phase = 0.0
        return makeBuffer(duration: duration) { t, dur in
            let p = t / dur
            let freq = 135.0 + 36.0 * sin(p * .pi) - 16.0 * p
            phase += 2.0 * .pi * freq / self.sampleRate
            let vocal = 0.7 * sin(phase) + 0.75 * sin(2 * phase) + 0.5 * sin(3 * phase) + 0.2 * sin(4 * phase)
            let env = min(1.0, t / 0.10) * min(1.0, (dur - t) / 0.18)
            return vocal * env * 0.22
        }
    }

    private func synthesizeDuckQuack(duration: Double) -> AVAudioPCMBuffer {
        var phase = 0.0
        return makeBuffer(duration: duration) { t, _ in
            let q1 = (t >= 0.02 && t <= 0.24) ? (t - 0.02) / 0.22 : -1.0
            let q2 = (t >= 0.31 && t <= 0.56) ? (t - 0.31) / 0.25 : -1.0
            let p = max(q1, q2)
            guard p >= 0 else { return 0 }
            let freq = 380.0 - 105.0 * p
            phase += 2.0 * .pi * freq / self.sampleRate
            let nasal = 0.4 * sin(phase) + 0.85 * sin(2 * phase) + 0.65 * sin(3 * phase) + 0.3 * sin(5 * phase)
            let env = sin(p * .pi)
            return nasal * env * 0.20
        }
    }

    private func synthesizeDogWoof(duration: Double) -> AVAudioPCMBuffer {
        var phase = 0.0
        return makeBuffer(duration: duration) { t, _ in
            let w1 = (t >= 0.02 && t <= 0.21) ? (t - 0.02) / 0.19 : -1.0
            let w2 = (t >= 0.29 && t <= 0.50) ? (t - 0.29) / 0.21 : -1.0
            let p = max(w1, w2)
            guard p >= 0 else { return 0 }
            let freq = 300.0 * pow(0.45, p)
            phase += 2.0 * .pi * freq / self.sampleRate
            let bark = sin(phase) + 0.55 * sin(2 * phase) + 0.25 * sin(3 * phase)
            let env = sin(p * .pi) * exp(-p * 1.4)
            return bark * env * 0.28
        }
    }

    private func synthesizeCatMeow(duration: Double) -> AVAudioPCMBuffer {
        var phase = 0.0
        return makeBuffer(duration: duration) { t, dur in
            let p = t / dur
            let freq = p < 0.35 ? (480.0 + (p / 0.35) * 300.0) : (780.0 - ((p - 0.35) / 0.65) * 320.0)
            phase += 2.0 * .pi * freq / self.sampleRate
            let tone = 0.8 * sin(phase) + 0.4 * sin(2 * phase) + 0.15 * sin(3 * phase)
            let env = min(1.0, t / 0.06) * min(1.0, (dur - t) / 0.15)
            return tone * env * 0.23
        }
    }

    private func synthesizeFrogRibbit(duration: Double) -> AVAudioPCMBuffer {
        var phase = 0.0
        return makeBuffer(duration: duration) { t, _ in
            let r1 = (t >= 0.02 && t <= 0.20) ? (t - 0.02) / 0.18 : -1.0
            let r2 = (t >= 0.27 && t <= 0.48) ? (t - 0.27) / 0.21 : -1.0
            let p = max(r1, r2)
            guard p >= 0 else { return 0 }
            let freq = 180.0 + 340.0 * p * p
            phase += 2.0 * .pi * freq / self.sampleRate
            let croakPulse = 0.5 + 0.5 * sin(2.0 * .pi * 32.0 * t)
            let env = sin(p * .pi) * croakPulse
            return (sin(phase) + 0.45 * sin(2 * phase)) * env * 0.26
        }
    }

    private func synthesizeLionRoar(duration: Double) -> AVAudioPCMBuffer {
        var phase = 0.0
        var noiseState: UInt64 = 0x123456789ABCDEF
        return makeBuffer(duration: duration) { t, dur in
            let p = t / dur
            let freq = 140.0 - 40.0 * p + 10.0 * sin(2.0 * .pi * 16.0 * t)
            phase += 2.0 * .pi * freq / self.sampleRate
            noiseState = noiseState &* 6364136223846793005 &+ 1
            let noise = Double(Int64(bitPattern: noiseState) >> 33) / Double(1 << 30) * 0.14
            let growl = sin(phase) + 0.55 * sin(2 * phase) + 0.35 * sin(3 * phase) + noise
            let env = min(1.0, t / 0.08) * min(1.0, (dur - t) / 0.22)
            return growl * env * 0.22
        }
    }

    private func synthesizeElephantTrumpet(duration: Double) -> AVAudioPCMBuffer {
        var phase = 0.0
        return makeBuffer(duration: duration) { t, dur in
            let p = t / dur
            let freq = 250.0 + 360.0 * pow(sin(p * .pi * 0.78), 1.3) + 14.0 * sin(2.0 * .pi * 20.0 * t)
            phase += 2.0 * .pi * freq / self.sampleRate
            let brass = sin(phase) + 0.65 * sin(2 * phase) + 0.45 * sin(3 * phase) + 0.25 * sin(4 * phase)
            let env = min(1.0, t / 0.05) * min(1.0, (dur - t) / 0.16)
            return brass * env * 0.18
        }
    }

    private func synthesizeLullabyArpeggio(duration: Double) -> AVAudioPCMBuffer {
        let notes: [Double] = [392.00, 493.88, 587.33, 783.99]
        return makeBuffer(duration: duration) { t, _ in
            var sum = 0.0
            for (idx, freq) in notes.enumerated() {
                let start = Double(idx) * 0.11
                if t >= start {
                    let lt = t - start
                    let env = min(1.0, lt / 0.02) * exp(-lt * 4.5)
                    sum += sin(2.0 * .pi * freq * lt) * env
                }
            }
            return sum * 0.16
        }
    }
}
