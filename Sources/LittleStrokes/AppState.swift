import SwiftUI
import AppKit
import LittleStrokesCore

public enum WorkspaceSection: String, CaseIterable, Identifiable {
    case play = "Play"
    case replay = "Replay"
    case artStudio = "Art Studio"
    case settings = "Settings"

    public var id: String { rawValue }

    public var iconName: String {
        switch self {
        case .play: return "moon.stars.fill"
        case .replay: return "play.circle.fill"
        case .artStudio: return "paintpalette.fill"
        case .settings: return "slider.horizontal.3"
        }
    }
}

/// Borderless fullscreen window that accepts key events cleanly above the Menu Bar & Dock.
private final class ToddlerShieldWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}

@MainActor
public final class AppState: ObservableObject {
    @Published public var sessions: [TypingSession] = []
    @Published public var selectedSessionID: UUID?
    @Published public var activeSection: WorkspaceSection = .play
    @Published public var isPlaySessionActive: Bool = false
    @Published public var isAccessibilityGranted: Bool = false
    @Published public var isFullLockActive: Bool = false
    @Published public var soundEnabled: Bool = true {
        didSet { soundEngine.isMuted = !soundEnabled }
    }
    @Published public var wellnessSettings: PlayWellnessSettings {
        didSet {
            saveWellnessSettings()
            applyWellnessSettings()
        }
    }
    @Published public var lastExitNotice: String?
    @Published public var renamingSession: TypingSession?
    @Published public var renameDraft: String = ""

    public let store = SessionStore()
    public let soundEngine = SoundEngine()
    public let lockManager = SystemLockManager()
    public let liveWorld = PlayWorldController()
    public let replayModel = ReplayViewModel()
    public let artStudioModel = ArtStudioViewModel()

    public let previewWorld = PlayWorldController()
    private let triggerEngine = TriggerEngine(specialCooldown: 0.65)
    private let sessionPacer = SessionPacer(totalDuration: 300.0, windDownDuration: 60.0)
    private var activeSessionStart: Date?
    private var activeSessionStartUptime: TimeInterval = 0
    private var recordedEvents: [KeystrokeEvent] = []
    private var shieldWindows: [NSWindow] = []
    private var accessibilityPollTimer: Timer?
    private var phasePollTimer: Timer?

    private static let settingsDefaultsKey = "com.littlestrokes.wellnessSettings.v1"
    private static let legacySettingsDefaultsKey = "com.ethitypingapp.wellnessSettings.v1"

    public init() {
        self.wellnessSettings = Self.loadWellnessSettings()
        applyWellnessSettings()
        refreshAccessibilityStatus()
        loadSessions()
        wireLockCallbacks()
        startAccessibilityWatcher()
    }

    public var selectedSession: TypingSession? {
        if let id = selectedSessionID, let match = sessions.first(where: { $0.id == id }) {
            return match
        }
        return sessions.first
    }

    public var dailyPlaySummary: DailyPlaySummary {
        DailyPlaySummary.compute(from: sessions)
    }

    public var isCurrentlyBedtimeHours: Bool {
        wellnessSettings.isWithinBedtimeHours()
    }

    private func applyWellnessSettings() {
        soundEngine.maxVolume = wellnessSettings.maxVolume
        let nightAmber = wellnessSettings.isWithinBedtimeHours()
        liveWorld.configure(settings: wellnessSettings, nightAmberActive: nightAmber)
        previewWorld.configure(settings: wellnessSettings, nightAmberActive: false)
        replayModel.world.configure(settings: wellnessSettings, nightAmberActive: false)
    }

    private func saveWellnessSettings() {
        if let data = try? JSONEncoder().encode(wellnessSettings) {
            UserDefaults.standard.set(data, forKey: Self.settingsDefaultsKey)
        }
    }

    private static func loadWellnessSettings() -> PlayWellnessSettings {
        if let data = UserDefaults.standard.data(forKey: settingsDefaultsKey),
           let decoded = try? JSONDecoder().decode(PlayWellnessSettings.self, from: data) {
            return decoded
        }
        if let legacyData = UserDefaults.standard.data(forKey: legacySettingsDefaultsKey),
           let decoded = try? JSONDecoder().decode(PlayWellnessSettings.self, from: legacyData) {
            return decoded
        }
        return PlayWellnessSettings()
    }

    private func wireLockCallbacks() {
        lockManager.onKeyDown = { [weak self] captured in
            Task { @MainActor in
                self?.handleLiveKeyDown(captured)
            }
        }
        lockManager.onSpecialSystemKey = { [weak self] in
            Task { @MainActor in
                guard let self, self.isPlaySessionActive else { return }
                self.liveWorld.spawnSleepyTwinkle(normX: 0.5)
                self.soundEngine.playLullabyTwinkle()
            }
        }
        lockManager.onParentExit = { [weak self] reason in
            Task { @MainActor in
                self?.endPlaySession(reason: reason)
            }
        }
        lockManager.onManualWindDown = { [weak self] in
            Task { @MainActor in
                self?.triggerManualWindDown()
            }
        }
    }

    private func startAccessibilityWatcher() {
        accessibilityPollTimer = Timer.scheduledTimer(withTimeInterval: 2.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.refreshAccessibilityStatus()
            }
        }
    }

    public func refreshAccessibilityStatus() {
        isAccessibilityGranted = SystemLockManager.isAccessibilityTrusted(prompt: false)
    }

    public func requestAccessibilityPermission() {
        SystemLockManager.openAccessibilitySettings()
        refreshAccessibilityStatus()
    }

    public func loadSessions() {
        sessions = store.loadAll()
        if selectedSessionID == nil || !sessions.contains(where: { $0.id == selectedSessionID }) {
            selectedSessionID = sessions.first?.id
        }
    }

    // MARK: - Toddler Play Session Lifecycle

    public func startPlaySession() {
        guard !isPlaySessionActive else { return }
        refreshAccessibilityStatus()

        let now = Date()
        let nightAmber = wellnessSettings.isWithinBedtimeHours(date: now)
        let effectiveDuration = wellnessSettings.effectiveSessionSeconds(at: now)
        let effectiveWindDown = TimeInterval(min(wellnessSettings.windDownSeconds, nightAmber ? 45 : wellnessSettings.windDownSeconds))

        liveWorld.reset()
        liveWorld.configure(settings: wellnessSettings, nightAmberActive: nightAmber)
        triggerEngine.reset()
        sessionPacer.reset(totalDuration: effectiveDuration, windDownDuration: effectiveWindDown)
        soundEngine.windDownAttenuation = 0.0
        soundEngine.maxVolume = wellnessSettings.maxVolume

        recordedEvents.removeAll()
        activeSessionStart = now
        activeSessionStartUptime = ProcessInfo.processInfo.systemUptime
        lastExitNotice = nil

        // Engage system-level lockdown (CGEventTap + Kiosk presentation options)
        isFullLockActive = lockManager.engageLock()
        isPlaySessionActive = true

        // Cover every connected screen with a shielding fullscreen window
        shieldWindows.removeAll()
        let screens = NSScreen.screens
        let primaryScreen = NSScreen.main ?? screens.first

        for screen in screens {
            let win = ToddlerShieldWindow(
                contentRect: screen.frame,
                styleMask: [.borderless],
                backing: .buffered,
                defer: false
            )
            win.setFrame(screen.frame, display: true)
            win.level = .screenSaver
            win.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
            win.isOpaque = true
            win.backgroundColor = NSColor(red: 0.14, green: 0.18, blue: 0.34, alpha: 1.0)
            win.hidesOnDeactivate = false
            win.isReleasedWhenClosed = false

            if screen == primaryScreen {
                let rootView = PlayCanvasView(
                    world: liveWorld,
                    showParentHint: true,
                    isFullLockActive: isFullLockActive
                )
                win.contentView = NSHostingView(rootView: rootView)
            } else {
                let shieldView = SecondaryDisplayShieldView()
                win.contentView = NSHostingView(rootView: shieldView)
            }

            win.makeKeyAndOrderFront(nil)
            shieldWindows.append(win)
        }

        // Start gentle phase timer for sunset wind-down & goodnight transition
        phasePollTimer?.invalidate()
        phasePollTimer = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.updateActivePhase()
            }
        }
        updateActivePhase()

        NSApp.activate(ignoringOtherApps: true)
        if let mainShield = shieldWindows.first {
            mainShield.makeKeyAndOrderFront(nil)
        }
        soundEngine.playLullabyTwinkle()
    }

    public func triggerManualWindDown() {
        guard isPlaySessionActive else { return }
        let elapsed = max(0, ProcessInfo.processInfo.systemUptime - activeSessionStartUptime)
        sessionPacer.triggerManualWindDown(at: elapsed, duration: 30.0)
        updateActivePhase()
    }

    private func updateActivePhase() {
        guard isPlaySessionActive else { return }
        let elapsed = max(0, ProcessInfo.processInfo.systemUptime - activeSessionStartUptime)
        let snap = sessionPacer.snapshot(at: elapsed)
        liveWorld.updatePhase(snap)
        soundEngine.windDownAttenuation = Float(snap.windDownProgress)
    }

    private func handleLiveKeyDown(_ captured: CapturedKeyEvent) {
        guard isPlaySessionActive else { return }

        liveWorld.exitProgress = lockManager.exitDetector.currentProgress

        let keyInfo = KeyboardLayout.info(for: captured.keyCode, fallbackCharacter: captured.character)
        let offset = max(0, captured.timestamp - activeSessionStartUptime)

        let effect = triggerEngine.evaluate(
            keyCode: captured.keyCode,
            displayLabel: keyInfo.label,
            modifiers: captured.modifiers,
            simultaneousKeys: captured.simultaneousKeys,
            timestamp: offset
        )

        let event = KeystrokeEvent(
            timestamp: offset,
            keyCode: captured.keyCode,
            character: captured.character,
            displayLabel: keyInfo.label,
            modifiers: captured.modifiers,
            simultaneousKeys: captured.simultaneousKeys,
            normX: keyInfo.normX,
            normY: keyInfo.normY,
            effect: effect
        )

        // Always record 100% of keystrokes locally for Replay & Abstract Art
        recordedEvents.append(event)

        // Apply research-backed sensory pacing & goodnight phase limits
        let allowance = sessionPacer.evaluateSensoryOutput(
            at: offset,
            effect: effect,
            profile: wellnessSettings.sensoryProfile
        )

        if allowance.isLullabyOnly {
            liveWorld.spawnSleepyTwinkle(normX: event.normX)
            soundEngine.playLullabyTwinkle()
            return
        }

        if allowance.allowVisualSpawn {
            liveWorld.spawnEvent(event)
        }

        if allowance.allowNoteSound {
            if captured.simultaneousKeys >= 2 {
                soundEngine.playWarmChord(for: captured.keyCode)
            } else {
                soundEngine.playNote(for: captured.keyCode)
            }
        }

        if allowance.allowSpecialSound && effect != .letterJump {
            soundEngine.playEffect(effect)
        }
    }

    public func endPlaySession(reason: ExitReason) {
        guard isPlaySessionActive else { return }

        phasePollTimer?.invalidate()
        phasePollTimer = nil
        soundEngine.windDownAttenuation = 0.0

        lockManager.disengageLock()
        isFullLockActive = false
        isPlaySessionActive = false

        for win in shieldWindows {
            win.orderOut(nil)
            win.close()
        }
        shieldWindows.removeAll()

        // Strip trailing "e", "x", "i" when exited via typed "exit"
        var finalEvents = recordedEvents
        if reason == .typedSequence && finalEvents.count >= 3 {
            let tail = finalEvents.suffix(3).map { $0.displayLabel.lowercased() }
            if tail == ["e", "x", "i"] {
                finalEvents.removeLast(3)
            }
        }

        if let startedAt = activeSessionStart, !finalEvents.isEmpty {
            let session = TypingSession(
                title: SessionStore.defaultTitle(for: startedAt),
                startedAt: startedAt,
                endedAt: Date(),
                events: finalEvents
            )
            _ = try? store.save(session)
            loadSessions()
            selectedSessionID = session.id
            activeSection = .artStudio
            lastExitNotice = "Saved \(session.keystrokeCount) keystrokes! Ready to replay or turn into abstract art."
        } else {
            lastExitNotice = reason == .shortcutCombo
                ? "Exited play mode via ⌃⌥⌘Q."
                : "Exited play mode via \"exit\"."
        }

        recordedEvents.removeAll()
        activeSessionStart = nil
        NSApp.activate(ignoringOtherApps: true)
    }

    // MARK: - Session Management

    public func deleteSession(_ session: TypingSession) {
        try? store.delete(id: session.id)
        loadSessions()
    }

    public func renameSession(_ session: TypingSession, newTitle: String) {
        let trimmed = newTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        _ = try? store.rename(id: session.id, newTitle: trimmed)
        loadSessions()
    }

    public func createSampleSession() {
        let start = Date().addingTimeInterval(-90)
        let sampleKeySequence: [(UInt16, Int)] = [
            (0, 1), (1, 1), (2, 2), (8, 1), (1, 2), (4, 1), (38, 1), (40, 2), (37, 1),
            (49, 2), (12, 1), (13, 1), (14, 1), (15, 2), (17, 1), (16, 1), (32, 3),
            (34, 1), (31, 1), (35, 2), (46, 1), (45, 1), (11, 2), (9, 1), (8, 2),
            (7, 1), (6, 1), (1, 3), (2, 1), (3, 1), (5, 2), (4, 1), (49, 2),
            (18, 1), (19, 1), (20, 2), (21, 1), (23, 1), (22, 1), (26, 2), (28, 1),
            (8, 2), (0, 1), (1, 2), (4, 1), (38, 1), (46, 2), (49, 3), (15, 1), (17, 2)
        ]

        let localTrigger = TriggerEngine(specialCooldown: 0.45)
        var t: TimeInterval = 0.2
        var events: [KeystrokeEvent] = []
        for (idx, item) in sampleKeySequence.enumerated() {
            let info = KeyboardLayout.info(for: item.0)
            let effect = localTrigger.evaluate(
                keyCode: item.0,
                displayLabel: info.label,
                modifiers: [],
                simultaneousKeys: item.1,
                timestamp: t
            )
            events.append(KeystrokeEvent(
                timestamp: t,
                keyCode: item.0,
                character: info.label.lowercased(),
                displayLabel: info.label,
                modifiers: [],
                simultaneousKeys: item.1,
                normX: info.normX,
                normY: info.normY,
                effect: effect
            ))
            t += (idx % 5 == 0) ? 0.65 : 0.26
        }

        let session = TypingSession(
            title: "Sample Play · Cars & Sheep",
            startedAt: start,
            endedAt: start.addingTimeInterval(t + 1.0),
            events: events
        )
        _ = try? store.save(session)
        loadSessions()
        selectedSessionID = session.id
    }

    public func cleanupOnTerminate() {
        accessibilityPollTimer?.invalidate()
        phasePollTimer?.invalidate()
        lockManager.disengageLock()
        soundEngine.stop()
    }
}

private struct SecondaryDisplayShieldView: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.14, green: 0.18, blue: 0.34),
                    Color(red: 0.24, green: 0.26, blue: 0.44)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            VStack(spacing: 10) {
                Image(systemName: "moon.stars.fill")
                    .font(.system(size: 42))
                    .foregroundColor(Color(red: 1.0, green: 0.94, blue: 0.76).opacity(0.65))
                Text("LittleStrokes Storytime Active on Primary Screen")
                    .font(.system(size: 16, weight: .medium, design: .rounded))
                    .foregroundColor(.white.opacity(0.72))
            }
        }
        .ignoresSafeArea()
    }
}
