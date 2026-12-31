import Foundation
import Testing
@testable import LittleStrokesCore

@Suite("LittleStrokesCore Tests")
struct LittleStrokesCoreTests {

    // MARK: - ExitDetector & Parent Control Tests

    @Test("Ctrl+Option+Cmd+Q exits immediately")
    func shortcutComboExitsImmediately() {
        let detector = ExitDetector()
        let reason = detector.processKeyDown(
            keyCode: 12,
            character: "q",
            modifiers: [.control, .option, .command],
            timestamp: 10.0
        )
        #expect(reason == .shortcutCombo)
    }

    @Test("Ctrl+Option+Cmd+W triggers manual wind-down shortcut")
    func manualWindDownShortcutDetection() {
        #expect(ExitDetector.isManualWindDownShortcut(keyCode: 13, character: "w", modifiers: [.control, .option, .command]))
        #expect(!ExitDetector.isManualWindDownShortcut(keyCode: 13, character: "w", modifiers: [.command]))
        #expect(!ExitDetector.isManualWindDownShortcut(keyCode: 12, character: "q", modifiers: [.control, .option, .command]))
    }

    @Test("Incomplete modifier combos do not exit")
    func incompleteModifierCombosDoNotExit() {
        let detector = ExitDetector()
        #expect(detector.processKeyDown(keyCode: 12, character: "q", modifiers: [.command], timestamp: 1.0) == nil)
        #expect(detector.processKeyDown(keyCode: 12, character: "q", modifiers: [.control, .command], timestamp: 1.5) == nil)
        #expect(detector.processKeyDown(keyCode: 12, character: "q", modifiers: [.option, .command], timestamp: 2.0) == nil)
    }

    @Test("Typed 'exit' sequence succeeds even after toddler gibberish")
    func typedExitSequenceAfterToddlerGibberish() {
        let detector = ExitDetector()
        for (idx, ch) in ["a", "s", "d", "f", "e", "z", "q", "e", "x", "a"].enumerated() {
            let r = detector.processKeyDown(keyCode: 0, character: ch, modifiers: [], timestamp: Double(idx) * 0.2)
            #expect(r == nil)
        }

        #expect(detector.processKeyDown(keyCode: 14, character: "e", modifiers: [], timestamp: 5.0) == nil)
        #expect(detector.currentProgress == 1)
        #expect(detector.processKeyDown(keyCode: 7, character: "x", modifiers: [], timestamp: 5.2) == nil)
        #expect(detector.currentProgress == 2)
        #expect(detector.processKeyDown(keyCode: 34, character: "i", modifiers: [], timestamp: 5.4) == nil)
        #expect(detector.currentProgress == 3)
        let finalReason = detector.processKeyDown(keyCode: 17, character: "t", modifiers: [], timestamp: 5.6)
        #expect(finalReason == .typedSequence)
        #expect(detector.currentProgress == 0)
    }

    @Test("Overlapping 'e' prefix and key auto-repeat do not break exit")
    func overlappingPrefixAndAutoRepeatHandling() {
        let detector = ExitDetector()
        #expect(detector.processKeyDown(keyCode: 14, character: "e", modifiers: [], timestamp: 1.0) == nil)
        #expect(detector.processKeyDown(keyCode: 14, character: "e", modifiers: [], isRepeat: true, timestamp: 1.1) == nil)
        #expect(detector.currentProgress == 1)
        #expect(detector.processKeyDown(keyCode: 14, character: "e", modifiers: [], timestamp: 1.2) == nil)
        #expect(detector.currentProgress == 1)
        #expect(detector.processKeyDown(keyCode: 7, character: "x", modifiers: [], timestamp: 1.4) == nil)
        #expect(detector.processKeyDown(keyCode: 34, character: "i", modifiers: [], timestamp: 1.6) == nil)
        #expect(detector.processKeyDown(keyCode: 17, character: "t", modifiers: [], timestamp: 1.8) == .typedSequence)
    }

    @Test("Stale partial exit sequence resets after timeout")
    func typedExitResetsAfterTimeout() {
        let detector = ExitDetector(phrase: "exit", maxInterKeyInterval: 2.0)
        #expect(detector.processKeyDown(keyCode: 14, character: "e", modifiers: [], timestamp: 1.0) == nil)
        #expect(detector.processKeyDown(keyCode: 7, character: "x", modifiers: [], timestamp: 6.0) == nil)
        #expect(detector.currentProgress == 0)
    }

    // MARK: - KeyboardLayout Tests

    @Test("Physical Mac keyboard layout coordinates order left-to-right and top-to-bottom")
    func physicalKeyboardCoordinates() {
        let keyA = KeyboardLayout.info(for: 0)
        let keyL = KeyboardLayout.info(for: 37)
        let key1 = KeyboardLayout.info(for: 18)
        let space = KeyboardLayout.info(for: 49)

        #expect(keyA.label == "A")
        #expect(keyL.label == "L")
        #expect(keyA.normX < keyL.normX)
        #expect(key1.normY < space.normY)
        #expect(keyA.handZone == .left)
        #expect(keyL.handZone == .right)
        #expect(KeyboardLayout.pentatonicNoteIndex(for: 0) < KeyboardLayout.pentatonicNoteIndex(for: 37))
    }

    // MARK: - Deterministic Cause-and-Effect TriggerEngine Tests

    @Test("Predictable cause-and-effect: C/Space always Car, S/Return always Sheep, S+H always Sheep Flock")
    func deterministicTriggersNoRandomSlotMachine() {
        let engine = TriggerEngine(specialCooldown: 0.1)

        #expect(engine.evaluate(keyCode: 8, displayLabel: "C", modifiers: [], simultaneousKeys: 1, timestamp: 1.0) == .car)
        #expect(engine.evaluate(keyCode: 49, displayLabel: "SPACE", modifiers: [], simultaneousKeys: 1, timestamp: 1.5) == .car)
        #expect(engine.evaluate(keyCode: 49, displayLabel: "SPACE", modifiers: [], simultaneousKeys: 1, timestamp: 2.0) == .car)

        #expect(engine.evaluate(keyCode: 36, displayLabel: "↩", modifiers: [], simultaneousKeys: 1, timestamp: 2.5) == .sheep)
        #expect(engine.evaluate(keyCode: 1, displayLabel: "S", modifiers: [], simultaneousKeys: 1, timestamp: 3.0) == .sheep)
        #expect(engine.evaluate(keyCode: 4, displayLabel: "H", modifiers: [], simultaneousKeys: 1, timestamp: 3.2) == .sheepFlock)

        // Plain non-anchor letter -> Jumping Letter
        #expect(engine.evaluate(keyCode: 38, displayLabel: "J", modifiers: [], simultaneousKeys: 1, timestamp: 4.0) == .letterJump)

        // Palm smash is deterministic by side (left -> car, right -> sheep)
        #expect(engine.evaluate(keyCode: 0, displayLabel: "A", modifiers: [], simultaneousKeys: 3, timestamp: 5.0) == .car)
        #expect(engine.evaluate(keyCode: 38, displayLabel: "J", modifiers: [], simultaneousKeys: 3, timestamp: 6.0) == .sheep)
    }

    // MARK: - Child-Development Wellness & Pacing Tests

    @Test("SessionPacer transitions smoothly through storytime, windingDown, and sleeping phases")
    func sessionPacerTransitionsAndAntiMashThrottling() {
        let pacer = SessionPacer(totalDuration: 300.0, windDownDuration: 60.0)

        let startSnap = pacer.snapshot(at: 10.0)
        #expect(startSnap.phase == .storytime)
        #expect(startSnap.windDownProgress == 0.0)

        let duskSnap = pacer.snapshot(at: 270.0)
        #expect(duskSnap.phase == .windingDown)
        #expect(duskSnap.windDownProgress > 0.45 && duskSnap.windDownProgress < 0.55)

        let sleepSnap = pacer.snapshot(at: 305.0)
        #expect(sleepSnap.phase == .sleeping)
        #expect(sleepSnap.windDownProgress == 1.0)

        // Anti-mash throttle: two rapid hits 0.05s apart allow the first visual/sound, throttle the second
        let first = pacer.evaluateSensoryOutput(at: 10.0, effect: .car, profile: .calmStorybook)
        #expect(first.allowVisualSpawn)
        #expect(first.allowSpecialSound)

        let franticSecond = pacer.evaluateSensoryOutput(at: 10.05, effect: .car, profile: .calmStorybook)
        #expect(!franticSecond.allowVisualSpawn)
        #expect(!franticSecond.allowSpecialSound)

        // Sleeping phase blocks new spawns and only allows gentle lullaby twinkle
        let sleepyHit = pacer.evaluateSensoryOutput(at: 305.0, effect: .sheep, profile: .calmStorybook)
        #expect(!sleepyHit.allowVisualSpawn)
        #expect(!sleepyHit.allowNoteSound)
        #expect(!sleepyHit.allowSpecialSound)
        #expect(sleepyHit.isLullabyOnly)
    }

    @Test("Manual wind-down smoothly transitions to sleeping in 30 seconds")
    func manualWindDownArc() {
        let pacer = SessionPacer(totalDuration: nil, windDownDuration: 60.0)
        #expect(pacer.snapshot(at: 20.0).phase == .storytime)

        pacer.triggerManualWindDown(at: 20.0, duration: 30.0)
        let mid = pacer.snapshot(at: 35.0)
        #expect(mid.phase == .windingDown)
        #expect(mid.windDownProgress > 0.45 && mid.windDownProgress < 0.55)

        let done = pacer.snapshot(at: 52.0)
        #expect(done.phase == .sleeping)
    }

    @Test("Bedtime circadian guard handles overnight hours and caps session duration to 3 minutes")
    func bedtimeCircadianGuardWindow() {
        let settings = PlayWellnessSettings(
            sessionDurationMinutes: 10,
            bedtimeGuardEnabled: true,
            bedtimeStartHour: 19,
            bedtimeEndHour: 7
        )
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!

        let afternoon = cal.date(from: DateComponents(year: 2026, month: 12, day: 30, hour: 14))!
        let evening = cal.date(from: DateComponents(year: 2026, month: 12, day: 30, hour: 20))!
        let earlyMorning = cal.date(from: DateComponents(year: 2026, month: 12, day: 31, hour: 6))!

        #expect(!settings.isWithinBedtimeHours(date: afternoon, calendar: cal))
        #expect(settings.isWithinBedtimeHours(date: evening, calendar: cal))
        #expect(settings.isWithinBedtimeHours(date: earlyMorning, calendar: cal))

        #expect(settings.effectiveSessionSeconds(at: afternoon, calendar: cal) == 600.0)
        #expect(settings.effectiveSessionSeconds(at: evening, calendar: cal) == 180.0)
    }

    // MARK: - SessionStore & Daily Summary Tests

    @Test("Local session persistence saves, loads, renames, and deletes cleanly")
    func sessionStorePersistenceRoundTrip() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("LittleStrokesTests-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let store = SessionStore(directoryURL: tempDir)
        let now = Date()
        let ev1 = KeystrokeEvent(timestamp: 0.1, keyCode: 8, character: "c", displayLabel: "C", normX: 0.32, normY: 0.75, effect: .car)
        let ev2 = KeystrokeEvent(timestamp: 0.5, keyCode: 1, character: "s", displayLabel: "S", normX: 0.22, normY: 0.58, effect: .sheep)

        let s1 = TypingSession(title: "First Play", startedAt: now.addingTimeInterval(-60), endedAt: now.addingTimeInterval(-30), events: [ev1])
        let s2 = TypingSession(title: "Second Play", startedAt: now, endedAt: now.addingTimeInterval(15), events: [ev1, ev2])

        try store.save(s1)
        try store.save(s2)

        let loaded = store.loadAll()
        #expect(loaded.count == 2)
        #expect(loaded[0].id == s2.id)
        #expect(loaded[0].events.count == 2)

        let daily = DailyPlaySummary.compute(from: loaded, now: now)
        #expect(daily.sessionCountToday == 2)
        #expect(daily.totalSecondsToday >= 44.0)

        let renamed = try store.rename(id: s1.id, newTitle: "Renamed Play")
        #expect(renamed?.title == "Renamed Play")

        try store.delete(id: s2.id)
        #expect(store.loadAll().count == 1)
    }

    // MARK: - AbstractArtRenderer Tests

    @Test("Abstract art renderer exports valid PNGs for all 5 styles")
    func abstractArtRendersAllStylesToValidPNG() {
        let events: [KeystrokeEvent] = [
            KeystrokeEvent(timestamp: 0.1, keyCode: 0, character: "a", displayLabel: "A", simultaneousKeys: 1, normX: 0.15, normY: 0.58, effect: .letterJump),
            KeystrokeEvent(timestamp: 0.3, keyCode: 8, character: "c", displayLabel: "C", simultaneousKeys: 2, normX: 0.32, normY: 0.75, effect: .car),
            KeystrokeEvent(timestamp: 0.55, keyCode: 1, character: "s", displayLabel: "S", simultaneousKeys: 1, normX: 0.22, normY: 0.58, effect: .sheep),
            KeystrokeEvent(timestamp: 0.9, keyCode: 37, character: "l", displayLabel: "L", simultaneousKeys: 3, normX: 0.71, normY: 0.58, effect: .lion),
            KeystrokeEvent(timestamp: 1.4, keyCode: 49, character: " ", displayLabel: "SPACE", simultaneousKeys: 2, normX: 0.47, normY: 0.91, effect: .car)
        ]
        let session = TypingSession(
            title: "Test Art Session",
            startedAt: Date().addingTimeInterval(-10),
            endedAt: Date(),
            events: events
        )

        let pngHeader: [UInt8] = [0x89, 0x50, 0x4E, 0x47]
        for style in ArtStyle.allCases {
            let config = ArtConfiguration(style: style, palette: .sunsetCoral, seed: 123, includeGalleryFrame: true)
            let data = AbstractArtRenderer.renderPNGData(session: session, config: config, width: 600, height: 400)
            #expect(data != nil)
            if let data {
                #expect(data.count > 5000)
                #expect(Array(data.prefix(4)) == pngHeader)
            }
        }
    }
}
