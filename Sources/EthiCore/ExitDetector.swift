import Foundation

public enum ExitReason: String, Equatable, Sendable {
    case shortcutCombo
    case typedSequence
}

/// Reliable parent exit detector supporting BOTH:
/// 1. Keyboard shortcut: Ctrl + Option + Cmd + Q
/// 2. Typed word sequence: "exit" (case-insensitive, resilient to prior toddler mashing)
public final class ExitDetector: @unchecked Sendable {
    private let targetPhrase: [Character]
    private let maxInterKeyInterval: TimeInterval
    private var matchedLength: Int = 0
    private var lastMatchTime: TimeInterval?

    public init(phrase: String = "exit", maxInterKeyInterval: TimeInterval = 4.0) {
        self.targetPhrase = Array(phrase.lowercased())
        self.maxInterKeyInterval = maxInterKeyInterval
    }

    public var currentProgress: Int {
        matchedLength
    }

    public var targetLength: Int {
        targetPhrase.count
    }

    public func reset() {
        matchedLength = 0
        lastMatchTime = nil
    }

    /// Evaluates a key-down event and returns an `ExitReason` if the parent exit was triggered.
    public func processKeyDown(
        keyCode: UInt16,
        character: String,
        modifiers: KeyModifierFlags,
        isRepeat: Bool = false,
        timestamp: TimeInterval = ProcessInfo.processInfo.systemUptime
    ) -> ExitReason? {
        // 1. Check Ctrl + Option + Cmd + Q (keyCode 12 is physical Q on macOS)
        let requiredMods: KeyModifierFlags = [.control, .option, .command]
        let isQKey = (keyCode == 12) || (character.lowercased() == "q")
        if modifiers.contains(requiredMods) && isQKey {
            reset()
            return .shortcutCombo
        }

        // Ignore auto-repeats for typed phrase matching
        if isRepeat {
            return nil
        }

        // Ignore modifier-only or command-modified chords when checking the typed word "exit"
        if modifiers.contains(.command) || modifiers.contains(.control) || modifiers.contains(.option) {
            reset()
            return nil
        }

        // Determine letter from character or physical keyCode fallback (works across keyboard layouts)
        let resolvedChar: Character?
        if let first = character.lowercased().first, first.isLetter {
            resolvedChar = first
        } else {
            resolvedChar = Self.letterFromKeyCode(keyCode)
        }

        guard let char = resolvedChar else {
            reset()
            return nil
        }

        // Reset stale partial match if too much time elapsed between letters
        if let last = lastMatchTime, (timestamp - last) > maxInterKeyInterval {
            matchedLength = 0
        }

        if !targetPhrase.isEmpty && char == targetPhrase[matchedLength] {
            matchedLength += 1
            lastMatchTime = timestamp
            if matchedLength == targetPhrase.count {
                reset()
                return .typedSequence
            }
            return nil
        }

        // Handle overlapping start character (e.g. typing "e" then "e" -> still at 1)
        if !targetPhrase.isEmpty && char == targetPhrase[0] {
            matchedLength = 1
            lastMatchTime = timestamp
        } else {
            reset()
        }

        return nil
    }

    /// Checks the parent manual wind-down shortcut: Ctrl + Option + Cmd + W
    public static func isManualWindDownShortcut(
        keyCode: UInt16,
        character: String,
        modifiers: KeyModifierFlags
    ) -> Bool {
        let requiredMods: KeyModifierFlags = [.control, .option, .command]
        let isWKey = (keyCode == 13) || (character.lowercased() == "w")
        return modifiers.contains(requiredMods) && isWKey
    }

    private static func letterFromKeyCode(_ keyCode: UInt16) -> Character? {
        switch keyCode {
        case 14: return "e"
        case 7: return "x"
        case 34: return "i"
        case 17: return "t"
        case 12: return "q"
        default: return nil
        }
    }
}
