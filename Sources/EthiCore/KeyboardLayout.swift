import Foundation

public enum HandZone: String, Codable, Sendable {
    case left
    case center
    case right
}

public struct PhysicalKeyInfo: Sendable, Equatable {
    public let keyCode: UInt16
    public let label: String
    public let normX: Double
    public let normY: Double
    public let row: Int
    public let handZone: HandZone

    public init(keyCode: UInt16, label: String, normX: Double, normY: Double, row: Int) {
        self.keyCode = keyCode
        self.label = label
        self.normX = normX
        self.normY = normY
        self.row = row
        if normX < 0.36 {
            self.handZone = .left
        } else if normX > 0.64 {
            self.handZone = .right
        } else {
            self.handZone = .center
        }
    }
}

/// Physical MacBook / ANSI QWERTY keyboard map translating macOS virtual keyCodes
/// to normalized 2D coordinates (0...1, 0...1) so toddler hand trajectories can be
/// accurately visualized and turned into generative abstract art.
public enum KeyboardLayout {
    public static let allKeys: [PhysicalKeyInfo] = [
        // Row 0: Function row (y = 0.08)
        PhysicalKeyInfo(keyCode: 53, label: "ESC", normX: 0.04, normY: 0.08, row: 0),
        PhysicalKeyInfo(keyCode: 122, label: "F1", normX: 0.12, normY: 0.08, row: 0),
        PhysicalKeyInfo(keyCode: 120, label: "F2", normX: 0.19, normY: 0.08, row: 0),
        PhysicalKeyInfo(keyCode: 99, label: "F3", normX: 0.26, normY: 0.08, row: 0),
        PhysicalKeyInfo(keyCode: 118, label: "F4", normX: 0.33, normY: 0.08, row: 0),
        PhysicalKeyInfo(keyCode: 96, label: "F5", normX: 0.40, normY: 0.08, row: 0),
        PhysicalKeyInfo(keyCode: 97, label: "F6", normX: 0.47, normY: 0.08, row: 0),
        PhysicalKeyInfo(keyCode: 98, label: "F7", normX: 0.54, normY: 0.08, row: 0),
        PhysicalKeyInfo(keyCode: 100, label: "F8", normX: 0.61, normY: 0.08, row: 0),
        PhysicalKeyInfo(keyCode: 101, label: "F9", normX: 0.68, normY: 0.08, row: 0),
        PhysicalKeyInfo(keyCode: 109, label: "F10", normX: 0.75, normY: 0.08, row: 0),
        PhysicalKeyInfo(keyCode: 103, label: "F11", normX: 0.82, normY: 0.08, row: 0),
        PhysicalKeyInfo(keyCode: 111, label: "F12", normX: 0.89, normY: 0.08, row: 0),

        // Row 1: Number row (y = 0.24)
        PhysicalKeyInfo(keyCode: 50, label: "`", normX: 0.04, normY: 0.24, row: 1),
        PhysicalKeyInfo(keyCode: 18, label: "1", normX: 0.11, normY: 0.24, row: 1),
        PhysicalKeyInfo(keyCode: 19, label: "2", normX: 0.18, normY: 0.24, row: 1),
        PhysicalKeyInfo(keyCode: 20, label: "3", normX: 0.25, normY: 0.24, row: 1),
        PhysicalKeyInfo(keyCode: 21, label: "4", normX: 0.32, normY: 0.24, row: 1),
        PhysicalKeyInfo(keyCode: 23, label: "5", normX: 0.39, normY: 0.24, row: 1),
        PhysicalKeyInfo(keyCode: 22, label: "6", normX: 0.46, normY: 0.24, row: 1),
        PhysicalKeyInfo(keyCode: 26, label: "7", normX: 0.53, normY: 0.24, row: 1),
        PhysicalKeyInfo(keyCode: 28, label: "8", normX: 0.60, normY: 0.24, row: 1),
        PhysicalKeyInfo(keyCode: 25, label: "9", normX: 0.67, normY: 0.24, row: 1),
        PhysicalKeyInfo(keyCode: 29, label: "0", normX: 0.74, normY: 0.24, row: 1),
        PhysicalKeyInfo(keyCode: 27, label: "-", normX: 0.81, normY: 0.24, row: 1),
        PhysicalKeyInfo(keyCode: 24, label: "=", normX: 0.88, normY: 0.24, row: 1),
        PhysicalKeyInfo(keyCode: 51, label: "⌫", normX: 0.95, normY: 0.24, row: 1),

        // Row 2: Top alpha row (y = 0.41)
        PhysicalKeyInfo(keyCode: 48, label: "⇥", normX: 0.05, normY: 0.41, row: 2),
        PhysicalKeyInfo(keyCode: 12, label: "Q", normX: 0.13, normY: 0.41, row: 2),
        PhysicalKeyInfo(keyCode: 13, label: "W", normX: 0.20, normY: 0.41, row: 2),
        PhysicalKeyInfo(keyCode: 14, label: "E", normX: 0.27, normY: 0.41, row: 2),
        PhysicalKeyInfo(keyCode: 15, label: "R", normX: 0.34, normY: 0.41, row: 2),
        PhysicalKeyInfo(keyCode: 17, label: "T", normX: 0.41, normY: 0.41, row: 2),
        PhysicalKeyInfo(keyCode: 16, label: "Y", normX: 0.48, normY: 0.41, row: 2),
        PhysicalKeyInfo(keyCode: 32, label: "U", normX: 0.55, normY: 0.41, row: 2),
        PhysicalKeyInfo(keyCode: 34, label: "I", normX: 0.62, normY: 0.41, row: 2),
        PhysicalKeyInfo(keyCode: 31, label: "O", normX: 0.69, normY: 0.41, row: 2),
        PhysicalKeyInfo(keyCode: 35, label: "P", normX: 0.76, normY: 0.41, row: 2),
        PhysicalKeyInfo(keyCode: 33, label: "[", normX: 0.83, normY: 0.41, row: 2),
        PhysicalKeyInfo(keyCode: 30, label: "]", normX: 0.90, normY: 0.41, row: 2),
        PhysicalKeyInfo(keyCode: 42, label: "\\", normX: 0.96, normY: 0.41, row: 2),

        // Row 3: Home row (y = 0.58)
        PhysicalKeyInfo(keyCode: 57, label: "⇪", normX: 0.06, normY: 0.58, row: 3),
        PhysicalKeyInfo(keyCode: 0, label: "A", normX: 0.15, normY: 0.58, row: 3),
        PhysicalKeyInfo(keyCode: 1, label: "S", normX: 0.22, normY: 0.58, row: 3),
        PhysicalKeyInfo(keyCode: 2, label: "D", normX: 0.29, normY: 0.58, row: 3),
        PhysicalKeyInfo(keyCode: 3, label: "F", normX: 0.36, normY: 0.58, row: 3),
        PhysicalKeyInfo(keyCode: 5, label: "G", normX: 0.43, normY: 0.58, row: 3),
        PhysicalKeyInfo(keyCode: 4, label: "H", normX: 0.50, normY: 0.58, row: 3),
        PhysicalKeyInfo(keyCode: 38, label: "J", normX: 0.57, normY: 0.58, row: 3),
        PhysicalKeyInfo(keyCode: 40, label: "K", normX: 0.64, normY: 0.58, row: 3),
        PhysicalKeyInfo(keyCode: 37, label: "L", normX: 0.71, normY: 0.58, row: 3),
        PhysicalKeyInfo(keyCode: 41, label: ";", normX: 0.78, normY: 0.58, row: 3),
        PhysicalKeyInfo(keyCode: 39, label: "'", normX: 0.85, normY: 0.58, row: 3),
        PhysicalKeyInfo(keyCode: 36, label: "↩", normX: 0.94, normY: 0.58, row: 3),

        // Row 4: Bottom alpha row (y = 0.75)
        PhysicalKeyInfo(keyCode: 56, label: "⇧", normX: 0.07, normY: 0.75, row: 4),
        PhysicalKeyInfo(keyCode: 6, label: "Z", normX: 0.18, normY: 0.75, row: 4),
        PhysicalKeyInfo(keyCode: 7, label: "X", normX: 0.25, normY: 0.75, row: 4),
        PhysicalKeyInfo(keyCode: 8, label: "C", normX: 0.32, normY: 0.75, row: 4),
        PhysicalKeyInfo(keyCode: 9, label: "V", normX: 0.39, normY: 0.75, row: 4),
        PhysicalKeyInfo(keyCode: 11, label: "B", normX: 0.46, normY: 0.75, row: 4),
        PhysicalKeyInfo(keyCode: 45, label: "N", normX: 0.53, normY: 0.75, row: 4),
        PhysicalKeyInfo(keyCode: 46, label: "M", normX: 0.60, normY: 0.75, row: 4),
        PhysicalKeyInfo(keyCode: 43, label: ",", normX: 0.67, normY: 0.75, row: 4),
        PhysicalKeyInfo(keyCode: 47, label: ".", normX: 0.74, normY: 0.75, row: 4),
        PhysicalKeyInfo(keyCode: 44, label: "/", normX: 0.81, normY: 0.75, row: 4),
        PhysicalKeyInfo(keyCode: 60, label: "⇧", normX: 0.92, normY: 0.75, row: 4),

        // Row 5: Modifiers, spacebar, arrows (y = 0.91)
        PhysicalKeyInfo(keyCode: 63, label: "fn", normX: 0.04, normY: 0.91, row: 5),
        PhysicalKeyInfo(keyCode: 59, label: "⌃", normX: 0.11, normY: 0.91, row: 5),
        PhysicalKeyInfo(keyCode: 58, label: "⌥", normX: 0.18, normY: 0.91, row: 5),
        PhysicalKeyInfo(keyCode: 55, label: "⌘", normX: 0.26, normY: 0.91, row: 5),
        PhysicalKeyInfo(keyCode: 49, label: "SPACE", normX: 0.47, normY: 0.91, row: 5),
        PhysicalKeyInfo(keyCode: 54, label: "⌘", normX: 0.68, normY: 0.91, row: 5),
        PhysicalKeyInfo(keyCode: 61, label: "⌥", normX: 0.75, normY: 0.91, row: 5),
        PhysicalKeyInfo(keyCode: 123, label: "◀", normX: 0.83, normY: 0.93, row: 5),
        PhysicalKeyInfo(keyCode: 126, label: "▲", normX: 0.89, normY: 0.88, row: 5),
        PhysicalKeyInfo(keyCode: 125, label: "▼", normX: 0.89, normY: 0.95, row: 5),
        PhysicalKeyInfo(keyCode: 124, label: "▶", normX: 0.95, normY: 0.93, row: 5)
    ]

    private static let byKeyCode: [UInt16: PhysicalKeyInfo] = {
        Dictionary(uniqueKeysWithValues: allKeys.map { ($0.keyCode, $0) })
    }()

    public static func info(for keyCode: UInt16, fallbackCharacter: String = "") -> PhysicalKeyInfo {
        if let found = byKeyCode[keyCode] {
            return found
        }
        let cleaned = fallbackCharacter.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        let label = cleaned.isEmpty ? "★" : String(cleaned.prefix(2))
        // Deterministic fallback position for external/extended keys
        let x = Double((Int(keyCode) * 37) % 88 + 6) / 100.0
        let y = Double((Int(keyCode) * 23) % 72 + 14) / 100.0
        return PhysicalKeyInfo(keyCode: keyCode, label: label, normX: x, normY: y, row: 3)
    }

    /// Returns a pleasant pentatonic note index (0...14) sweeping smoothly from left to right.
    public static func pentatonicNoteIndex(for keyCode: UInt16) -> Int {
        let info = self.info(for: keyCode)
        let xIndex = Int((info.normX * 12.0).rounded())
        let rowOffset = max(0, 4 - info.row)
        return max(0, min(14, xIndex + (rowOffset / 2)))
    }
}
