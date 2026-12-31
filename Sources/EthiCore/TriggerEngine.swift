import Foundation

/// Deterministic, predictable cause-and-effect trigger engine designed around
/// Montessori and early-childhood psychology (zero variable-ratio "slot machine"
/// randomness). Every key and key combination consistently produces the same character.
public final class TriggerEngine: @unchecked Sendable {
    private var recentKeys: [(label: String, time: TimeInterval)] = []
    private var lastSpecialEffectTime: TimeInterval = -10.0

    /// Minimum spacing between special animal/vehicle spawns during rapid tapping.
    private let specialCooldown: TimeInterval

    public init(specialCooldown: TimeInterval = 0.65) {
        self.specialCooldown = specialCooldown
    }

    public func reset() {
        recentKeys.removeAll()
        lastSpecialEffectTime = -10.0
    }

    public func evaluate(
        keyCode: UInt16,
        displayLabel: String,
        modifiers: KeyModifierFlags,
        simultaneousKeys: Int,
        timestamp: TimeInterval
    ) -> PlayEffectKind {
        let upper = displayLabel.uppercased()
        recentKeys.append((label: upper, time: timestamp))
        recentKeys.removeAll { (timestamp - $0.time) > 0.75 }

        // 1. Consistent 2-key combinations (back-to-back or pressed together)
        if recentKeys.count >= 2 {
            let prev = recentKeys[recentKeys.count - 2].label
            let curr = recentKeys[recentKeys.count - 1].label
            if let comboEffect = Self.namedCombo(prev: prev, curr: curr) {
                lastSpecialEffectTime = timestamp
                return comboEffect
            }
        }

        // 2. Consistent anchor keys — Space ALWAYS brings a Car, Return ALWAYS brings a Sheep
        if keyCode == 49 { // Spacebar -> always Car
            if (timestamp - lastSpecialEffectTime) >= specialCooldown {
                lastSpecialEffectTime = timestamp
                return .car
            }
            return .letterJump
        }

        if keyCode == 36 { // Return -> always Fluffy Sheep
            if (timestamp - lastSpecialEffectTime) >= specialCooldown {
                lastSpecialEffectTime = timestamp
                return .sheep
            }
            return .letterJump
        }

        // 3. Deterministic letter anchors (C = Car, S = Sheep, F = Fire Truck, etc.)
        if let direct = Self.anchorEffect(for: upper) {
            if (timestamp - lastSpecialEffectTime) >= specialCooldown {
                lastSpecialEffectTime = timestamp
                return direct
            }
            return .letterJump
        }

        // 4. Multi-key palm smashes on non-anchor keys gently produce a predictable
        //    left-side = Car / right-side = Sheep mapping (no random jackpot cycling!)
        if simultaneousKeys >= 2, (timestamp - lastSpecialEffectTime) >= specialCooldown {
            let info = KeyboardLayout.info(for: keyCode)
            lastSpecialEffectTime = timestamp
            return info.normX < 0.5 ? .car : .sheep
        }

        // 5. Default: gentle jumping letter character
        return .letterJump
    }

    private static func namedCombo(prev: String, curr: String) -> PlayEffectKind? {
        let pair = prev + curr
        switch pair {
        case "CA", "CR", "AC": return .car
        case "SH", "SP", "BA": return .sheepFlock
        case "FT", "FR": return .fireTruck
        case "BU", "BS": return .bus
        case "TR", "CH": return .train
        case "MO", "CO": return .cow
        case "QU", "DU": return .duck
        case "WO", "DO": return .dog
        case "ME", "KI": return .cat
        case "RI", "FG": return .frog
        case "RO", "LI": return .lion
        case "EL", "EP": return .elephant
        default: return nil
        }
    }

    private static func anchorEffect(for label: String) -> PlayEffectKind? {
        switch label {
        case "C": return .car
        case "S": return .sheep
        case "B": return .bus
        case "T": return .train
        case "F": return .fireTruck
        case "M": return .cow
        case "Q": return .duck
        case "D": return .dog
        case "K": return .cat
        case "G": return .frog
        case "L": return .lion
        case "E": return .elephant
        default: return nil
        }
    }
}
