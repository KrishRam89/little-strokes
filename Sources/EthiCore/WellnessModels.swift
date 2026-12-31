import Foundation

/// Dreamy bedtime storybook backdrops inspired by calm classic picture books.
public enum StorybookTheme: String, CaseIterable, Identifiable, Codable, Sendable {
    case starryMeadow
    case sleepyClouds
    case moonlitForest
    case quietHarbor

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .starryMeadow: return "Starry Meadow"
        case .sleepyClouds: return "Sleepy Cloud Castle"
        case .moonlitForest: return "Cozy Moonlit Forest"
        case .quietHarbor: return "Quiet Harbor"
        }
    }

    public var subtitle: String {
        switch self {
        case .starryMeadow: return "Velvet twilight hills, glowing crescent moon & quiet lane"
        case .sleepyClouds: return "Soft lavender clouds, dangling paper moon & pastel turrets"
        case .moonlitForest: return "Warm indigo pines, drifting fireflies & mossy forest path"
        case .quietHarbor: return "Calm twilight sea, gentle lighthouse glow & seaside lane"
        }
    }
}

/// Controls sensory intensity based on early-childhood pacing research (Lillard & Peterson; AAP).
public enum SensoryProfile: String, CaseIterable, Identifiable, Codable, Sendable {
    case calmStorybook
    case gentlePlayful

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .calmStorybook: return "Calm Storybook (Recommended)"
        case .gentlePlayful: return "Gentle Playful"
        }
    }

    public var subtitle: String {
        switch self {
        case .calmStorybook: return "Matte storybook colors, slow motion, no confetti, max 5 letters"
        case .gentlePlayful: return "Slightly livelier hops, still predictable & clutter-capped"
        }
    }

    public var maxLettersOnScreen: Int {
        self == .calmStorybook ? 5 : 8
    }

    public var maxVehiclesOnScreen: Int {
        self == .calmStorybook ? 2 : 3
    }

    public var maxAnimalsOnScreen: Int {
        self == .calmStorybook ? 3 : 4
    }

    public var minVisualInterval: TimeInterval {
        self == .calmStorybook ? 0.30 : 0.16
    }

    public var minNoteInterval: TimeInterval {
        self == .calmStorybook ? 0.22 : 0.12
    }

    public var minSpecialSoundInterval: TimeInterval {
        self == .calmStorybook ? 1.25 : 0.70
    }

    public var motionSpeedScale: Double {
        self == .calmStorybook ? 0.62 : 0.82
    }
}

/// Organic 3-phase session arc designed for tantrum-free toddler transitions.
public enum SessionPhase: String, Equatable, Sendable {
    case storytime
    case windingDown
    case sleeping
}

public struct PlayWellnessSettings: Codable, Equatable, Sendable {
    public var storybookTheme: StorybookTheme
    public var sensoryProfile: SensoryProfile
    /// 0 disables the automatic timer; default is 5 minutes per short-session guidance.
    public var sessionDurationMinutes: Int
    public var windDownSeconds: Int
    public var bedtimeGuardEnabled: Bool
    /// 24-hour clock, default 19 (7:00 PM)
    public var bedtimeStartHour: Int
    /// 24-hour clock, default 7 (7:00 AM)
    public var bedtimeEndHour: Int
    /// Gentle acoustic ceiling (0.15...1.0)
    public var maxVolume: Float
    public var showCoPlayPrompts: Bool

    public init(
        storybookTheme: StorybookTheme = .starryMeadow,
        sensoryProfile: SensoryProfile = .calmStorybook,
        sessionDurationMinutes: Int = 5,
        windDownSeconds: Int = 60,
        bedtimeGuardEnabled: Bool = true,
        bedtimeStartHour: Int = 19,
        bedtimeEndHour: Int = 7,
        maxVolume: Float = 0.65,
        showCoPlayPrompts: Bool = true
    ) {
        self.storybookTheme = storybookTheme
        self.sensoryProfile = sensoryProfile
        self.sessionDurationMinutes = sessionDurationMinutes
        self.windDownSeconds = windDownSeconds
        self.bedtimeGuardEnabled = bedtimeGuardEnabled
        self.bedtimeStartHour = bedtimeStartHour
        self.bedtimeEndHour = bedtimeEndHour
        self.maxVolume = max(0.15, min(1.0, maxVolume))
        self.showCoPlayPrompts = showCoPlayPrompts
    }

    /// Returns true when the local hour falls inside the configured bedtime wind-down window.
    public func isWithinBedtimeHours(date: Date = Date(), calendar: Calendar = .current) -> Bool {
        guard bedtimeGuardEnabled else { return false }
        let hour = calendar.component(.hour, from: date)
        if bedtimeStartHour == bedtimeEndHour {
            return false
        }
        if bedtimeStartHour > bedtimeEndHour {
            // Overnight window (e.g., 19:00 -> 07:00)
            return hour >= bedtimeStartHour || hour < bedtimeEndHour
        } else {
            return hour >= bedtimeStartHour && hour < bedtimeEndHour
        }
    }

    /// Effective session duration in seconds (capped to 3 min during bedtime guard hours).
    public func effectiveSessionSeconds(at date: Date = Date(), calendar: Calendar = .current) -> TimeInterval? {
        if isWithinBedtimeHours(date: date, calendar: calendar) {
            if sessionDurationMinutes <= 0 {
                return 180.0
            }
            return TimeInterval(min(sessionDurationMinutes * 60, 180))
        }
        guard sessionDurationMinutes > 0 else { return nil }
        return TimeInterval(sessionDurationMinutes * 60)
    }
}

public struct SensoryAllowance: Equatable, Sendable {
    public let allowVisualSpawn: Bool
    public let allowNoteSound: Bool
    public let allowSpecialSound: Bool
    public let isLullabyOnly: Bool
}

public struct SessionPhaseSnapshot: Equatable, Sendable {
    public let phase: SessionPhase
    /// 0.0 during storytime, 0.0 -> 1.0 across wind-down, 1.0 while sleeping.
    public let windDownProgress: Double
    public let remainingSeconds: TimeInterval?
}

/// Manages session wind-down phases and anti-mash sensory pacing so frantic hammering
/// never escalates stimulation, while still letting the app record 100% of raw keystrokes.
public final class SessionPacer: @unchecked Sendable {
    public private(set) var totalDuration: TimeInterval?
    public private(set) var windDownDuration: TimeInterval
    private var manualWindDownStart: TimeInterval?
    private var manualWindDownDuration: TimeInterval = 30.0

    private var lastVisualTime: TimeInterval = -10.0
    private var lastNoteTime: TimeInterval = -10.0
    private var lastSpecialSoundTime: TimeInterval = -10.0
    private var lastLullabyTime: TimeInterval = -10.0

    public init(totalDuration: TimeInterval?, windDownDuration: TimeInterval = 60.0) {
        self.totalDuration = totalDuration
        self.windDownDuration = max(15.0, windDownDuration)
    }

    public func reset(totalDuration: TimeInterval?, windDownDuration: TimeInterval = 60.0) {
        self.totalDuration = totalDuration
        self.windDownDuration = max(15.0, windDownDuration)
        self.manualWindDownStart = nil
        self.lastVisualTime = -10.0
        self.lastNoteTime = -10.0
        self.lastSpecialSoundTime = -10.0
        self.lastLullabyTime = -10.0
    }

    /// Parent shortcut (⌃⌥⌘W) to smoothly begin a gentle 30-second twilight wind-down anytime.
    public func triggerManualWindDown(at elapsed: TimeInterval, duration: TimeInterval = 30.0) {
        guard manualWindDownStart == nil else { return }
        manualWindDownStart = elapsed
        manualWindDownDuration = max(10.0, duration)
    }

    public func snapshot(at elapsed: TimeInterval) -> SessionPhaseSnapshot {
        // Manual wind-down takes priority if triggered by parent
        if let start = manualWindDownStart {
            let dt = max(0, elapsed - start)
            if dt >= manualWindDownDuration {
                return SessionPhaseSnapshot(phase: .sleeping, windDownProgress: 1.0, remainingSeconds: 0)
            }
            let progress = min(1.0, dt / manualWindDownDuration)
            return SessionPhaseSnapshot(
                phase: .windingDown,
                windDownProgress: progress,
                remainingSeconds: max(0, manualWindDownDuration - dt)
            )
        }

        guard let total = totalDuration, total > 0 else {
            return SessionPhaseSnapshot(phase: .storytime, windDownProgress: 0.0, remainingSeconds: nil)
        }

        let remaining = max(0, total - elapsed)
        if remaining <= 0 {
            return SessionPhaseSnapshot(phase: .sleeping, windDownProgress: 1.0, remainingSeconds: 0)
        }

        let effectiveWindDown = min(windDownDuration, total * 0.35)
        if remaining <= effectiveWindDown {
            let progress = 1.0 - (remaining / max(1.0, effectiveWindDown))
            return SessionPhaseSnapshot(phase: .windingDown, windDownProgress: progress, remainingSeconds: remaining)
        }

        return SessionPhaseSnapshot(phase: .storytime, windDownProgress: 0.0, remainingSeconds: remaining)
    }

    /// Evaluates whether a keystroke should trigger visual/audio feedback under sensory pacing limits.
    public func evaluateSensoryOutput(
        at elapsed: TimeInterval,
        effect: PlayEffectKind,
        profile: SensoryProfile
    ) -> SensoryAllowance {
        let snap = snapshot(at: elapsed)

        // In sleeping ("All Done") phase, no new characters spawn — just an occasional hushed twinkle
        if snap.phase == .sleeping {
            let canLullaby = (elapsed - lastLullabyTime) >= 0.90
            if canLullaby { lastLullabyTime = elapsed }
            return SensoryAllowance(
                allowVisualSpawn: false,
                allowNoteSound: false,
                allowSpecialSound: false,
                isLullabyOnly: canLullaby
            )
        }

        // During wind-down, gently lengthen spacing so energy naturally decelerates
        let slowFactor = snap.phase == .windingDown ? (1.0 + snap.windDownProgress * 0.75) : 1.0
        let visualMin = profile.minVisualInterval * slowFactor
        let noteMin = profile.minNoteInterval * slowFactor
        let specialMin = profile.minSpecialSoundInterval * slowFactor

        let allowVisual = (elapsed - lastVisualTime) >= visualMin
        if allowVisual { lastVisualTime = elapsed }

        let allowNote = (elapsed - lastNoteTime) >= noteMin
        if allowNote { lastNoteTime = elapsed }

        let allowSpecial: Bool
        if effect != .letterJump && (elapsed - lastSpecialSoundTime) >= specialMin {
            allowSpecial = true
            lastSpecialSoundTime = elapsed
        } else {
            allowSpecial = false
        }

        return SensoryAllowance(
            allowVisualSpawn: allowVisual,
            allowNoteSound: allowNote,
            allowSpecialSound: allowSpecial,
            isLullabyOnly: false
        )
    }
}

/// Subtle Joint Media Engagement prompts for parents sitting beside their toddler (AAP co-viewing).
public enum CoPlayPromptEngine {
    public static func prompt(for effect: PlayEffectKind, phase: SessionPhase, label: String) -> String {
        switch phase {
        case .sleeping:
            return "Wave goodnight together: \"Bye-bye sheep! Bye-bye car! Time to play with real toys.\""
        case .windingDown:
            return "Gentle transition: \"Look, the stars are coming out — the sheep are getting sleepy!\""
        case .storytime:
            switch effect {
            case .car:
                return "Co-play: \"Look at the car rolling down the lane! What sound does a car make?\""
            case .sheep, .sheepFlock:
                return "Co-play: \"There's a fluffy sheep! Can you say Baaaa together?\""
            case .fireTruck:
                return "Co-play: \"A red fire truck! Can you point to its big wheels?\""
            case .bus:
                return "Co-play: \"Here comes the yellow bus! Who is riding on the bus?\""
            case .train:
                return "Co-play: \"Choo-choo train! Try moving your arms like train wheels together.\""
            case .cow:
                return "Co-play: \"That's a cow on the hill — Moooo! What color is the cow?\""
            case .duck:
                return "Co-play: \"Quack-quack! Little duck is hopping by.\""
            case .dog:
                return "Co-play: \"Friendly puppy says Woof! Do we know a dog like that?\""
            case .cat:
                return "Co-play: \"Soft kitty says Meow! Gently pet the air like petting a cat.\""
            case .frog:
                return "Co-play: \"Hop, hop, little green frog! Can we hop too?\""
            case .lion:
                return "Co-play: \"Sleepy lion says a gentle Roooar!\""
            case .elephant:
                return "Co-play: \"Big elephant with a long trunk!\""
            case .letterJump, .rainbowBurst:
                let clean = label.count == 1 ? label : "star"
                return "Co-play: \"You pressed \(clean)! Look how gently it hops on the meadow.\""
            }
        }
    }
}

public struct DailyPlaySummary: Equatable, Sendable {
    public let sessionCountToday: Int
    public let totalSecondsToday: TimeInterval

    public var formattedDurationToday: String {
        let mins = Int((totalSecondsToday / 60.0).rounded())
        if mins < 1 && totalSecondsToday > 0 {
            return "< 1 min"
        }
        return "\(mins) min"
    }

    public static func compute(
        from sessions: [TypingSession],
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> DailyPlaySummary {
        let todaySessions = sessions.filter { calendar.isDate($0.startedAt, inSameDayAs: now) }
        let total = todaySessions.reduce(0.0) { $0 + $1.duration }
        return DailyPlaySummary(sessionCountToday: todaySessions.count, totalSecondsToday: total)
    }
}
