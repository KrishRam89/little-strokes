import SwiftUI
import AppKit
import EthiCore

public enum WorkspaceSection: String, CaseIterable, Identifiable {
    case play = "Play Mode"
    case replay = "Replay"
    case artStudio = "Abstract Art"

    public var id: String { rawValue }

    public var iconName: String {
        switch self {
        case .play: return "sparkles"
        case .replay: return "play.circle.fill"
        case .artStudio: return "paintpalette.fill"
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
    @Published public var lastExitNotice: String?
    @Published public var renamingSession: TypingSession?
    @Published public var renameDraft: String = ""

    public let store = SessionStore()
    public let soundEngine = SoundEngine()
    public let lockManager = SystemLockManager()
    public let liveWorld = PlayWorldController()
    public let replayModel = ReplayViewModel()
    public let artStudioModel = ArtStudioViewModel()

    private let triggerEngine = TriggerEngine()
    private var activeSessionStart: Date?
    private var activeSessionStartUptime: TimeInterval = 0
    private var recordedEvents: [KeystrokeEvent] = []
    private var shieldWindows: [NSWindow] = []
    private var accessibilityPollTimer: Timer?

    public init() {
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

    private func wireLockCallbacks() {
        lockManager.onKeyDown = { [weak self] captured in
            Task { @MainActor in
                self?.handleLiveKeyDown(captured)
            }
        }
        lockManager.onSpecialSystemKey = { [weak self] in
            Task { @MainActor in
                self?.liveWorld.spawnRainbowCelebration()
                self?.soundEngine.playEffect(.rainbowBurst)
            }
        }
        lockManager.onParentExit = { [weak self] reason in
            Task { @MainActor in
                self?.endPlaySession(reason: reason)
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

        liveWorld.reset()
        triggerEngine.reset()
        recordedEvents.removeAll()
        activeSessionStart = Date()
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
            win.backgroundColor = NSColor(red: 0.42, green: 0.78, blue: 0.99, alpha: 1.0)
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
                // Secondary display shielding view so toddler cannot click other apps
                let shieldView = SecondaryDisplayShieldView()
                win.contentView = NSHostingView(rootView: shieldView)
            }

            win.makeKeyAndOrderFront(nil)
            shieldWindows.append(win)
        }

        NSApp.activate(ignoringOtherApps: true)
        if let mainShield = shieldWindows.first {
            mainShield.makeKeyAndOrderFront(nil)
        }
        soundEngine.playEffect(.rainbowBurst)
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

        recordedEvents.append(event)
        liveWorld.spawnEvent(event)

        // Musical marimba note on every keystroke + special animal/vehicle sound!
        soundEngine.playNote(for: captured.keyCode)
        if effect != .letterJump {
            soundEngine.playEffect(effect)
        }
    }

    public func endPlaySession(reason: ExitReason) {
        guard isPlaySessionActive else { return }

        lockManager.disengageLock()
        isFullLockActive = false
        isPlaySessionActive = false

        for win in shieldWindows {
            win.orderOut(nil)
            win.close()
        }
        shieldWindows.removeAll()

        // Strip the trailing "e", "x", "i" characters if exited by typing "exit"
        // ("t" was intercepted before recording, so remove up to 3 trailing e-x-i events)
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

    /// Creates a fun synthetic toddler play session so parents can preview Replay & Abstract Art immediately.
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

        let localTrigger = TriggerEngine(specialCooldown: 0.25)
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
            t += (idx % 5 == 0) ? 0.65 : 0.22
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
        lockManager.disengageLock()
        soundEngine.stop()
    }
}

private struct SecondaryDisplayShieldView: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.42, green: 0.78, blue: 0.99),
                    Color(red: 0.68, green: 0.90, blue: 1.00)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            VStack(spacing: 10) {
                Image(systemName: "lock.shield.fill")
                    .font(.system(size: 44))
                    .foregroundColor(.white.opacity(0.65))
                Text("Ethi Play Mode Active on Primary Screen")
                    .font(.system(size: 18, weight: .semibold, design: .rounded))
                    .foregroundColor(.white.opacity(0.75))
            }
        }
        .ignoresSafeArea()
    }
}
