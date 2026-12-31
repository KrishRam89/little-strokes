import Foundation
import Testing
@testable import EthiCore

@Suite("EthiCore Tests")
struct EthiCoreTests {

    // MARK: - ExitDetector Tests

    @Test("Ctrl+Option+Cmd+Q exits immediately")
    func shortcutComboExitsImmediately() {
        let detector = ExitDetector()
        let reason = detector.processKeyDown(
            keyCode: 12, // Q
            character: "q",
            modifiers: [.control, .option, .command],
            timestamp: 10.0
        )
        #expect(reason == .shortcutCombo)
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

    // MARK: - TriggerEngine Tests

    @Test("Cars, sheep, sheep flock, and palm smashes trigger fun effects")
    func carsSheepAndAnimalCombos() {
        let engine = TriggerEngine(specialCooldown: 0.1)

        #expect(engine.evaluate(keyCode: 8, displayLabel: "C", modifiers: [], simultaneousKeys: 1, timestamp: 1.0) == .car)
        #expect(engine.evaluate(keyCode: 1, displayLabel: "S", modifiers: [], simultaneousKeys: 1, timestamp: 2.0) == .sheep)
        #expect(engine.evaluate(keyCode: 4, displayLabel: "H", modifiers: [], simultaneousKeys: 1, timestamp: 2.2) == .sheepFlock)
        #expect(engine.evaluate(keyCode: 38, displayLabel: "J", modifiers: [], simultaneousKeys: 1, timestamp: 3.0) == .letterJump)

        let smash = engine.evaluate(keyCode: 38, displayLabel: "J", modifiers: [], simultaneousKeys: 3, timestamp: 4.0)
        #expect(smash != .letterJump)
    }

    // MARK: - SessionStore Tests

    @Test("Local session persistence saves, loads, renames, and deletes cleanly")
    func sessionStorePersistenceRoundTrip() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("EthiTests-\(UUID().uuidString)", isDirectory: true)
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
            KeystrokeEvent(timestamp: 1.4, keyCode: 49, character: " ", displayLabel: "SPACE", simultaneousKeys: 2, normX: 0.47, normY: 0.91, effect: .rainbowBurst)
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
