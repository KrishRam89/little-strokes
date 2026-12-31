import SwiftUI
import Combine
import LittleStrokesCore

@MainActor
public final class ReplayViewModel: ObservableObject {
    public let world = PlayWorldController()
    @Published public var isPlaying: Bool = false
    @Published public var currentTime: TimeInterval = 0
    @Published public var speed: Double = 1.0
    @Published public var muteReplay: Bool = false
    @Published public var nextEventIndex: Int = 0
    @Published public var activeKeyCodes: [UInt16: Date] = [:]

    private var lastTimerTick: Date = Date()
    private var loadedSessionID: UUID?

    public init() {}

    public func bind(session: TypingSession) {
        if loadedSessionID != session.id {
            loadedSessionID = session.id
            resetState()
        }
    }

    public func resetState() {
        isPlaying = false
        currentTime = 0
        nextEventIndex = 0
        activeKeyCodes.removeAll()
        world.reset()
        lastTimerTick = Date()
    }

    public func restart() {
        resetState()
        lastTimerTick = Date()
        isPlaying = true
    }

    public func togglePlayPause(totalDuration: TimeInterval) {
        if currentTime >= totalDuration {
            restart()
        } else {
            lastTimerTick = Date()
            isPlaying.toggle()
        }
    }

    public func seek(to newTime: TimeInterval, session: TypingSession) {
        currentTime = newTime
        world.reset()
        activeKeyCodes.removeAll()
        nextEventIndex = session.events.firstIndex(where: { $0.timestamp >= newTime }) ?? session.events.count
    }

    public func tick(now: Date, session: TypingSession, soundEngine: SoundEngine, totalDuration: TimeInterval) {
        guard isPlaying else { return }
        let dt = min(0.05, max(0, now.timeIntervalSince(lastTimerTick)))
        lastTimerTick = now
        currentTime = min(totalDuration, currentTime + dt * speed)

        while nextEventIndex < session.events.count && session.events[nextEventIndex].timestamp <= currentTime {
            let ev = session.events[nextEventIndex]
            nextEventIndex += 1
            world.spawnEvent(ev)
            activeKeyCodes[ev.keyCode] = now

            if !muteReplay {
                soundEngine.playNote(for: ev.keyCode)
                if ev.effect != .letterJump {
                    soundEngine.playEffect(ev.effect)
                }
            }
        }

        activeKeyCodes = activeKeyCodes.filter { now.timeIntervalSince($0.value) < 0.45 }

        if currentTime >= totalDuration && nextEventIndex >= session.events.count {
            isPlaying = false
        }
    }
}

public struct ReplayView: View {
    public let session: TypingSession
    public let soundEngine: SoundEngine
    @ObservedObject public var model: ReplayViewModel

    private let replayTimer = Timer.publish(every: 1.0 / 60.0, on: .main, in: .common).autoconnect()

    public init(session: TypingSession, soundEngine: SoundEngine, model: ReplayViewModel) {
        self.session = session
        self.soundEngine = soundEngine
        self.model = model
    }

    private var totalDuration: TimeInterval {
        max(0.5, session.events.last?.timestamp ?? session.duration)
    }

    public var body: some View {
        VStack(spacing: 14) {
            // Storybook Replay Stage with Floating Tahoe Glass Pill
            ZStack(alignment: .topLeading) {
                PlayCanvasView(world: model.world, showParentHint: false, isFullLockActive: true)
                    .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 22, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.24), lineWidth: 1)
                    )
                    .shadow(color: Color.black.opacity(0.14), radius: 16, y: 8)

                HStack(spacing: 8) {
                    Image(systemName: model.isPlaying ? "play.fill" : "pause.fill")
                        .font(.caption.bold())
                        .foregroundColor(.white)
                    Text("\(session.title) · \(model.nextEventIndex)/\(session.events.count)")
                        .font(.caption.weight(.semibold))
                        .foregroundColor(.white.opacity(0.92))
                }
                .padding(.horizontal, 13)
                .padding(.vertical, 7)
                .tahoeGlassPill(clear: true)
                .padding(14)
            }
            .frame(minHeight: 300, maxHeight: .infinity)

            // Frosted Keyboard Hand-Movement Heatmap
            KeyboardReplayHeatmapView(
                events: session.events,
                playedCount: model.nextEventIndex,
                activeKeyCodes: model.activeKeyCodes
            )
            .frame(height: 124)
            .tahoeGlassCard(cornerRadius: 18)

            // Floating Liquid Glass Transport Bar
            VStack(spacing: 10) {
                HStack(spacing: 12) {
                    Text(formatTime(model.currentTime))
                        .font(.system(.caption, design: .monospaced))
                        .foregroundColor(.secondary)
                        .frame(width: 42, alignment: .leading)

                    Slider(
                        value: Binding(
                            get: { model.currentTime },
                            set: { model.seek(to: $0, session: session) }
                        ),
                        in: 0...totalDuration
                    )

                    Text(formatTime(totalDuration))
                        .font(.system(.caption, design: .monospaced))
                        .foregroundColor(.secondary)
                        .frame(width: 42, alignment: .trailing)
                }

                HStack(spacing: 12) {
                    Button {
                        model.restart()
                    } label: {
                        Image(systemName: "backward.end.fill")
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .tahoeGlassPill(interactive: true)
                    }
                    .buttonStyle(.plain)
                    .help("Restart replay")

                    Button {
                        model.togglePlayPause(totalDuration: totalDuration)
                    } label: {
                        Label(model.isPlaying ? "Pause" : "Play", systemImage: model.isPlaying ? "pause.fill" : "play.fill")
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 18)
                            .padding(.vertical, 7)
                            .tahoeGlassPill(tint: Color.accentColor.opacity(0.65), interactive: true)
                    }
                    .buttonStyle(.plain)

                    Spacer()

                    Picker("Speed", selection: $model.speed) {
                        Text("0.5×").tag(0.5)
                        Text("1×").tag(1.0)
                        Text("2×").tag(2.0)
                        Text("4×").tag(4.0)
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 200)

                    Button {
                        model.muteReplay.toggle()
                    } label: {
                        Image(systemName: model.muteReplay ? "speaker.slash.fill" : "speaker.wave.2.fill")
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .tahoeGlassPill(interactive: true)
                    }
                    .buttonStyle(.plain)
                    .help("Mute replay audio")
                }
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
            .tahoeGlassCard(cornerRadius: 18)
        }
        .padding(20)
        .onAppear {
            model.bind(session: session)
        }
        .onReceive(replayTimer) { now in
            model.tick(now: now, session: session, soundEngine: soundEngine, totalDuration: totalDuration)
        }
        .onChange(of: session.id) {
            model.bind(session: session)
        }
        .onDisappear {
            model.isPlaying = false
        }
    }

    private func formatTime(_ seconds: TimeInterval) -> String {
        let s = Int(seconds.rounded())
        return String(format: "%d:%02d", s / 60, s % 60)
    }
}

private struct KeyboardReplayHeatmapView: View {
    let events: [KeystrokeEvent]
    let playedCount: Int
    let activeKeyCodes: [UInt16: Date]

    var body: some View {
        Canvas { ctx, size in
            let padX: CGFloat = 20
            let padY: CGFloat = 14
            let inner = CGRect(x: padX, y: padY, width: size.width - padX * 2, height: size.height - padY * 2)

            var counts: [UInt16: Int] = [:]
            let slice = events.prefix(playedCount)
            for ev in slice {
                counts[ev.keyCode, default: 0] += 1
            }
            let maxCount = Double(max(1, counts.values.max() ?? 1))

            for key in KeyboardLayout.allKeys {
                let cx = inner.minX + CGFloat(key.normX) * inner.width
                let cy = inner.minY + CGFloat(key.normY) * inner.height
                let kw: CGFloat = key.keyCode == 49 ? inner.width * 0.24 : inner.width * 0.052
                let kh: CGFloat = inner.height * 0.135
                let rect = CGRect(x: cx - kw * 0.5, y: cy - kh * 0.5, width: kw, height: kh)
                let rounded = Path(roundedRect: rect, cornerRadius: 5)

                let isActive = activeKeyCodes[key.keyCode] != nil
                let count = counts[key.keyCode] ?? 0
                let heat = Double(count) / maxCount

                let fillColor: Color
                if isActive {
                    fillColor = Color(red: 0.90, green: 0.52, blue: 0.34)
                } else if count > 0 {
                    fillColor = Color.accentColor.opacity(0.20 + heat * 0.60)
                } else {
                    fillColor = Color.primary.opacity(0.06)
                }
                ctx.fill(rounded, with: .color(fillColor))
                ctx.stroke(rounded, with: .color(Color.white.opacity(isActive ? 0.6 : 0.16)), lineWidth: 0.75)

                let text = Text(key.label.prefix(3))
                    .font(.system(size: 8, weight: .semibold, design: .rounded))
                    .foregroundColor(isActive ? .white : .primary.opacity(0.7))
                ctx.draw(text, at: CGPoint(x: cx, y: cy))
            }

            if slice.count >= 2 {
                let tail = Array(slice.suffix(12))
                var trail = Path()
                for (i, ev) in tail.enumerated() {
                    let pt = CGPoint(
                        x: inner.minX + CGFloat(ev.normX) * inner.width,
                        y: inner.minY + CGFloat(ev.normY) * inner.height
                    )
                    if i == 0 { trail.move(to: pt) } else { trail.addLine(to: pt) }
                }
                ctx.stroke(
                    trail,
                    with: .color(Color(red: 0.92, green: 0.55, blue: 0.36).opacity(0.7)),
                    style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round)
                )
            }
        }
    }
}
