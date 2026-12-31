import Foundation

public struct KeyModifierFlags: OptionSet, Codable, Hashable, Sendable {
    public let rawValue: Int

    public init(rawValue: Int) {
        self.rawValue = rawValue
    }

    public static let command = KeyModifierFlags(rawValue: 1 << 0)
    public static let option = KeyModifierFlags(rawValue: 1 << 1)
    public static let control = KeyModifierFlags(rawValue: 1 << 2)
    public static let shift = KeyModifierFlags(rawValue: 1 << 3)
    public static let function = KeyModifierFlags(rawValue: 1 << 4)
}

public enum PlayEffectKind: String, Codable, CaseIterable, Sendable {
    case letterJump
    case car
    case fireTruck
    case bus
    case train
    case sheep
    case sheepFlock
    case cow
    case duck
    case dog
    case cat
    case frog
    case lion
    case elephant
    case rainbowBurst

    public var isVehicle: Bool {
        switch self {
        case .car, .fireTruck, .bus, .train:
            return true
        default:
            return false
        }
    }

    public var isAnimal: Bool {
        switch self {
        case .sheep, .sheepFlock, .cow, .duck, .dog, .cat, .frog, .lion, .elephant:
            return true
        default:
            return false
        }
    }

    public var displayName: String {
        switch self {
        case .letterJump: return "Jumping Letter"
        case .car: return "Zoom Car"
        case .fireTruck: return "Fire Truck"
        case .bus: return "Happy Bus"
        case .train: return "Choo-Choo Train"
        case .sheep: return "Bouncy Sheep"
        case .sheepFlock: return "Sheep Flock"
        case .cow: return "Moo Cow"
        case .duck: return "Quack Duck"
        case .dog: return "Woof Puppy"
        case .cat: return "Meow Kitty"
        case .frog: return "Ribbit Frog"
        case .lion: return "Roar Lion"
        case .elephant: return "Toot Elephant"
        case .rainbowBurst: return "Rainbow Burst"
        }
    }

    public var soundTag: String {
        switch self {
        case .letterJump: return "Boing!"
        case .car: return "Vroom! Beep-Beep!"
        case .fireTruck: return "Wee-Ooo!"
        case .bus: return "Honk-Honk!"
        case .train: return "Choo-Choo!"
        case .sheep: return "Baaaa!"
        case .sheepFlock: return "Baa-Baa-Baaaa!"
        case .cow: return "Moooo!"
        case .duck: return "Quack-Quack!"
        case .dog: return "Woof-Woof!"
        case .cat: return "Meow!"
        case .frog: return "Ribbit!"
        case .lion: return "Roooar!"
        case .elephant: return "Pawooo!"
        case .rainbowBurst: return "Sparkle!"
        }
    }
}

public struct KeystrokeEvent: Codable, Identifiable, Equatable, Sendable {
    public let id: UUID
    public let timestamp: TimeInterval
    public let keyCode: UInt16
    public let character: String
    public let displayLabel: String
    public let modifiers: KeyModifierFlags
    public let simultaneousKeys: Int
    public let normX: Double
    public let normY: Double
    public let effect: PlayEffectKind

    public init(
        id: UUID = UUID(),
        timestamp: TimeInterval,
        keyCode: UInt16,
        character: String,
        displayLabel: String,
        modifiers: KeyModifierFlags = [],
        simultaneousKeys: Int = 1,
        normX: Double,
        normY: Double,
        effect: PlayEffectKind = .letterJump
    ) {
        self.id = id
        self.timestamp = timestamp
        self.keyCode = keyCode
        self.character = character
        self.displayLabel = displayLabel
        self.modifiers = modifiers
        self.simultaneousKeys = max(1, simultaneousKeys)
        self.normX = normX
        self.normY = normY
        self.effect = effect
    }
}

public struct TypingSession: Codable, Identifiable, Equatable, Sendable {
    public let id: UUID
    public var title: String
    public let startedAt: Date
    public var endedAt: Date
    public var events: [KeystrokeEvent]

    public init(
        id: UUID = UUID(),
        title: String,
        startedAt: Date,
        endedAt: Date,
        events: [KeystrokeEvent]
    ) {
        self.id = id
        self.title = title
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.events = events
    }

    public var duration: TimeInterval {
        let wall = endedAt.timeIntervalSince(startedAt)
        let lastEvent = events.last?.timestamp ?? 0
        return max(0, max(wall, lastEvent))
    }

    public var keystrokeCount: Int { events.count }

    public var uniqueKeysCount: Int {
        Set(events.map(\.keyCode)).count
    }

    public var maxChordSize: Int {
        events.map(\.simultaneousKeys).max() ?? 0
    }

    public var animalCount: Int {
        events.filter { $0.effect.isAnimal }.count
    }

    public var vehicleCount: Int {
        events.filter { $0.effect.isVehicle }.count
    }

    /// 0.0 = all left side of keyboard, 0.5 = balanced, 1.0 = all right side
    public var leftRightBalance: Double {
        guard !events.isEmpty else { return 0.5 }
        return events.map(\.normX).reduce(0, +) / Double(events.count)
    }

    /// Total normalized distance the toddler's hands traveled across the keyboard.
    public var handTravelDistance: Double {
        guard events.count > 1 else { return 0 }
        var total = 0.0
        for i in 1..<events.count {
            let dx = events[i].normX - events[i - 1].normX
            let dy = events[i].normY - events[i - 1].normY
            total += (dx * dx + dy * dy).squareRoot()
        }
        return total
    }

    public var formattedDuration: String {
        let totalSeconds = Int(duration.rounded())
        let minutes = totalSeconds / 60
        let seconds = totalSeconds % 60
        if minutes > 0 {
            return "\(minutes)m \(seconds)s"
        }
        return "\(seconds)s"
    }
}

public enum ArtStyle: String, CaseIterable, Identifiable, Codable, Sendable {
    case kineticRibbons
    case constellationWeb
    case watercolorBlooms
    case bauhausRhythm
    case topographicWaves

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .kineticRibbons: return "Kinetic Ribbons"
        case .constellationWeb: return "Constellation Web"
        case .watercolorBlooms: return "Watercolor Blooms"
        case .bauhausRhythm: return "Bauhaus Rhythm"
        case .topographicWaves: return "Topographic Waves"
        }
    }

    public var subtitle: String {
        switch self {
        case .kineticRibbons: return "Flowing calligraphic hand trails shaped by typing velocity"
        case .constellationWeb: return "Star-map network linking hand leaps and chord bursts"
        case .watercolorBlooms: return "Organic ink washes blooming where little fingers lingered"
        case .bauhausRhythm: return "Modernist geometry driven by left-right hand rhythm"
        case .topographicWaves: return "Contour terrain mapping keyboard hotspot peaks"
        }
    }
}

public enum ArtPalette: String, CaseIterable, Identifiable, Codable, Sendable {
    case sunsetCoral
    case oceanBreeze
    case midCentury
    case pastelDream
    case neonMidnight
    case earthTerracotta

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .sunsetCoral: return "Sunset Coral"
        case .oceanBreeze: return "Ocean Breeze"
        case .midCentury: return "Mid-Century"
        case .pastelDream: return "Pastel Dream"
        case .neonMidnight: return "Neon Midnight"
        case .earthTerracotta: return "Earth & Terracotta"
        }
    }
}
