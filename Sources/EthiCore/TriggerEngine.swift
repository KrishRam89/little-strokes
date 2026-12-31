import Foundation

/// Decides what fun character, vehicle, or animal sound triggers for each key press
/// or multi-key combination. Every key press ALSO spawns a jumping letter character!
public final class TriggerEngine: @unchecked Sendable {
    private var recentKeys: [(label: String, time: TimeInterval)] = []
    private var lastSpecialEffectTime: TimeInterval = -10.0
    private var chordCycleIndex: Int = 0

    /// Minimum spacing between loud animal/vehicle effects during rapid toddler mashing
    private let specialCooldown: TimeInterval

    private static let chordEffects: [PlayEffectKind] = [
        .car,
        .sheepFlock,
        .fireTruck,
        .cow,
        .duck,
        .bus,
        .sheep,
        .dog,
        .train,
        .cat,
        .frog,
        .lion,
        .elephant
    ]

    public init(specialCooldown: TimeInterval = 0.35) {
        self.specialCooldown = specialCooldown
    }

    public func reset() {
        recentKeys.removeAll()
        lastSpecialEffectTime = -10.0
        chordCycleIndex = 0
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

        // 1. Named 2-key combinations (either pressed simultaneously or typed back-to-back!)
        if recentKeys.count >= 2 {
            let prev = recentKeys[recentKeys.count - 2].label
            let curr = recentKeys[recentKeys.count - 1].label
            if let comboEffect = Self.namedCombo(prev: prev, curr: curr) {
                lastSpecialEffectTime = timestamp
                return comboEffect
            }
        }

        // 2. Toddler palm smash / simultaneous multi-key combination (2+ keys pressed together!)
        if simultaneousKeys >= 2 {
            if (timestamp - lastSpecialEffectTime) >= specialCooldown {
                lastSpecialEffectTime = timestamp
                let effect = Self.chordEffects[chordCycleIndex % Self.chordEffects.count]
                chordCycleIndex += 1
                return effect
            }
        }

        // 3. Modifier + key combo (e.g. Shift+S, Option+C, Cmd+anything) -> fun vehicle or animal!
        if !modifiers.isEmpty && upper.count == 1 {
            if (timestamp - lastSpecialEffectTime) >= specialCooldown {
                lastSpecialEffectTime = timestamp
                if let direct = Self.anchorEffect(for: upper) {
                    return direct
                }
                let effect = Self.chordEffects[(Int(keyCode) + chordCycleIndex) % Self.chordEffects.count]
                chordCycleIndex += 1
                return effect
            }
        }

        // 4. Spacebar / Enter -> guaranteed fun parade trigger (Cars, Sheep, or Rainbow!)
        if keyCode == 49 { // Space
            if (timestamp - lastSpecialEffectTime) >= specialCooldown {
                lastSpecialEffectTime = timestamp
                let spaceEffects: [PlayEffectKind] = [.car, .sheep, .rainbowBurst, .fireTruck, .sheepFlock, .bus]
                let effect = spaceEffects[chordCycleIndex % spaceEffects.count]
                chordCycleIndex += 1
                return effect
            }
        }

        // 5. Anchor letter shortcuts (so pressing C brings a Car, S brings a Sheep, etc.!)
        if let direct = Self.anchorEffect(for: upper), (timestamp - lastSpecialEffectTime) >= specialCooldown {
            lastSpecialEffectTime = timestamp
            return direct
        }

        // 6. Default: joyful jumping letter character!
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
