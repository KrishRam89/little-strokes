import Foundation
import AVFoundation
import EthiCore

/// Zero-dependency low-latency procedural audio synthesizer built on AVAudioEngine.
/// Generates warm pentatonic marimba notes, bouncy boings, car vrooms/honks,
/// sheep bleats, and playful animal sounds entirely in memory.
@MainActor
public final class SoundEngine {
    private let engine = AVAudioEngine()
    private let format: AVAudioFormat
    private var players: [AVAudioPlayerNode] = []
    private var nextPlayerIndex: Int = 0
    private var isStarted: Bool = false

    private var marimbaBuffers: [AVAudioPCMBuffer] = []
    private var effectBuffers: [PlayEffectKind: AVAudioPCMBuffer] = [:]

    public var isMuted: Bool = false
    public var volume: Float = 0.85 {
        didSet {
            engine.mainMixerNode.outputVolume = isMuted ? 0 : volume
        }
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
        engine.mainMixerNode.outputVolume = volume
        startIfNeeded()
    }

    public func startIfNeeded() {
        guard !isStarted else { return }
        do {
            try engine.start()
            isStarted = true
        } catch {
            // Audio device unavailable (e.g., headless CI) — fail silently without crashing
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
        playBuffer(marimbaBuffers[idx], gain: 0.72)
    }

    public func playEffect(_ effect: PlayEffectKind) {
        guard !isMuted else { return }
        startIfNeeded()
        guard isStarted, let buffer = effectBuffers[effect] else { return }
        let gain: Float = effect == .letterJump ? 0.45 : 0.92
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
        // C major pentatonic across 3 octaves (always sounds joyful together!)
        let freqs: [Double] = [
            261.63, 293.66, 329.63, 392.00, 440.00,
            523.25, 587.33, 659.25, 783.99, 880.00,
            1046.50, 1174.66, 1318.51, 1567.98, 1760.00
        ]
        marimbaBuffers = freqs.map { synthesizeMarimba(freq: $0, duration: 0.36) }

        effectBuffers[.letterJump] = synthesizeBoing(duration: 0.24)
        effectBuffers[.car] = synthesizeCarVroomHonk(duration: 0.95)
        effectBuffers[.fireTruck] = synthesizeFireTruckSiren(duration: 1.05)
        effectBuffers[.bus] = synthesizeBusHonk(duration: 0.75)
        effectBuffers[.train] = synthesizeTrainWhistle(duration: 1.05)
        effectBuffers[.sheep] = synthesizeSheepBleat(baseFreq: 255.0, duration: 0.72)
        effectBuffers[.sheepFlock] = synthesizeSheepFlock(duration: 1.05)
        effectBuffers[.cow] = synthesizeCowMoo(duration: 0.95)
        effectBuffers[.duck] = synthesizeDuckQuack(duration: 0.65)
        effectBuffers[.dog] = synthesizeDogWoof(duration: 0.62)
        effectBuffers[.cat] = synthesizeCatMeow(duration: 0.72)
        effectBuffers[.frog] = synthesizeFrogRibbit(duration: 0.60)
        effectBuffers[.lion] = synthesizeLionRoar(duration: 0.85)
        effectBuffers[.elephant] = synthesizeElephantTrumpet(duration: 0.92)
        effectBuffers[.rainbowBurst] = synthesizeRainbowChime(duration: 0.85)
    }

    private func makeBuffer(duration: Double, generator: (Double, Double) -> Double) -> AVAudioPCMBuffer {
        let frameCount = AVAudioFrameCount(duration * sampleRate)
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount)!
        buffer.frameLength = frameCount
        let channel = buffer.floatChannelData![0]
        for i in 0..<Int(frameCount) {
            let t = Double(i) / sampleRate
            let sample = max(-0.95, min(0.95, generator(t, duration)))
            channel[i] = Float(sample)
        }
        return buffer
    }

    private func synthesizeMarimba(freq: Double, duration: Double) -> AVAudioPCMBuffer {
        makeBuffer(duration: duration) { t, dur in
            let attack = min(1.0, t / 0.008)
            let decay = exp(-t * 9.5)
            let env = attack * decay * (1.0 - max(0.0, (t - (dur - 0.03)) / 0.03))
            let f1 = sin(2.0 * .pi * freq * t)
            let f2 = 0.25 * sin(2.0 * .pi * freq * 3.98 * t) * exp(-t * 22.0)
            let f3 = 0.12 * sin(2.0 * .pi * freq * 2.0 * t) * exp(-t * 14.0)
            return (f1 + f2 + f3) * env * 0.45
        }
    }

    private func synthesizeBoing(duration: Double) -> AVAudioPCMBuffer {
        var phase = 0.0
        return makeBuffer(duration: duration) { t, dur in
            let p = t / dur
            let freq = 240.0 + 460.0 * sin(p * .pi * 0.85) + 45.0 * sin(t * 75.0)
            phase += 2.0 * .pi * freq / self.sampleRate
            let env = min(1.0, t / 0.01) * exp(-t * 7.5)
            return sin(phase) * env * 0.4
        }
    }

    private func synthesizeCarVroomHonk(duration: Double) -> AVAudioPCMBuffer {
        var enginePhase = 0.0
        return makeBuffer(duration: duration) { t, _ in
            var sample = 0.0
            // Part 1: Playful engine vroom (0.0 -> 0.52s)
            if t < 0.52 {
                let p = t / 0.52
                let freq = 75.0 + 130.0 * sin(p * .pi)
                enginePhase += 2.0 * .pi * freq / self.sampleRate
                let raw = sin(enginePhase) + 0.5 * sin(2 * enginePhase) + 0.3 * sin(3 * enginePhase)
                let env = min(1.0, t / 0.04) * min(1.0, (0.52 - t) / 0.08)
                sample += raw * env * 0.22
            }
            // Part 2: Double beep-beep horn (0.45..0.63 and 0.69..0.88)
            let beep1 = (t >= 0.45 && t <= 0.63) ? sin((t - 0.45) / 0.18 * .pi) : 0.0
            let beep2 = (t >= 0.69 && t <= 0.88) ? sin((t - 0.69) / 0.19 * .pi) : 0.0
            let hornEnv = max(beep1, beep2)
            if hornEnv > 0 {
                let h1 = sin(2.0 * .pi * 440.0 * t) + 0.35 * sin(2.0 * .pi * 880.0 * t)
                let h2 = sin(2.0 * .pi * 554.37 * t) + 0.35 * sin(2.0 * .pi * 1108.74 * t)
                sample += (h1 + h2) * 0.2 * hornEnv
            }
            return sample
        }
    }

    private func synthesizeFireTruckSiren(duration: Double) -> AVAudioPCMBuffer {
        var phase = 0.0
        return makeBuffer(duration: duration) { t, dur in
            // Classic wee-ooo siren
            let sweep = 0.5 - 0.5 * cos(2.0 * .pi * 1.9 * t)
            let freq = 520.0 + 360.0 * sweep
            phase += 2.0 * .pi * freq / self.sampleRate
            let env = min(1.0, t / 0.04) * min(1.0, (dur - t) / 0.1)
            let tone = sin(phase) + 0.25 * sin(2.0 * phase)
            return tone * env * 0.28
        }
    }

    private func synthesizeBusHonk(duration: Double) -> AVAudioPCMBuffer {
        makeBuffer(duration: duration) { t, _ in
            let b1 = (t >= 0.02 && t <= 0.28) ? min(1.0, (t - 0.02) / 0.02) * min(1.0, (0.28 - t) / 0.03) : 0.0
            let b2 = (t >= 0.36 && t <= 0.68) ? min(1.0, (t - 0.36) / 0.02) * min(1.0, (0.68 - t) / 0.04) : 0.0
            let env = max(b1, b2)
            let tone = sin(2.0 * .pi * 277.18 * t) + 0.9 * sin(2.0 * .pi * 349.23 * t)
                + 0.3 * sin(2.0 * .pi * 554.37 * t)
            return tone * env * 0.24
        }
    }

    private func synthesizeTrainWhistle(duration: Double) -> AVAudioPCMBuffer {
        makeBuffer(duration: duration) { t, _ in
            let w1 = (t >= 0.02 && t <= 0.38) ? min(1.0, (t - 0.02) / 0.04) * min(1.0, (0.38 - t) / 0.06) : 0.0
            let w2 = (t >= 0.46 && t <= 0.98) ? min(1.0, (t - 0.46) / 0.04) * min(1.0, (0.98 - t) / 0.10) : 0.0
            let env = max(w1, w2)
            // Warm minor-6th train chord
            let chord = sin(2.0 * .pi * 587.33 * t)
                + 0.85 * sin(2.0 * .pi * 739.99 * t)
                + 0.7 * sin(2.0 * .pi * 880.0 * t)
            return chord * env * 0.18
        }
    }

    /// Synthesizes a funny, unmistakable sheep "Baaaa!" using vocal harmonics + 14Hz bleat vibrato.
    private func synthesizeSheepBleat(baseFreq: Double, duration: Double) -> AVAudioPCMBuffer {
        var phase = 0.0
        return makeBuffer(duration: duration) { t, dur in
            let p = t / dur
            // Pitch starts slightly higher and gently drops with rapid bleating vibrato
            let vibrato = sin(2.0 * .pi * 14.5 * t)
            let freq = baseFreq * (1.12 - 0.22 * p) * (1.0 + 0.045 * vibrato)
            phase += 2.0 * .pi * freq / self.sampleRate

            // Nasal "aa" vowel formant approximation via harmonic weighting
            let vocal = 0.55 * sin(phase)
                + 0.65 * sin(2.0 * phase)
                + 0.85 * sin(3.0 * phase)
                + 0.55 * sin(4.0 * phase)
                + 0.30 * sin(5.0 * phase)
                + 0.15 * sin(6.0 * phase)

            // Amplitude tremolo gives the signature sheep "ba-a-a-a" flutter
            let tremolo = 0.72 + 0.28 * sin(2.0 * .pi * 14.5 * t)
            let env = min(1.0, t / 0.03) * min(1.0, (dur - t) / 0.12)
            return vocal * tremolo * env * 0.19
        }
    }

    private func synthesizeSheepFlock(duration: Double) -> AVAudioPCMBuffer {
        let mama = synthesizeSheepBleat(baseFreq: 235.0, duration: 0.70)
        let lamb = synthesizeSheepBleat(baseFreq: 350.0, duration: 0.58)
        let frameCount = AVAudioFrameCount(duration * sampleRate)
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount)!
        buffer.frameLength = frameCount
        let dst = buffer.floatChannelData![0]
        let mSrc = mama.floatChannelData![0]
        let lSrc = lamb.floatChannelData![0]
        let lambOffset = Int(0.28 * sampleRate)

        for i in 0..<Int(frameCount) {
            var v: Float = 0
            if i < Int(mama.frameLength) { v += mSrc[i] * 0.85 }
            let li = i - lambOffset
            if li >= 0 && li < Int(lamb.frameLength) { v += lSrc[li] * 0.85 }
            dst[i] = max(-0.95, min(0.95, v))
        }
        return buffer
    }

    private func synthesizeCowMoo(duration: Double) -> AVAudioPCMBuffer {
        var phase = 0.0
        return makeBuffer(duration: duration) { t, dur in
            let p = t / dur
            let freq = 135.0 + 38.0 * sin(p * .pi) - 18.0 * p
            phase += 2.0 * .pi * freq / self.sampleRate
            let vocal = 0.7 * sin(phase) + 0.8 * sin(2 * phase) + 0.55 * sin(3 * phase) + 0.25 * sin(4 * phase)
            let env = min(1.0, t / 0.10) * min(1.0, (dur - t) / 0.18)
            return vocal * env * 0.24
        }
    }

    private func synthesizeDuckQuack(duration: Double) -> AVAudioPCMBuffer {
        var phase = 0.0
        return makeBuffer(duration: duration) { t, _ in
            let q1 = (t >= 0.02 && t <= 0.24) ? (t - 0.02) / 0.22 : -1.0
            let q2 = (t >= 0.31 && t <= 0.56) ? (t - 0.31) / 0.25 : -1.0
            let p = max(q1, q2)
            guard p >= 0 else { return 0 }
            let freq = 390.0 - 110.0 * p
            phase += 2.0 * .pi * freq / self.sampleRate
            let nasal = 0.4 * sin(phase) + 0.9 * sin(2 * phase) + 0.7 * sin(3 * phase) + 0.4 * sin(5 * phase)
            let env = sin(p * .pi)
            return nasal * env * 0.22
        }
    }

    private func synthesizeDogWoof(duration: Double) -> AVAudioPCMBuffer {
        var phase = 0.0
        return makeBuffer(duration: duration) { t, _ in
            let w1 = (t >= 0.02 && t <= 0.21) ? (t - 0.02) / 0.19 : -1.0
            let w2 = (t >= 0.29 && t <= 0.50) ? (t - 0.29) / 0.21 : -1.0
            let p = max(w1, w2)
            guard p >= 0 else { return 0 }
            let freq = 310.0 * pow(0.45, p)
            phase += 2.0 * .pi * freq / self.sampleRate
            let bark = sin(phase) + 0.6 * sin(2 * phase) + 0.3 * sin(3 * phase)
            let env = sin(p * .pi) * exp(-p * 1.4)
            return bark * env * 0.32
        }
    }

    private func synthesizeCatMeow(duration: Double) -> AVAudioPCMBuffer {
        var phase = 0.0
        return makeBuffer(duration: duration) { t, dur in
            let p = t / dur
            let freq: Double
            if p < 0.35 {
                freq = 500.0 + (p / 0.35) * 340.0
            } else {
                freq = 840.0 - ((p - 0.35) / 0.65) * 360.0
            }
            phase += 2.0 * .pi * freq / self.sampleRate
            let tone = 0.8 * sin(phase) + 0.45 * sin(2 * phase) + 0.2 * sin(3 * phase)
            let env = min(1.0, t / 0.05) * min(1.0, (dur - t) / 0.14)
            return tone * env * 0.25
        }
    }

    private func synthesizeFrogRibbit(duration: Double) -> AVAudioPCMBuffer {
        var phase = 0.0
        return makeBuffer(duration: duration) { t, _ in
            let r1 = (t >= 0.02 && t <= 0.20) ? (t - 0.02) / 0.18 : -1.0
            let r2 = (t >= 0.27 && t <= 0.48) ? (t - 0.27) / 0.21 : -1.0
            let p = max(r1, r2)
            guard p >= 0 else { return 0 }
            let freq = 180.0 + 380.0 * p * p
            phase += 2.0 * .pi * freq / self.sampleRate
            let croakPulse = 0.5 + 0.5 * sin(2.0 * .pi * 36.0 * t)
            let env = sin(p * .pi) * croakPulse
            return (sin(phase) + 0.5 * sin(2 * phase)) * env * 0.30
        }
    }

    private func synthesizeLionRoar(duration: Double) -> AVAudioPCMBuffer {
        var phase = 0.0
        var noiseState: UInt64 = 0x123456789ABCDEF
        return makeBuffer(duration: duration) { t, dur in
            let p = t / dur
            let freq = 145.0 - 45.0 * p + 12.0 * sin(2.0 * .pi * 18.0 * t)
            phase += 2.0 * .pi * freq / self.sampleRate
            noiseState = noiseState &* 6364136223846793005 &+ 1
            let noise = Double(Int64(bitPattern: noiseState) >> 33) / Double(1 << 30) * 0.18
            let growl = sin(phase) + 0.6 * sin(2 * phase) + 0.4 * sin(3 * phase) + noise
            let env = min(1.0, t / 0.07) * min(1.0, (dur - t) / 0.22)
            return growl * env * 0.25
        }
    }

    private func synthesizeElephantTrumpet(duration: Double) -> AVAudioPCMBuffer {
        var phase = 0.0
        return makeBuffer(duration: duration) { t, dur in
            let p = t / dur
            let freq = 260.0 + 420.0 * pow(sin(p * .pi * 0.78), 1.3) + 18.0 * sin(2.0 * .pi * 24.0 * t)
            phase += 2.0 * .pi * freq / self.sampleRate
            let brass = sin(phase) + 0.75 * sin(2 * phase) + 0.55 * sin(3 * phase) + 0.35 * sin(4 * phase)
            let env = min(1.0, t / 0.04) * min(1.0, (dur - t) / 0.15)
            return brass * env * 0.20
        }
    }

    private func synthesizeRainbowChime(duration: Double) -> AVAudioPCMBuffer {
        let notes: [Double] = [523.25, 659.25, 783.99, 1046.50, 1318.51, 1567.98]
        return makeBuffer(duration: duration) { t, _ in
            var sum = 0.0
            for (idx, freq) in notes.enumerated() {
                let start = Double(idx) * 0.065
                if t >= start {
                    let lt = t - start
                    let env = min(1.0, lt / 0.006) * exp(-lt * 6.5)
                    sum += sin(2.0 * .pi * freq * lt) * env
                }
            }
            return sum * 0.18
        }
    }
}
