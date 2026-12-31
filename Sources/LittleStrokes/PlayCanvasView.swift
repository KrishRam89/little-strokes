import SwiftUI
import LittleStrokesCore

// MARK: - Animated Storybook Entities

public struct JumpingLetterEntity: Identifiable {
    public let id = UUID()
    public let label: String
    public var x: CGFloat
    public var y: CGFloat
    public var vx: CGFloat
    public var vy: CGFloat
    public var rotation: Double
    public var angularVelocity: Double
    public var scale: CGFloat
    public var squashX: CGFloat = 1.0
    public var squashY: CGFloat = 1.0
    public let color: Color
    public let accentColor: Color
    public var age: Double = 0
    public let lifetime: Double = 5.2
    public let eyePhase: Double
}

public struct VehicleEntity: Identifiable {
    public let id = UUID()
    public let kind: PlayEffectKind
    public var x: CGFloat
    public let laneY: CGFloat
    public let direction: CGFloat
    public let speed: CGFloat
    public let bodyColor: Color
    public let accentColor: Color
    public var age: Double = 0
    public var wheelAngle: Double = 0
}

public struct AnimalEntity: Identifiable {
    public let id = UUID()
    public let kind: PlayEffectKind
    public var x: CGFloat
    public var baseY: CGFloat
    public let direction: CGFloat
    public let speed: CGFloat
    public let hopFrequency: Double
    public let hopHeight: CGFloat
    public let sizeScale: CGFloat
    public var age: Double = 0
    public let lifetime: Double
}

public struct StardustEntity: Identifiable {
    public let id = UUID()
    public var x: CGFloat
    public var y: CGFloat
    public var vx: CGFloat
    public var vy: CGFloat
    public let size: CGFloat
    public let color: Color
    public var age: Double = 0
    public let lifetime: Double
}

public struct SoundBubbleEntity: Identifiable {
    public let id = UUID()
    public let text: String
    public var x: CGFloat
    public var y: CGFloat
    public let color: Color
    public var age: Double = 0
    public let lifetime: Double = 1.75
}

// MARK: - Editorial Ligne-Claire Palette Constants

private enum EditorialStyle {
    /// Signature deep midnight-navy ink outline (#21244D) from modern editorial vector illustration
    static let ink = Color(red: 0.13, green: 0.14, blue: 0.30)
    static let cream = Color(red: 0.99, green: 0.97, blue: 0.92)
    static let blush = Color(red: 0.96, green: 0.56, blue: 0.62)
    static let scarfCoral = Color(red: 0.91, green: 0.34, blue: 0.45)
    static let wheelRimPink = Color(red: 0.86, green: 0.38, blue: 0.62)
    static let skyBlue = Color(red: 0.42, green: 0.77, blue: 0.93)
    static let warmGold = Color(red: 0.97, green: 0.78, blue: 0.38)
    static let softPeach = Color(red: 0.97, green: 0.69, blue: 0.52)
    static let sageMint = Color(red: 0.52, green: 0.78, blue: 0.66)
    static let dustyLavender = Color(red: 0.73, green: 0.60, blue: 0.85)
    static let seaBlue = Color(red: 0.24, green: 0.45, blue: 0.70)
    static let sandTop = Color(red: 0.95, green: 0.84, blue: 0.60)
    static let sandBottom = Color(red: 0.89, green: 0.75, blue: 0.51)
}

// MARK: - Calm 60fps Storybook World Controller (shared by Live Play & Replay)

@MainActor
public final class PlayWorldController: ObservableObject {
    @Published public var letters: [JumpingLetterEntity] = []
    @Published public var vehicles: [VehicleEntity] = []
    @Published public var animals: [AnimalEntity] = []
    @Published public var stardust: [StardustEntity] = []
    @Published public var bubbles: [SoundBubbleEntity] = []
    @Published public var worldTime: Double = 0
    @Published public var exitProgress: Int = 0

    // Dreamy bedtime story & child-wellness state
    @Published public var theme: StorybookTheme = .starryMeadow
    @Published public var sensoryProfile: SensoryProfile = .calmStorybook
    @Published public var phase: SessionPhase = .storytime
    @Published public var windDownProgress: Double = 0.0
    @Published public var remainingSeconds: TimeInterval? = nil
    @Published public var isNightAmberFilterActive: Bool = false
    @Published public var showCoPlayPrompts: Bool = true
    @Published public var coPlayPrompt: String = "Co-play: Sit together and name the letters, cars, and sheep as they appear."

    /// Crisp flat pastel-editorial vector palette paired with deep navy ink
    private let editorialPalette: [(fill: Color, accent: Color)] = [
        (EditorialStyle.skyBlue, EditorialStyle.scarfCoral),
        (EditorialStyle.warmGold, EditorialStyle.seaBlue),
        (EditorialStyle.blush, EditorialStyle.warmGold),
        (EditorialStyle.sageMint, EditorialStyle.scarfCoral),
        (EditorialStyle.dustyLavender, EditorialStyle.warmGold),
        (EditorialStyle.softPeach, EditorialStyle.skyBlue)
    ]

    private var lastTickDate: Date = Date()

    public init() {}

    public func configure(settings: PlayWellnessSettings, nightAmberActive: Bool) {
        self.theme = settings.storybookTheme
        self.sensoryProfile = settings.sensoryProfile
        self.showCoPlayPrompts = settings.showCoPlayPrompts
        self.isNightAmberFilterActive = nightAmberActive
    }

    public func reset() {
        letters.removeAll()
        vehicles.removeAll()
        animals.removeAll()
        stardust.removeAll()
        bubbles.removeAll()
        exitProgress = 0
        phase = .storytime
        windDownProgress = 0.0
        remainingSeconds = nil
        coPlayPrompt = "Co-play: Sit together and name the letters, cars, and sheep as they appear."
        lastTickDate = Date()
    }

    public func updatePhase(_ snapshot: SessionPhaseSnapshot) {
        let changedPhase = self.phase != snapshot.phase
        self.phase = snapshot.phase
        self.windDownProgress = snapshot.windDownProgress
        self.remainingSeconds = snapshot.remainingSeconds

        if changedPhase && (snapshot.phase == .windingDown || snapshot.phase == .sleeping) {
            coPlayPrompt = CoPlayPromptEngine.prompt(for: .sheep, phase: snapshot.phase, label: "")
        }
    }

    public func spawnSleepyTwinkle(normX: Double) {
        let x = CGFloat(max(0.10, min(0.90, normX)))
        let y = CGFloat.random(in: 0.18...0.45)
        stardust.append(StardustEntity(
            x: x, y: y, vx: 0, vy: -0.016,
            size: 11,
            color: EditorialStyle.cream,
            lifetime: 1.9
        ))
        if stardust.count > 18 {
            stardust.removeFirst(stardust.count - 18)
        }
    }

    public func spawnEvent(_ event: KeystrokeEvent) {
        guard phase != .sleeping else {
            spawnSleepyTwinkle(normX: event.normX)
            return
        }

        let pair = editorialPalette[Int(event.keyCode) % editorialPalette.count]
        let spawnX = CGFloat(max(0.09, min(0.91, event.normX)))
        let spawnY: CGFloat = 0.76

        let driftDir: CGFloat = (event.normX < 0.5) ? 0.042 : -0.042
        let jumpStrength: CGFloat = sensoryProfile == .calmStorybook ? -0.58 : -0.72

        let letter = JumpingLetterEntity(
            label: event.displayLabel == "SPACE" ? "★" : event.displayLabel,
            x: spawnX,
            y: spawnY,
            vx: driftDir,
            vy: jumpStrength,
            rotation: Double((Int(event.keyCode) % 9) - 4) * 1.5,
            angularVelocity: Double((Int(event.keyCode) % 5) - 2) * 4.5,
            scale: 1.0,
            squashX: 0.88,
            squashY: 1.14,
            color: pair.fill,
            accentColor: pair.accent,
            eyePhase: Double(event.keyCode % 7)
        )
        letters.append(letter)
        if letters.count > sensoryProfile.maxLettersOnScreen {
            letters.removeFirst(letters.count - sensoryProfile.maxLettersOnScreen)
        }

        spawnFourPointSparkles(atX: spawnX, y: spawnY - 0.05, count: sensoryProfile == .calmStorybook ? 3 : 5)

        coPlayPrompt = CoPlayPromptEngine.prompt(for: event.effect, phase: phase, label: event.displayLabel)

        switch event.effect {
        case .letterJump, .rainbowBurst:
            break
        case .car, .fireTruck, .bus, .train:
            spawnVehicle(kind: event.effect)
            addBubble(event.effect.soundTag, x: spawnX, y: 0.54, color: pair.accent)
        case .sheep:
            spawnAnimal(kind: .sheep, sizeScale: 1.05, startXOffset: 0)
            addBubble("Baaaa!", x: spawnX, y: 0.45, color: EditorialStyle.scarfCoral)
        case .sheepFlock:
            spawnAnimal(kind: .sheep, sizeScale: 1.10, startXOffset: -0.04)
            spawnAnimal(kind: .sheep, sizeScale: 0.80, startXOffset: -0.15)
            addBubble("Baa-Baaaa!", x: 0.5, y: 0.42, color: EditorialStyle.scarfCoral)
        case .cow, .duck, .dog, .cat, .frog, .lion, .elephant:
            spawnAnimal(kind: event.effect, sizeScale: 1.02, startXOffset: 0)
            addBubble(event.effect.soundTag, x: spawnX, y: 0.45, color: pair.accent)
        }
    }

    public func spawnPointerSparkle(normX: CGFloat, normY: CGFloat) {
        guard stardust.count < 20 else { return }
        stardust.append(StardustEntity(
            x: normX, y: normY,
            vx: CGFloat.random(in: -0.014...0.014),
            vy: -0.022,
            size: 8,
            color: EditorialStyle.cream,
            lifetime: 1.25
        ))
    }

    private func addBubble(_ text: String, x: CGFloat, y: CGFloat, color: Color) {
        bubbles.append(SoundBubbleEntity(text: text, x: x, y: y, color: color))
        if bubbles.count > 3 {
            bubbles.removeFirst(bubbles.count - 3)
        }
    }

    private func spawnVehicle(kind: PlayEffectKind) {
        let body: Color
        let accent: Color
        switch kind {
        case .fireTruck:
            body = Color(red: 0.90, green: 0.35, blue: 0.42)
            accent = EditorialStyle.warmGold
        case .bus:
            body = EditorialStyle.warmGold
            accent = EditorialStyle.skyBlue
        case .train:
            body = EditorialStyle.seaBlue
            accent = EditorialStyle.scarfCoral
        default:
            body = EditorialStyle.skyBlue
            accent = EditorialStyle.scarfCoral
        }

        let baseSpeed: CGFloat = kind == .car ? 0.19 : 0.16
        vehicles.append(VehicleEntity(
            kind: kind,
            x: -0.14,
            laneY: 0.85,
            direction: 1.0,
            speed: baseSpeed * CGFloat(sensoryProfile.motionSpeedScale),
            bodyColor: body,
            accentColor: accent
        ))
        if vehicles.count > sensoryProfile.maxVehiclesOnScreen {
            vehicles.removeFirst(vehicles.count - sensoryProfile.maxVehiclesOnScreen)
        }
    }

    private func spawnAnimal(kind: PlayEffectKind, sizeScale: CGFloat, startXOffset: CGFloat) {
        let baseY: CGFloat = kind == .sheep ? 0.72 : 0.69
        let baseSpeed: CGFloat = kind == .sheep ? 0.12 : 0.13
        animals.append(AnimalEntity(
            kind: kind,
            x: -0.08 + startXOffset,
            baseY: baseY,
            direction: 1.0,
            speed: baseSpeed * CGFloat(sensoryProfile.motionSpeedScale),
            hopFrequency: kind == .frog ? 3.2 : 2.2,
            hopHeight: kind == .frog ? 0.062 : 0.036,
            sizeScale: sizeScale,
            lifetime: 10.5
        ))
        if animals.count > sensoryProfile.maxAnimalsOnScreen {
            animals.removeFirst(animals.count - sensoryProfile.maxAnimalsOnScreen)
        }
    }

    private func spawnFourPointSparkles(atX x: CGFloat, y: CGFloat, count: Int) {
        for i in 0..<count {
            let angle = (Double(i) / Double(max(1, count))) * .pi + .pi
            let speed: CGFloat = 0.042
            stardust.append(StardustEntity(
                x: x, y: y,
                vx: cos(angle) * speed,
                vy: sin(angle) * speed - 0.025,
                size: CGFloat(7 + (i % 3) * 3),
                color: EditorialStyle.cream,
                lifetime: 1.35
            ))
        }
        if stardust.count > 24 {
            stardust.removeFirst(stardust.count - 24)
        }
    }

    public func tick(now: Date) {
        let rawDt = now.timeIntervalSince(lastTickDate)
        lastTickDate = now
        let dt = min(0.05, max(0.001, rawDt))
        worldTime += dt

        let windDownSlow = phase == .windingDown ? (1.0 - windDownProgress * 0.45) : (phase == .sleeping ? 0.35 : 1.0)
        let pace = CGFloat(sensoryProfile.motionSpeedScale * windDownSlow)
        let fdt = CGFloat(dt) * pace

        let gravity: CGFloat = 1.12
        let floorY: CGFloat = 0.76
        for i in letters.indices {
            letters[i].age += dt
            letters[i].vy += gravity * fdt
            letters[i].x += letters[i].vx * fdt
            letters[i].y += letters[i].vy * fdt
            letters[i].rotation += letters[i].angularVelocity * Double(fdt) * 0.5

            letters[i].squashX += (1.0 - letters[i].squashX) * min(1.0, CGFloat(dt) * 8.0)
            letters[i].squashY += (1.0 - letters[i].squashY) * min(1.0, CGFloat(dt) * 8.0)

            if letters[i].x < 0.08 {
                letters[i].x = 0.08
                letters[i].vx = abs(letters[i].vx) * 0.7
            } else if letters[i].x > 0.92 {
                letters[i].x = 0.92
                letters[i].vx = -abs(letters[i].vx) * 0.7
            }

            if letters[i].y > floorY {
                letters[i].y = floorY
                if abs(letters[i].vy) > 0.16 {
                    letters[i].vy = -abs(letters[i].vy) * 0.54
                    letters[i].vx *= 0.80
                    letters[i].angularVelocity *= 0.60
                    letters[i].squashX = 1.15
                    letters[i].squashY = 0.86
                } else {
                    letters[i].vy = 0
                    letters[i].vx *= 0.90
                    letters[i].rotation *= 0.92
                }
            }
        }
        letters.removeAll { $0.age >= $0.lifetime }

        for i in vehicles.indices {
            vehicles[i].age += dt
            let vehicleMove = phase == .sleeping ? CGFloat(0) : vehicles[i].speed * CGFloat(dt) * CGFloat(windDownSlow)
            vehicles[i].x += vehicles[i].direction * vehicleMove
            vehicles[i].wheelAngle += Double(vehicleMove) * 26.0
        }
        vehicles.removeAll { $0.x < -0.35 || $0.x > 1.35 || $0.age > 16.0 }

        for i in animals.indices {
            animals[i].age += dt
            if phase != .sleeping {
                animals[i].x += animals[i].direction * animals[i].speed * CGFloat(dt) * CGFloat(windDownSlow)
            }
        }
        animals.removeAll { $0.x < -0.30 || $0.x > 1.30 || $0.age >= $0.lifetime }

        for i in stardust.indices {
            stardust[i].age += dt
            stardust[i].x += stardust[i].vx * CGFloat(dt)
            stardust[i].y += stardust[i].vy * CGFloat(dt)
        }
        stardust.removeAll { $0.age >= $0.lifetime }

        for i in bubbles.indices {
            bubbles[i].age += dt
            bubbles[i].y -= 0.032 * CGFloat(dt)
        }
        bubbles.removeAll { $0.age >= $0.lifetime }
    }
}

// MARK: - Editorial Ligne-Claire Storybook Play Canvas View

public struct PlayCanvasView: View {
    @ObservedObject public var world: PlayWorldController
    public var showParentHint: Bool = true
    public var isFullLockActive: Bool = true

    public init(world: PlayWorldController, showParentHint: Bool = true, isFullLockActive: Bool = true) {
        self.world = world
        self.showParentHint = showParentHint
        self.isFullLockActive = isFullLockActive
    }

    public var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 60.0)) { timeline in
            GeometryReader { geo in
                ZStack {
                    Canvas { ctx, size in
                        drawEditorialBackdrop(ctx: &ctx, size: size, theme: world.theme, time: world.worldTime, windDown: world.windDownProgress)

                        for animal in world.animals {
                            drawEditorialAnimal(ctx: &ctx, size: size, animal: animal, isSleepy: world.phase != .storytime)
                        }

                        for letter in world.letters {
                            drawEditorialLetter(ctx: &ctx, size: size, letter: letter)
                        }

                        for vehicle in world.vehicles {
                            drawEditorialVehicle(ctx: &ctx, size: size, vehicle: vehicle, headlightsOff: world.phase == .sleeping)
                        }

                        if world.phase == .sleeping {
                            drawGoodnightSleepingScene(ctx: &ctx, size: size, time: world.worldTime)
                        }

                        for mote in world.stardust {
                            drawFourPointSparkle(ctx: &ctx, size: size, mote: mote)
                        }

                        for bubble in world.bubbles {
                            drawEditorialBubble(ctx: &ctx, size: size, bubble: bubble)
                        }
                    }
                    .onChange(of: timeline.date) { _, newDate in
                        world.tick(now: newDate)
                    }
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { value in
                                guard geo.size.width > 0, geo.size.height > 0 else { return }
                                world.spawnPointerSparkle(
                                    normX: value.location.x / geo.size.width,
                                    normY: value.location.y / geo.size.height
                                )
                            }
                    )

                    if world.isNightAmberFilterActive {
                        Color(red: 1.0, green: 0.62, blue: 0.22)
                            .opacity(0.14)
                            .blendMode(.multiply)
                            .allowsHitTesting(false)
                    }

                    if world.windDownProgress > 0.01 {
                        Color(red: 0.11, green: 0.10, blue: 0.24)
                            .opacity(world.windDownProgress * 0.28)
                            .allowsHitTesting(false)
                    }

                    if world.phase == .sleeping {
                        VStack(spacing: 10) {
                            Text("Goodnight, sheep. Goodnight, car.")
                                .font(.system(size: 36, weight: .bold, design: .rounded))
                                .foregroundColor(EditorialStyle.cream)
                                .shadow(color: EditorialStyle.ink.opacity(0.45), radius: 6, y: 2)
                            Text("All done for now — see you next storytime!")
                                .font(.system(size: 19, weight: .medium, design: .rounded))
                                .foregroundColor(EditorialStyle.cream.opacity(0.92))
                        }
                        .offset(y: -90)
                        .allowsHitTesting(false)
                    } else if world.letters.isEmpty && world.vehicles.isEmpty && world.animals.isEmpty && showParentHint {
                        VStack(spacing: 8) {
                            Text("Once upon a key...")
                                .font(.system(size: 36, weight: .bold, design: .rounded))
                                .foregroundColor(EditorialStyle.ink.opacity(0.86))
                            Text("Tap any key gently to meet hopping letters, a breezy car, and a fluffy sheep")
                                .font(.system(size: 17, weight: .medium, design: .rounded))
                                .foregroundColor(EditorialStyle.ink.opacity(0.68))
                        }
                        .offset(y: -65)
                        .allowsHitTesting(false)
                    }

                    if showParentHint {
                        VStack {
                            HStack(alignment: .top, spacing: 12) {
                                if world.showCoPlayPrompts {
                                    HStack(spacing: 7) {
                                        Image(systemName: "bubble.left.and.bubble.right.fill")
                                            .font(.system(size: 10))
                                            .foregroundColor(EditorialStyle.ink.opacity(0.75))
                                        Text(world.coPlayPrompt)
                                            .font(.system(size: 11, weight: .medium, design: .rounded))
                                            .foregroundColor(EditorialStyle.ink.opacity(0.88))
                                            .lineLimit(2)
                                    }
                                    .padding(.horizontal, 13)
                                    .padding(.vertical, 7)
                                    .tahoeGlassPill(clear: true)
                                }

                                Spacer()

                                HStack(spacing: 8) {
                                    Circle()
                                        .fill(isFullLockActive ? Color.green.opacity(0.9) : Color.orange)
                                        .frame(width: 7, height: 7)

                                    if let remaining = world.remainingSeconds {
                                        Text(formatRemaining(remaining))
                                            .font(.system(size: 11, weight: .semibold, design: .monospaced))
                                            .foregroundColor(EditorialStyle.ink.opacity(0.90))
                                        Text("·")
                                            .foregroundColor(EditorialStyle.ink.opacity(0.4))
                                    }

                                    Text("exit · ⌃⌥⌘Q · ⌃⌥⌘W sleep")
                                        .font(.system(size: 11, weight: .medium, design: .rounded))
                                        .foregroundColor(EditorialStyle.ink.opacity(0.85))

                                    if world.exitProgress > 0 {
                                        HStack(spacing: 3) {
                                            ForEach(0..<4, id: \.self) { idx in
                                                Circle()
                                                    .fill(idx < world.exitProgress ? EditorialStyle.ink : EditorialStyle.ink.opacity(0.25))
                                                    .frame(width: 5, height: 5)
                                            }
                                        }
                                    }
                                }
                                .padding(.horizontal, 13)
                                .padding(.vertical, 7)
                                .tahoeGlassPill(clear: true)
                            }
                            .padding(14)
                            Spacer()
                        }
                        .allowsHitTesting(false)
                    }
                }
            }
        }
    }

    private func formatRemaining(_ seconds: TimeInterval) -> String {
        let s = max(0, Int(seconds.rounded()))
        return String(format: "%d:%02d", s / 60, s % 60)
    }

    // MARK: - 4 Editorial Ligne-Claire Bedtime Story Backdrops

    private func drawEditorialBackdrop(
        ctx: inout GraphicsContext,
        size: CGSize,
        theme: StorybookTheme,
        time: Double,
        windDown: Double
    ) {
        switch theme {
        case .starryMeadow:
            drawStarryMeadowEditorial(ctx: &ctx, size: size, time: time, windDown: windDown)
        case .sleepyClouds:
            drawSleepyCloudsEditorial(ctx: &ctx, size: size, time: time, windDown: windDown)
        case .moonlitForest:
            drawMoonlitForestEditorial(ctx: &ctx, size: size, time: time, windDown: windDown)
        case .quietHarbor:
            drawQuietHarborEditorial(ctx: &ctx, size: size, time: time, windDown: windDown)
        }
    }

    /// Signature Sunset Boardwalk / Quiet Harbor — coral-pink to peach-gold sky, giant horizon sun,
    /// deep cobalt water with reflection column, breeze lines, 4-pt stars, birds, and striped sandy lane!
    private func drawQuietHarborEditorial(ctx: inout GraphicsContext, size: CGSize, time: Double, windDown: Double) {
        let horizonY = size.height * 0.64
        let sky = Gradient(colors: [
            Color(red: 0.94, green: 0.63, blue: 0.67), // Warm rose coral
            Color(red: 0.97, green: 0.76, blue: 0.58), // Soft apricot peach
            Color(red: 0.99, green: 0.90, blue: 0.64)  // Buttercream gold
        ])
        ctx.fill(Path(CGRect(x: 0, y: 0, width: size.width, height: horizonY + 2)),
                 with: .linearGradient(sky, startPoint: .zero, endPoint: CGPoint(x: 0, y: horizonY)))

        // Giant luminous golden sunset disc resting gently on the horizon
        let sunR = min(size.width, size.height) * 0.24
        let sunCenter = CGPoint(x: size.width * 0.52, y: horizonY - sunR * 0.10 + CGFloat(windDown) * sunR * 0.28)
        let sunGrad = Gradient(colors: [
            Color(red: 0.99, green: 0.88, blue: 0.44),
            Color(red: 0.94, green: 0.65, blue: 0.30)
        ])
        ctx.fill(
            Path(ellipseIn: CGRect(x: sunCenter.x - sunR, y: sunCenter.y - sunR, width: sunR * 2, height: sunR * 2)),
            with: .linearGradient(sunGrad, startPoint: CGPoint(x: sunCenter.x, y: sunCenter.y - sunR), endPoint: CGPoint(x: sunCenter.x, y: sunCenter.y + sunR))
        )

        drawEditorialSkyDetails(ctx: &ctx, size: size, time: time, windDown: windDown)

        // Deep cobalt sea band with crisp navy horizon line
        let seaHeight = size.height * 0.18
        let seaGrad = Gradient(colors: [
            Color(red: 0.25, green: 0.46, blue: 0.72),
            Color(red: 0.20, green: 0.39, blue: 0.65)
        ])
        ctx.fill(Path(CGRect(x: 0, y: horizonY, width: size.width, height: seaHeight)),
                 with: .linearGradient(seaGrad, startPoint: CGPoint(x: 0, y: horizonY), endPoint: CGPoint(x: 0, y: horizonY + seaHeight)))

        // Soft warm reflection cone under the horizon sun
        var shimmer = Path()
        shimmer.move(to: CGPoint(x: sunCenter.x - sunR * 0.32, y: horizonY))
        shimmer.addLine(to: CGPoint(x: sunCenter.x + sunR * 0.32, y: horizonY))
        shimmer.addLine(to: CGPoint(x: sunCenter.x + sunR * 0.56, y: horizonY + seaHeight))
        shimmer.addLine(to: CGPoint(x: sunCenter.x - sunR * 0.56, y: horizonY + seaHeight))
        shimmer.closeSubpath()
        ctx.fill(shimmer, with: .color(Color(red: 0.96, green: 0.80, blue: 0.44).opacity(0.26)))

        // Delicate pale-blue horizontal wave lines
        for (wx, wy, ww) in [(0.12, 0.74, 0.11), (0.82, 0.73, 0.12), (0.34, 0.78, 0.08)] as [(CGFloat, CGFloat, CGFloat)] {
            var wave = Path()
            let x0 = wx * size.width + CGFloat(sin(time * 0.6 + Double(wx) * 10)) * 6
            let y0 = wy * size.height
            wave.move(to: CGPoint(x: x0, y: y0))
            wave.addQuadCurve(to: CGPoint(x: x0 + ww * size.width * 0.5, y: y0), control: CGPoint(x: x0 + ww * size.width * 0.25, y: y0 - 5))
            wave.addQuadCurve(to: CGPoint(x: x0 + ww * size.width, y: y0), control: CGPoint(x: x0 + ww * size.width * 0.75, y: y0 + 5))
            ctx.stroke(wave, with: .color(Color(red: 0.64, green: 0.82, blue: 0.95).opacity(0.65)), style: StrokeStyle(lineWidth: 2, lineCap: .round))
        }

        // Crisp navy-inked storybook lighthouse on the far right pier
        drawEditorialLighthouse(ctx: &ctx, base: CGPoint(x: size.width * 0.88, y: horizonY + seaHeight * 0.12), unit: min(size.width, size.height) * 0.08)

        // Crisp navy horizon & shoreline rules
        drawInkRule(ctx: &ctx, y: horizonY, width: size.width, lineWidth: 2.2)

        // Warm sandy boardwalk lane (echoing the exact striped boardwalk in the reference!)
        drawSandyBoardwalk(ctx: &ctx, topY: horizonY + seaHeight, size: size)
    }

    /// Dreamy Starry Meadow — pastel rose-lavender-peach twilight, giant golden moon behind
    /// crisp navy-outlined rolling sage hills, cozy cottage, 4-point stars, and sandy country lane!
    private func drawStarryMeadowEditorial(ctx: inout GraphicsContext, size: CGSize, time: Double, windDown: Double) {
        let sky = Gradient(colors: [
            Color(red: 0.76, green: 0.64, blue: 0.82), // Soft storybook lavender
            Color(red: 0.95, green: 0.72, blue: 0.74), // Warm pastel rose
            Color(red: 0.99, green: 0.88, blue: 0.68)  // Creamy apricot gold
        ])
        ctx.fill(Path(CGRect(origin: .zero, size: size)),
                 with: .linearGradient(sky, startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height * 0.74)))

        // Giant luminous cream-gold bedtime moon resting softly behind the meadow hills
        let moonR = min(size.width, size.height) * 0.21
        let moonC = CGPoint(x: size.width * 0.50, y: size.height * (0.58 + CGFloat(windDown) * 0.07))
        let moonGrad = Gradient(colors: [
            Color(red: 1.00, green: 0.95, blue: 0.72),
            Color(red: 0.98, green: 0.81, blue: 0.50)
        ])
        ctx.fill(Path(ellipseIn: CGRect(x: moonC.x - moonR, y: moonC.y - moonR, width: moonR * 2, height: moonR * 2)),
                 with: .linearGradient(moonGrad, startPoint: CGPoint(x: moonC.x, y: moonC.y - moonR), endPoint: CGPoint(x: moonC.x, y: moonC.y + moonR)))

        drawEditorialSkyDetails(ctx: &ctx, size: size, time: time, windDown: windDown)

        // Back rolling sage-teal hill with crisp navy ink outline
        var backHill = Path()
        backHill.move(to: CGPoint(x: -4, y: size.height * 0.68))
        backHill.addQuadCurve(to: CGPoint(x: size.width * 0.56, y: size.height * 0.66),
                              control: CGPoint(x: size.width * 0.26, y: size.height * 0.56))
        backHill.addQuadCurve(to: CGPoint(x: size.width + 4, y: size.height * 0.69),
                              control: CGPoint(x: size.width * 0.82, y: size.height * 0.57))
        backHill.addLine(to: CGPoint(x: size.width + 4, y: size.height))
        backHill.addLine(to: CGPoint(x: -4, y: size.height))
        backHill.closeSubpath()
        ctx.fill(backHill, with: .color(Color(red: 0.48, green: 0.74, blue: 0.64)))
        ctx.stroke(backHill, with: .color(EditorialStyle.ink), style: StrokeStyle(lineWidth: 2.8, lineJoin: .round))

        // Cute navy-inked storybook cottage with coral roof & golden window
        drawEditorialCottage(ctx: &ctx, base: CGPoint(x: size.width * 0.80, y: size.height * 0.645), unit: min(size.width, size.height) * 0.068)

        // Front gentle mint meadow with crisp navy outline
        var frontHill = Path()
        frontHill.move(to: CGPoint(x: -4, y: size.height * 0.74))
        frontHill.addQuadCurve(to: CGPoint(x: size.width + 4, y: size.height * 0.73),
                               control: CGPoint(x: size.width * 0.46, y: size.height * 0.67))
        frontHill.addLine(to: CGPoint(x: size.width + 4, y: size.height))
        frontHill.addLine(to: CGPoint(x: -4, y: size.height))
        frontHill.closeSubpath()
        ctx.fill(frontHill, with: .color(Color(red: 0.56, green: 0.81, blue: 0.66)))
        ctx.stroke(frontHill, with: .color(EditorialStyle.ink), style: StrokeStyle(lineWidth: 2.8, lineJoin: .round))

        drawSandyBoardwalk(ctx: &ctx, topY: size.height * 0.815, size: size)
    }

    /// Dreamy Sleepy Cloud Castle — blush-lavender pastel sunset, dangling gold moon,
    /// navy-outlined pastel fairytale spires resting on crisp puffy cloud banks!
    private func drawSleepyCloudsEditorial(ctx: inout GraphicsContext, size: CGSize, time: Double, windDown: Double) {
        let sky = Gradient(colors: [
            Color(red: 0.66, green: 0.56, blue: 0.82),
            Color(red: 0.94, green: 0.67, blue: 0.74),
            Color(red: 0.99, green: 0.87, blue: 0.74)
        ])
        ctx.fill(Path(CGRect(origin: .zero, size: size)),
                 with: .linearGradient(sky, startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height * 0.80)))

        // Dangling paper moon with navy ink contour
        let mx = size.width * 0.19
        let my = size.height * 0.21 + CGFloat(sin(time * 0.7)) * 4.0
        var thread = Path()
        thread.move(to: CGPoint(x: mx, y: 0))
        thread.addLine(to: CGPoint(x: mx, y: my - 24))
        ctx.stroke(thread, with: .color(EditorialStyle.ink.opacity(0.45)), lineWidth: 1.8)

        let mr = min(size.width, size.height) * 0.062
        let moonCircle = Path(ellipseIn: CGRect(x: mx - mr, y: my - mr, width: mr * 2, height: mr * 2))
        ctx.fill(moonCircle, with: .color(EditorialStyle.warmGold))
        ctx.stroke(moonCircle, with: .color(EditorialStyle.ink), lineWidth: 2.8)

        drawEditorialSkyDetails(ctx: &ctx, size: size, time: time, windDown: windDown)

        // Crisp navy-inked pastel castle turrets on the right cloud bank
        let cx = size.width * 0.78
        let cy = size.height * 0.70
        let u = min(size.width, size.height) * 0.09
        for (dx, hScale, roofCol) in [
            (-0.72, 0.82, EditorialStyle.skyBlue),
            (0.0, 1.15, EditorialStyle.scarfCoral),
            (0.72, 0.85, EditorialStyle.skyBlue)
        ] as [(CGFloat, CGFloat, Color)] {
            let tx = cx + dx * u
            let tw = u * 0.48
            let th = u * hScale
            let tower = Path(roundedRect: CGRect(x: tx - tw * 0.5, y: cy - th, width: tw, height: th), cornerRadius: 4)
            ctx.fill(tower, with: .color(EditorialStyle.cream))
            ctx.stroke(tower, with: .color(EditorialStyle.ink), lineWidth: 2.6)

            var spire = Path()
            spire.move(to: CGPoint(x: tx - tw * 0.64, y: cy - th + 2))
            spire.addLine(to: CGPoint(x: tx, y: cy - th - u * 0.46))
            spire.addLine(to: CGPoint(x: tx + tw * 0.64, y: cy - th + 2))
            spire.closeSubpath()
            ctx.fill(spire, with: .color(roofCol))
            ctx.stroke(spire, with: .color(EditorialStyle.ink), style: StrokeStyle(lineWidth: 2.6, lineJoin: .round))

            let win = Path(roundedRect: CGRect(x: tx - tw * 0.14, y: cy - th * 0.60, width: tw * 0.28, height: tw * 0.36), cornerRadius: tw * 0.14)
            ctx.fill(win, with: .color(EditorialStyle.warmGold))
            ctx.stroke(win, with: .color(EditorialStyle.ink), lineWidth: 2.0)
        }

        // Crisp editorial cloud bank meadow
        var cloudBank = Path()
        cloudBank.move(to: CGPoint(x: -4, y: size.height * 0.72))
        let bumps = 7
        for i in 0..<bumps {
            let x1 = CGFloat(i) / CGFloat(bumps) * size.width
            let x2 = CGFloat(i + 1) / CGFloat(bumps) * size.width
            let peakY = size.height * (i % 2 == 0 ? 0.64 : 0.67)
            cloudBank.addQuadCurve(to: CGPoint(x: x2, y: size.height * 0.72), control: CGPoint(x: (x1 + x2) * 0.5, y: peakY))
        }
        cloudBank.addLine(to: CGPoint(x: size.width + 4, y: size.height))
        cloudBank.addLine(to: CGPoint(x: -4, y: size.height))
        cloudBank.closeSubpath()
        ctx.fill(cloudBank, with: .color(Color(red: 0.96, green: 0.93, blue: 0.97)))
        ctx.stroke(cloudBank, with: .color(EditorialStyle.ink), style: StrokeStyle(lineWidth: 2.8, lineJoin: .round))

        drawSandyBoardwalk(ctx: &ctx, topY: size.height * 0.815, size: size)
    }

    /// Dreamy Moonlit Forest — soft teal-indigo to peach twilight sky, giant cream moon,
    /// crisp navy-inked storybook evergreens, 4-point golden firefly stars & warm wooden trail!
    private func drawMoonlitForestEditorial(ctx: inout GraphicsContext, size: CGSize, time: Double, windDown: Double) {
        let sky = Gradient(colors: [
            Color(red: 0.25, green: 0.42, blue: 0.58),
            Color(red: 0.58, green: 0.66, blue: 0.76),
            Color(red: 0.96, green: 0.84, blue: 0.70)
        ])
        ctx.fill(Path(CGRect(origin: .zero, size: size)),
                 with: .linearGradient(sky, startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height * 0.75)))

        let moonR = min(size.width, size.height) * 0.20
        let moonC = CGPoint(x: size.width * 0.50, y: size.height * (0.56 + CGFloat(windDown) * 0.06))
        ctx.fill(Path(ellipseIn: CGRect(x: moonC.x - moonR, y: moonC.y - moonR, width: moonR * 2, height: moonR * 2)),
                 with: .color(Color(red: 1.00, green: 0.95, blue: 0.78)))

        drawEditorialSkyDetails(ctx: &ctx, size: size, time: time, windDown: windDown)

        // Geometric ligne-claire pine trees with crisp navy outlines
        let trees: [(x: CGFloat, scale: CGFloat, col: Color)] = [
            (0.08, 1.05, Color(red: 0.30, green: 0.58, blue: 0.55)),
            (0.18, 0.82, Color(red: 0.40, green: 0.68, blue: 0.60)),
            (0.31, 0.68, Color(red: 0.34, green: 0.62, blue: 0.57)),
            (0.68, 0.74, Color(red: 0.34, green: 0.62, blue: 0.57)),
            (0.83, 0.94, Color(red: 0.40, green: 0.68, blue: 0.60)),
            (0.93, 1.10, Color(red: 0.30, green: 0.58, blue: 0.55))
        ]
        for t in trees {
            let tx = t.x * size.width
            let baseY = size.height * 0.77
            let th = min(size.width, size.height) * 0.25 * t.scale
            let tw = th * 0.54
            let trunk = Path(CGRect(x: tx - tw * 0.08, y: baseY - th * 0.16, width: tw * 0.16, height: th * 0.18))
            ctx.fill(trunk, with: .color(Color(red: 0.66, green: 0.46, blue: 0.36)))
            ctx.stroke(trunk, with: .color(EditorialStyle.ink), lineWidth: 2.2)

            for tier in 0..<2 {
                let ty = baseY - th * (0.16 + CGFloat(tier) * 0.34)
                let tierW = tw * (1.0 - CGFloat(tier) * 0.26)
                var tri = Path()
                tri.move(to: CGPoint(x: tx, y: ty - th * 0.46))
                tri.addLine(to: CGPoint(x: tx + tierW * 0.5, y: ty))
                tri.addLine(to: CGPoint(x: tx - tierW * 0.5, y: ty))
                tri.closeSubpath()
                ctx.fill(tri, with: .color(t.col))
                ctx.stroke(tri, with: .color(EditorialStyle.ink), style: StrokeStyle(lineWidth: 2.6, lineJoin: .round))
            }
        }

        // Meadow strip with navy border
        let floorRect = CGRect(x: -4, y: size.height * 0.75, width: size.width + 8, height: size.height * 0.10)
        ctx.fill(Path(floorRect), with: .color(Color(red: 0.46, green: 0.73, blue: 0.60)))
        drawInkRule(ctx: &ctx, y: size.height * 0.75, width: size.width, lineWidth: 2.6)

        drawSandyBoardwalk(ctx: &ctx, topY: size.height * 0.815, size: size)
    }

    // MARK: - Editorial Sky & Scenery Details (4-pt Stars, Flat-Bottom Clouds, Breeze, Birds, Boardwalk)

    private func drawEditorialSkyDetails(ctx: inout GraphicsContext, size: CGSize, time: Double, windDown: Double) {
        // 1. Flat-bottomed translucent cream clouds (signature editorial vector silhouette!)
        let cloudSpecs: [(offset: Double, y: CGFloat, scale: CGFloat, speed: Double)] = [
            (0.24, 0.24, 1.05, 0.004),
            (0.84, 0.34, 0.92, 0.003),
            (0.60, 0.14, 0.78, 0.0045)
        ]
        for c in cloudSpecs {
            let wrapped = (c.offset + time * c.speed).truncatingRemainder(dividingBy: 1.3) - 0.15
            let cx = CGFloat(wrapped) * size.width
            let cy = c.y * size.height
            let w = min(size.width, size.height) * 0.22 * c.scale
            let h = w * 0.34
            drawFlatBottomCloud(ctx: &ctx, center: CGPoint(x: cx, y: cy), width: w, height: h)
        }

        // 2. Curved 4-point editorial sparkle stars (✦)
        let starCoords: [(x: CGFloat, y: CGFloat, r: CGFloat)] = [
            (0.14, 0.18, 13), (0.37, 0.12, 8), (0.86, 0.22, 12),
            (0.76, 0.11, 7), (0.26, 0.34, 7), (0.64, 0.20, 9)
        ]
        for (idx, st) in starCoords.enumerated() {
            let breath = 0.65 + 0.30 * sin(time * 0.8 + Double(idx) * 1.4)
            let p = fourPointStarPath(center: CGPoint(x: st.x * size.width, y: st.y * size.height), radius: st.r)
            ctx.fill(p, with: .color(Color.white.opacity(breath * (0.82 + windDown * 0.18))))
        }

        // 3. Delicate curved horizontal breeze lines
        let breezeY1 = size.height * 0.22
        let breezeY2 = size.height * 0.37
        for (bx, by, bw) in [(0.08, breezeY1, 0.18), (0.04, breezeY2, 0.22), (0.72, size.height * 0.44, 0.14)] as [(CGFloat, CGFloat, CGFloat)] {
            var line = Path()
            let x0 = bx * size.width
            let x1 = x0 + bw * size.width
            line.move(to: CGPoint(x: x0, y: by))
            line.addQuadCurve(to: CGPoint(x: x1, y: by - 4), control: CGPoint(x: (x0 + x1) * 0.5, y: by + 5))
            ctx.stroke(line, with: .color(Color.white.opacity(0.55)), style: StrokeStyle(lineWidth: 2.0, lineCap: .round))
        }

        // 4. Tiny distant navy-inked soaring birds ("m" curves)
        for (bx, by, s) in [(0.78, 0.27, 1.0), (0.73, 0.33, 0.72)] as [(CGFloat, CGFloat, CGFloat)] {
            let px = bx * size.width + CGFloat(sin(time * 0.4 + Double(bx) * 5)) * 10
            let py = by * size.height + CGFloat(cos(time * 0.7 + Double(bx) * 5)) * 4
            let span = min(size.width, size.height) * 0.042 * s
            var bird = Path()
            bird.move(to: CGPoint(x: px - span, y: py + span * 0.15))
            bird.addQuadCurve(to: CGPoint(x: px, y: py), control: CGPoint(x: px - span * 0.45, y: py - span * 0.45))
            bird.addQuadCurve(to: CGPoint(x: px + span, y: py + span * 0.15), control: CGPoint(x: px + span * 0.45, y: py - span * 0.45))
            ctx.stroke(bird, with: .color(EditorialStyle.ink.opacity(0.75)), style: StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round))
        }
    }

    private func drawFlatBottomCloud(ctx: inout GraphicsContext, center: CGPoint, width: CGFloat, height: CGFloat) {
        var p = Path()
        let left = center.x - width * 0.5
        let right = center.x + width * 0.5
        let base = center.y + height * 0.4
        p.move(to: CGPoint(x: left + height * 0.35, y: base))
        p.addLine(to: CGPoint(x: right - height * 0.35, y: base))
        p.addQuadCurve(to: CGPoint(x: right - width * 0.16, y: base - height * 0.52),
                       control: CGPoint(x: right + height * 0.12, y: base - height * 0.10))
        p.addQuadCurve(to: CGPoint(x: center.x - width * 0.06, y: base - height * 0.95),
                       control: CGPoint(x: center.x + width * 0.18, y: base - height * 1.15))
        p.addQuadCurve(to: CGPoint(x: left + width * 0.16, y: base - height * 0.48),
                       control: CGPoint(x: center.x - width * 0.25, y: base - height * 0.85))
        p.addQuadCurve(to: CGPoint(x: left + height * 0.35, y: base),
                       control: CGPoint(x: left - height * 0.12, y: base - height * 0.08))
        p.closeSubpath()
        ctx.fill(p, with: .color(Color.white.opacity(0.62)))
    }

    private func drawSandyBoardwalk(ctx: inout GraphicsContext, topY: CGFloat, size: CGSize) {
        let h = size.height - topY
        let grad = Gradient(colors: [EditorialStyle.sandTop, EditorialStyle.sandBottom])
        ctx.fill(Path(CGRect(x: 0, y: topY, width: size.width, height: h)),
                 with: .linearGradient(grad, startPoint: CGPoint(x: 0, y: topY), endPoint: CGPoint(x: 0, y: size.height)))

        // Crisp navy top edge of boardwalk
        drawInkRule(ctx: &ctx, y: topY, width: size.width, lineWidth: 2.8)

        // Subtle horizontal boardwalk plank lines & crisp white speed/sand highlights (just like reference!)
        let plankY1 = topY + h * 0.36
        let plankY2 = topY + h * 0.68
        ctx.stroke(Path { p in
            p.move(to: CGPoint(x: 0, y: plankY1))
            p.addLine(to: CGPoint(x: size.width, y: plankY1))
        }, with: .color(EditorialStyle.ink.opacity(0.14)), lineWidth: 1.5)

        for (sx, sy, sw) in [(0.16, plankY1, 0.09), (0.60, plankY2, 0.11), (0.34, topY + h * 0.82, 0.08), (0.82, plankY1, 0.07)] as [(CGFloat, CGFloat, CGFloat)] {
            var dash = Path()
            dash.move(to: CGPoint(x: sx * size.width, y: sy))
            dash.addLine(to: CGPoint(x: (sx + sw) * size.width, y: sy))
            ctx.stroke(dash, with: .color(Color.white.opacity(0.75)), style: StrokeStyle(lineWidth: 3.0, lineCap: .round))
        }
    }

    private func drawEditorialCottage(ctx: inout GraphicsContext, base: CGPoint, unit: CGFloat) {
        let body = Path(roundedRect: CGRect(x: base.x - unit * 0.55, y: base.y - unit * 0.55, width: unit * 1.1, height: unit * 0.65), cornerRadius: 4)
        ctx.fill(body, with: .color(EditorialStyle.cream))
        ctx.stroke(body, with: .color(EditorialStyle.ink), lineWidth: 2.5)

        var roof = Path()
        roof.move(to: CGPoint(x: base.x - unit * 0.72, y: base.y - unit * 0.52))
        roof.addLine(to: CGPoint(x: base.x, y: base.y - unit * 1.02))
        roof.addLine(to: CGPoint(x: base.x + unit * 0.72, y: base.y - unit * 0.52))
        roof.closeSubpath()
        ctx.fill(roof, with: .color(EditorialStyle.scarfCoral))
        ctx.stroke(roof, with: .color(EditorialStyle.ink), style: StrokeStyle(lineWidth: 2.5, lineJoin: .round))

        let win = Path(roundedRect: CGRect(x: base.x - unit * 0.16, y: base.y - unit * 0.34, width: unit * 0.32, height: unit * 0.28), cornerRadius: 3)
        ctx.fill(win, with: .color(EditorialStyle.warmGold))
        ctx.stroke(win, with: .color(EditorialStyle.ink), lineWidth: 2.0)
    }

    private func drawEditorialLighthouse(ctx: inout GraphicsContext, base: CGPoint, unit: CGFloat) {
        var tower = Path()
        tower.move(to: CGPoint(x: base.x - unit * 0.26, y: base.y))
        tower.addLine(to: CGPoint(x: base.x - unit * 0.16, y: base.y - unit * 1.45))
        tower.addLine(to: CGPoint(x: base.x + unit * 0.16, y: base.y - unit * 1.45))
        tower.addLine(to: CGPoint(x: base.x + unit * 0.26, y: base.y))
        tower.closeSubpath()
        ctx.fill(tower, with: .color(EditorialStyle.cream))
        ctx.fill(Path(CGRect(x: base.x - unit * 0.22, y: base.y - unit * 0.58, width: unit * 0.44, height: unit * 0.24)), with: .color(EditorialStyle.scarfCoral))
        ctx.fill(Path(CGRect(x: base.x - unit * 0.18, y: base.y - unit * 1.12, width: unit * 0.36, height: unit * 0.22)), with: .color(EditorialStyle.scarfCoral))
        ctx.stroke(tower, with: .color(EditorialStyle.ink), style: StrokeStyle(lineWidth: 2.4, lineJoin: .round))

        let lantern = Path(roundedRect: CGRect(x: base.x - unit * 0.15, y: base.y - unit * 1.74, width: unit * 0.30, height: unit * 0.29), cornerRadius: 4)
        ctx.fill(lantern, with: .color(EditorialStyle.warmGold))
        ctx.stroke(lantern, with: .color(EditorialStyle.ink), lineWidth: 2.2)

        var cap = Path()
        cap.move(to: CGPoint(x: base.x - unit * 0.20, y: base.y - unit * 1.74))
        cap.addLine(to: CGPoint(x: base.x, y: base.y - unit * 1.98))
        cap.addLine(to: CGPoint(x: base.x + unit * 0.20, y: base.y - unit * 1.74))
        cap.closeSubpath()
        ctx.fill(cap, with: .color(EditorialStyle.scarfCoral))
        ctx.stroke(cap, with: .color(EditorialStyle.ink), style: StrokeStyle(lineWidth: 2.2, lineJoin: .round))
    }

    private func drawInkRule(ctx: inout GraphicsContext, y: CGFloat, width: CGFloat, lineWidth: CGFloat) {
        var line = Path()
        line.move(to: CGPoint(x: 0, y: y))
        line.addLine(to: CGPoint(x: width, y: y))
        ctx.stroke(line, with: .color(EditorialStyle.ink), lineWidth: lineWidth)
    }

    private func fourPointStarPath(center: CGPoint, radius: CGFloat) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: center.x, y: center.y - radius))
        p.addQuadCurve(to: CGPoint(x: center.x + radius, y: center.y), control: CGPoint(x: center.x + radius * 0.14, y: center.y - radius * 0.14))
        p.addQuadCurve(to: CGPoint(x: center.x, y: center.y + radius), control: CGPoint(x: center.x + radius * 0.14, y: center.y + radius * 0.14))
        p.addQuadCurve(to: CGPoint(x: center.x - radius, y: center.y), control: CGPoint(x: center.x - radius * 0.14, y: center.y + radius * 0.14))
        p.addQuadCurve(to: CGPoint(x: center.x, y: center.y - radius), control: CGPoint(x: center.x - radius * 0.14, y: center.y - radius * 0.14))
        p.closeSubpath()
        return p
    }

    // MARK: - Goodnight / "All Done" Sleeping Scene

    private func drawGoodnightSleepingScene(ctx: inout GraphicsContext, size: CGSize, time: Double) {
        let unit = min(size.width, size.height) * 0.135

        var sheepCtx = ctx
        let sx = size.width * 0.37
        let sy = size.height * 0.72
        sheepCtx.translateBy(x: sx, y: sy)
        drawEditorialSheep(ctx: &sheepCtx, unit: unit, age: time * 0.2, isSleeping: true)

        for i in 0..<3 {
            let phase = (time * 0.35 + Double(i) * 0.33).truncatingRemainder(dividingBy: 1.0)
            let zx = sx + unit * (0.55 + CGFloat(phase) * 0.35)
            let zy = sy - unit * (0.28 + CGFloat(phase) * 0.75)
            let alpha = sin(phase * .pi) * 0.90
            var zCtx = ctx
            zCtx.opacity = alpha
            let zText = Text("z")
                .font(.system(size: 18 + CGFloat(i) * 5, weight: .bold, design: .rounded))
                .foregroundColor(EditorialStyle.cream)
            zCtx.draw(zText, at: CGPoint(x: zx, y: zy))
        }

        let parkedCar = VehicleEntity(
            kind: .car,
            x: 0.65,
            laneY: 0.85,
            direction: 1.0,
            speed: 0,
            bodyColor: EditorialStyle.skyBlue,
            accentColor: EditorialStyle.scarfCoral,
            age: 0,
            wheelAngle: 0
        )
        drawEditorialVehicle(ctx: &ctx, size: size, vehicle: parkedCar, headlightsOff: true)
    }

    // MARK: - Editorial Ligne-Claire Jumping Letter Character

    private func drawEditorialLetter(ctx: inout GraphicsContext, size: CGSize, letter: JumpingLetterEntity) {
        let fadeStart = letter.lifetime - 0.9
        let alpha = letter.age > fadeStart ? max(0, 1.0 - (letter.age - fadeStart) / 0.9) : 1.0

        let px = letter.x * size.width
        let py = letter.y * size.height
        let unit = min(size.width, size.height) * 0.112 * letter.scale

        var sub = ctx
        sub.opacity = alpha
        sub.translateBy(x: px, y: py)
        sub.rotate(by: .degrees(letter.rotation))
        sub.scaleBy(x: letter.squashX, y: letter.squashY)

        // Fluttering little coral editorial scarf tail behind the character!
        let flutter = sin(letter.age * 5.0 + letter.eyePhase) * unit * 0.06
        var scarf = Path()
        scarf.move(to: CGPoint(x: -unit * 0.45, y: -unit * 0.15))
        scarf.addQuadCurve(to: CGPoint(x: -unit * 0.88, y: -unit * 0.24 + flutter),
                           control: CGPoint(x: -unit * 0.68, y: -unit * 0.30))
        scarf.addQuadCurve(to: CGPoint(x: -unit * 0.45, y: -unit * 0.02),
                           control: CGPoint(x: -unit * 0.66, y: -unit * 0.06 + flutter))
        scarf.closeSubpath()
        sub.fill(scarf, with: .color(letter.accentColor))
        sub.stroke(scarf, with: .color(EditorialStyle.ink), style: StrokeStyle(lineWidth: 2.6, lineJoin: .round))

        // Crisp navy-inked waving arms & walking shoes
        let sway = sin(letter.age * 5.0 + letter.eyePhase) * unit * 0.08
        var limbs = Path()
        limbs.move(to: CGPoint(x: -unit * 0.44, y: unit * 0.02))
        limbs.addQuadCurve(to: CGPoint(x: -unit * 0.70, y: -unit * 0.12 + sway), control: CGPoint(x: -unit * 0.56, y: unit * 0.06))
        limbs.move(to: CGPoint(x: unit * 0.44, y: unit * 0.02))
        limbs.addQuadCurve(to: CGPoint(x: unit * 0.70, y: -unit * 0.12 - sway), control: CGPoint(x: unit * 0.56, y: unit * 0.06))
        limbs.move(to: CGPoint(x: -unit * 0.18, y: unit * 0.44))
        limbs.addLine(to: CGPoint(x: -unit * 0.22, y: unit * 0.68 + sway * 0.4))
        limbs.move(to: CGPoint(x: unit * 0.18, y: unit * 0.44))
        limbs.addLine(to: CGPoint(x: unit * 0.22, y: unit * 0.68 - sway * 0.4))
        sub.stroke(limbs, with: .color(EditorialStyle.ink), style: StrokeStyle(lineWidth: max(3.2, unit * 0.062), lineCap: .round))

        // Little sneakers/feet
        for (fx, fy) in [(-unit * 0.24, unit * 0.69 + sway * 0.4), (unit * 0.24, unit * 0.69 - sway * 0.4)] {
            let shoe = Path(ellipseIn: CGRect(x: fx - unit * 0.09, y: fy - unit * 0.045, width: unit * 0.18, height: unit * 0.09))
            sub.fill(shoe, with: .color(EditorialStyle.softPeach))
            sub.stroke(shoe, with: .color(EditorialStyle.ink), lineWidth: 2.2)
        }

        // Crisp rounded editorial character tile with bold deep-navy ink outline
        let bodyRect = CGRect(x: -unit * 0.52, y: -unit * 0.52, width: unit * 1.04, height: unit * 1.04)
        let badge = Path(roundedRect: bodyRect, cornerRadius: unit * 0.26)
        sub.fill(badge, with: .color(letter.color))
        // Subtle inner highlight stripe on top edge
        let topShine = Path(roundedRect: CGRect(x: -unit * 0.42, y: -unit * 0.44, width: unit * 0.84, height: unit * 0.14), cornerRadius: unit * 0.07)
        sub.fill(topShine, with: .color(Color.white.opacity(0.28)))
        sub.stroke(badge, with: .color(EditorialStyle.ink), style: StrokeStyle(lineWidth: max(3.0, unit * 0.052), lineJoin: .round))

        // Cute little cap perched on top (like the pelican's red beret!)
        var cap = Path()
        cap.addArc(center: CGPoint(x: 0, y: -unit * 0.52), radius: unit * 0.24, startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false)
        cap.closeSubpath()
        sub.fill(cap, with: .color(letter.accentColor))
        sub.stroke(cap, with: .color(EditorialStyle.ink), style: StrokeStyle(lineWidth: 2.5, lineJoin: .round))
        let pom = Path(ellipseIn: CGRect(x: -unit * 0.055, y: -unit * 0.80, width: unit * 0.11, height: unit * 0.11))
        sub.fill(pom, with: .color(EditorialStyle.warmGold))
        sub.stroke(pom, with: .color(EditorialStyle.ink), lineWidth: 2.0)

        // Crisp bold letter in deep navy or cream
        let fontSize = letter.label.count > 1 ? unit * 0.36 : unit * 0.58
        let text = Text(letter.label)
            .font(.system(size: fontSize, weight: .heavy, design: .rounded))
            .foregroundColor(EditorialStyle.ink)
        sub.draw(text, at: CGPoint(x: 0, y: unit * 0.10))

        // Cute eyes & rosy pink editorial cheeks
        let eyeY = -unit * 0.29
        for sign in [-1.0, 1.0] {
            let ex = CGFloat(sign) * unit * 0.16
            let eRect = CGRect(x: ex - unit * 0.065, y: eyeY - unit * 0.065, width: unit * 0.13, height: unit * 0.13)
            sub.fill(Path(ellipseIn: eRect), with: .color(.white))
            sub.stroke(Path(ellipseIn: eRect), with: .color(EditorialStyle.ink), lineWidth: 2.0)
            sub.fill(Path(ellipseIn: CGRect(x: ex - unit * 0.03, y: eyeY - unit * 0.03, width: unit * 0.06, height: unit * 0.06)), with: .color(EditorialStyle.ink))
            // Rosy cheek dot
            sub.fill(Path(ellipseIn: CGRect(x: ex + CGFloat(sign) * unit * 0.08 - unit * 0.05, y: eyeY + unit * 0.06, width: unit * 0.10, height: unit * 0.06)),
                     with: .color(EditorialStyle.blush.opacity(0.65)))
        }
    }

    // MARK: - Editorial Ligne-Claire Vehicles (with Coral-Rim Spoked Bicycle-Style Wheels!)

    private func drawEditorialVehicle(ctx: inout GraphicsContext, size: CGSize, vehicle: VehicleEntity, headlightsOff: Bool) {
        let px = vehicle.x * size.width
        let gentleRock = headlightsOff ? 0 : CGFloat(sin(vehicle.age * 7.0)) * 2.0
        let py = vehicle.laneY * size.height + gentleRock
        let unit = min(size.width, size.height) * 0.15

        var sub = ctx
        sub.translateBy(x: px, y: py)
        if vehicle.direction < 0 {
            sub.scaleBy(x: -1, y: 1)
        }

        // Ground shadow ellipse on boardwalk
        sub.fill(Path(ellipseIn: CGRect(x: -unit * 0.72, y: unit * 0.28, width: unit * 1.44, height: unit * 0.14)),
                 with: .color(EditorialStyle.ink.opacity(0.16)))

        // Fluttering breeze ribbon behind vehicle
        if !headlightsOff {
            var breeze = Path()
            breeze.move(to: CGPoint(x: -unit * 0.76, y: -unit * 0.14))
            breeze.addQuadCurve(to: CGPoint(x: -unit * 1.24, y: -unit * 0.20), control: CGPoint(x: -unit * 1.0, y: -unit * 0.04))
            sub.stroke(breeze, with: .color(Color.white.opacity(0.70)), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
        }

        switch vehicle.kind {
        case .fireTruck:
            let body = Path(roundedRect: CGRect(x: -unit * 0.74, y: -unit * 0.44, width: unit * 1.48, height: unit * 0.60), cornerRadius: unit * 0.12)
            sub.fill(body, with: .color(vehicle.bodyColor))
            sub.fill(Path(CGRect(x: -unit * 0.72, y: -unit * 0.08, width: unit * 1.44, height: unit * 0.09)), with: .color(EditorialStyle.cream))
            sub.stroke(body, with: .color(EditorialStyle.ink), style: StrokeStyle(lineWidth: 3.0, lineJoin: .round))

            let ladder = Path(roundedRect: CGRect(x: -unit * 0.64, y: -unit * 0.56, width: unit * 0.88, height: unit * 0.10), cornerRadius: 4)
            sub.fill(ladder, with: .color(EditorialStyle.cream))
            sub.stroke(ladder, with: .color(EditorialStyle.ink), lineWidth: 2.4)

            let win = Path(roundedRect: CGRect(x: unit * 0.26, y: -unit * 0.35, width: unit * 0.38, height: unit * 0.22), cornerRadius: 6)
            sub.fill(win, with: .color(EditorialStyle.skyBlue.opacity(0.75)))
            sub.stroke(win, with: .color(EditorialStyle.ink), lineWidth: 2.4)

            let lamp = Path(ellipseIn: CGRect(x: unit * 0.36, y: -unit * 0.56, width: unit * 0.16, height: unit * 0.14))
            sub.fill(lamp, with: .color(EditorialStyle.warmGold))
            sub.stroke(lamp, with: .color(EditorialStyle.ink), lineWidth: 2.2)

        case .bus:
            let body = Path(roundedRect: CGRect(x: -unit * 0.80, y: -unit * 0.48, width: unit * 1.60, height: unit * 0.64), cornerRadius: unit * 0.14)
            sub.fill(body, with: .color(vehicle.bodyColor))
            sub.fill(Path(CGRect(x: -unit * 0.78, y: -unit * 0.06, width: unit * 1.56, height: unit * 0.07)), with: .color(EditorialStyle.scarfCoral))
            sub.stroke(body, with: .color(EditorialStyle.ink), style: StrokeStyle(lineWidth: 3.0, lineJoin: .round))

            for w in 0..<4 {
                let wx = -unit * 0.65 + CGFloat(w) * unit * 0.35
                let win = Path(roundedRect: CGRect(x: wx, y: -unit * 0.37, width: unit * 0.25, height: unit * 0.22), cornerRadius: 5)
                sub.fill(win, with: .color(EditorialStyle.cream))
                sub.stroke(win, with: .color(EditorialStyle.ink), lineWidth: 2.2)
            }

        case .train:
            let boiler = Path(roundedRect: CGRect(x: -unit * 0.66, y: -unit * 0.38, width: unit * 1.34, height: unit * 0.54), cornerRadius: unit * 0.12)
            sub.fill(boiler, with: .color(vehicle.bodyColor))
            sub.stroke(boiler, with: .color(EditorialStyle.ink), lineWidth: 3.0)

            let cab = Path(roundedRect: CGRect(x: -unit * 0.66, y: -unit * 0.64, width: unit * 0.54, height: unit * 0.46), cornerRadius: unit * 0.08)
            sub.fill(cab, with: .color(EditorialStyle.scarfCoral))
            sub.stroke(cab, with: .color(EditorialStyle.ink), lineWidth: 3.0)

            let stack = Path(roundedRect: CGRect(x: unit * 0.26, y: -unit * 0.64, width: unit * 0.19, height: unit * 0.28), cornerRadius: 4)
            sub.fill(stack, with: .color(EditorialStyle.warmGold))
            sub.stroke(stack, with: .color(EditorialStyle.ink), lineWidth: 2.6)

            let win = Path(roundedRect: CGRect(x: -unit * 0.55, y: -unit * 0.54, width: unit * 0.32, height: unit * 0.20), cornerRadius: 4)
            sub.fill(win, with: .color(EditorialStyle.cream))
            sub.stroke(win, with: .color(EditorialStyle.ink), lineWidth: 2.2)

        default:
            // Charming editorial sky-blue coupe with coral racing stripe & fluttering roof scarf!
            var roof = Path()
            roof.move(to: CGPoint(x: -unit * 0.42, y: -unit * 0.24))
            roof.addQuadCurve(to: CGPoint(x: unit * 0.34, y: -unit * 0.24), control: CGPoint(x: -unit * 0.04, y: -unit * 0.72))
            roof.closeSubpath()
            sub.fill(roof, with: .color(vehicle.bodyColor))
            sub.stroke(roof, with: .color(EditorialStyle.ink), style: StrokeStyle(lineWidth: 3.0, lineJoin: .round))

            var win = Path()
            win.move(to: CGPoint(x: -unit * 0.29, y: -unit * 0.26))
            win.addQuadCurve(to: CGPoint(x: unit * 0.23, y: -unit * 0.26), control: CGPoint(x: -unit * 0.03, y: -unit * 0.56))
            win.closeSubpath()
            sub.fill(win, with: .color(EditorialStyle.cream))
            sub.stroke(win, with: .color(EditorialStyle.ink), lineWidth: 2.4)

            let lower = Path(roundedRect: CGRect(x: -unit * 0.70, y: -unit * 0.26, width: unit * 1.40, height: unit * 0.42), cornerRadius: unit * 0.16)
            sub.fill(lower, with: .color(vehicle.bodyColor))
            sub.fill(Path(CGRect(x: -unit * 0.68, y: -unit * 0.04, width: unit * 1.36, height: unit * 0.08)), with: .color(vehicle.accentColor))
            sub.stroke(lower, with: .color(EditorialStyle.ink), style: StrokeStyle(lineWidth: 3.0, lineJoin: .round))

            // Warm golden headlight
            let hl = Path(ellipseIn: CGRect(x: unit * 0.54, y: -unit * 0.17, width: unit * 0.16, height: unit * 0.14))
            sub.fill(hl, with: .color(headlightsOff ? Color(white: 0.78) : EditorialStyle.warmGold))
            sub.stroke(hl, with: .color(EditorialStyle.ink), lineWidth: 2.2)
        }

        // Signature Reference-Style Spoked Wheels with Deep-Navy Tire + Pink-Coral Inner Rim!
        let wheelR = unit * 0.20
        for wx in [-unit * 0.42, unit * 0.42] {
            let c = CGPoint(x: wx, y: unit * 0.16)
            // Outer navy tire
            sub.fill(Path(ellipseIn: CGRect(x: c.x - wheelR, y: c.y - wheelR, width: wheelR * 2, height: wheelR * 2)),
                     with: .color(EditorialStyle.ink))
            // Pink/magenta editorial inner rim ring (direct homage to the reference bicycle wheels!)
            let rimR = wheelR * 0.74
            sub.fill(Path(ellipseIn: CGRect(x: c.x - rimR, y: c.y - rimR, width: rimR * 2, height: rimR * 2)),
                     with: .color(EditorialStyle.wheelRimPink))
            let innerR = wheelR * 0.56
            sub.fill(Path(ellipseIn: CGRect(x: c.x - innerR, y: c.y - innerR, width: innerR * 2, height: innerR * 2)),
                     with: .color(EditorialStyle.cream))
            // Delicate rotating spokes
            for s in 0..<4 {
                let a = vehicle.wheelAngle + Double(s) * (.pi / 4.0)
                var spoke = Path()
                spoke.move(to: CGPoint(x: c.x + cos(a) * innerR, y: c.y + sin(a) * innerR))
                spoke.addLine(to: CGPoint(x: c.x - cos(a) * innerR, y: c.y - sin(a) * innerR))
                sub.stroke(spoke, with: .color(EditorialStyle.ink.opacity(0.65)), lineWidth: 1.6)
            }
            // Center hub
            let hubR = wheelR * 0.18
            sub.fill(Path(ellipseIn: CGRect(x: c.x - hubR, y: c.y - hubR, width: hubR * 2, height: hubR * 2)),
                     with: .color(EditorialStyle.cream))
            sub.stroke(Path(ellipseIn: CGRect(x: c.x - hubR, y: c.y - hubR, width: hubR * 2, height: hubR * 2)),
                       with: .color(EditorialStyle.ink), lineWidth: 2.0)
        }
    }

    // MARK: - Editorial Ligne-Claire Animals (100% Custom Vector Art — Zero System Emojis!)

    private func drawEditorialAnimal(ctx: inout GraphicsContext, size: CGSize, animal: AnimalEntity, isSleepy: Bool) {
        let hopPhase = abs(sin(animal.age * animal.hopFrequency))
        let hopAmp = isSleepy ? animal.hopHeight * 0.45 : animal.hopHeight
        let px = animal.x * size.width
        let py = (animal.baseY - CGFloat(hopPhase) * hopAmp) * size.height
        let unit = min(size.width, size.height) * 0.125 * animal.sizeScale

        var sub = ctx
        sub.translateBy(x: px, y: py)
        if animal.direction < 0 { sub.scaleBy(x: -1, y: 1) }

        switch animal.kind {
        case .sheep, .sheepFlock:
            drawEditorialSheep(ctx: &sub, unit: unit, age: animal.age, isSleeping: isSleepy)
        case .duck:
            drawEditorialDuck(ctx: &sub, unit: unit, age: animal.age)
        case .cow:
            drawEditorialCow(ctx: &sub, unit: unit, age: animal.age)
        case .dog:
            drawEditorialDog(ctx: &sub, unit: unit, age: animal.age)
        case .cat:
            drawEditorialCat(ctx: &sub, unit: unit, age: animal.age)
        case .frog:
            drawEditorialFrog(ctx: &sub, unit: unit, age: animal.age)
        case .lion:
            drawEditorialLion(ctx: &sub, unit: unit, age: animal.age)
        case .elephant:
            drawEditorialElephant(ctx: &sub, unit: unit, age: animal.age)
        default:
            drawEditorialSheep(ctx: &sub, unit: unit, age: animal.age, isSleeping: isSleepy)
        }
    }

    /// Signature Fluffy Storybook Sheep with crisp `#21244D` navy ink outline, fluttering coral scarf & rosy cheeks!
    private func drawEditorialSheep(ctx: inout GraphicsContext, unit: CGFloat, age: Double, isSleeping: Bool) {
        if !isSleeping {
            let stride = sin(age * 6.5) * unit * 0.08
            var legs = Path()
            for lx in [-unit * 0.30, -unit * 0.12, unit * 0.14, unit * 0.30] {
                let s = lx < 0 ? stride : -stride
                legs.move(to: CGPoint(x: lx, y: unit * 0.24))
                legs.addLine(to: CGPoint(x: lx + s, y: unit * 0.56))
            }
            ctx.stroke(legs, with: .color(EditorialStyle.ink), style: StrokeStyle(lineWidth: max(4.5, unit * 0.095), lineCap: .round))
        }

        // Cloud wool silhouette with crisp navy ink outer contour
        let puffs: [(x: CGFloat, y: CGFloat, r: CGFloat)] = [
            (-0.36, 0.04, 0.26), (-0.22, -0.22, 0.28), (0.04, -0.26, 0.30),
            (0.28, -0.16, 0.27), (0.32, 0.10, 0.25), (0.04, 0.18, 0.28),
            (-0.20, 0.16, 0.26), (0.0, 0.0, 0.34)
        ]
        // Outer navy ink ring
        for p in puffs {
            let r = p.r + 0.035
            let rect = CGRect(x: (p.x - r) * unit, y: (p.y - r) * unit, width: r * 2 * unit, height: r * 2 * unit)
            ctx.fill(Path(ellipseIn: rect), with: .color(EditorialStyle.ink))
        }
        // Soft warm cream wool interior
        for p in puffs {
            let rect = CGRect(x: (p.x - p.r) * unit, y: (p.y - p.r) * unit, width: p.r * 2 * unit, height: p.r * 2 * unit)
            ctx.fill(Path(ellipseIn: rect), with: .color(EditorialStyle.cream))
        }

        // Charming fluttering coral neck scarf (echoing the reference pelican's scarf!)
        let headX = unit * 0.45
        let headY = isSleeping ? unit * 0.02 : -unit * 0.08
        var scarf = Path()
        scarf.move(to: CGPoint(x: headX - unit * 0.16, y: headY + unit * 0.16))
        scarf.addQuadCurve(to: CGPoint(x: headX - unit * 0.48, y: headY + unit * 0.24),
                           control: CGPoint(x: headX - unit * 0.34, y: headY + unit * 0.12))
        scarf.addQuadCurve(to: CGPoint(x: headX - unit * 0.14, y: headY + unit * 0.28),
                           control: CGPoint(x: headX - unit * 0.30, y: headY + unit * 0.32))
        scarf.closeSubpath()
        ctx.fill(scarf, with: .color(EditorialStyle.scarfCoral))
        ctx.stroke(scarf, with: .color(EditorialStyle.ink), style: StrokeStyle(lineWidth: 2.2, lineJoin: .round))

        // Ears & dark indigo face
        for ex in [headX - unit * 0.25, headX + unit * 0.12] {
            let ear = Path(ellipseIn: CGRect(x: ex, y: headY - unit * 0.09, width: unit * 0.21, height: unit * 0.11))
            ctx.fill(ear, with: .color(EditorialStyle.ink))
        }
        let face = Path(ellipseIn: CGRect(x: headX - unit * 0.20, y: headY - unit * 0.22, width: unit * 0.40, height: unit * 0.43))
        ctx.fill(face, with: .color(EditorialStyle.ink))

        let tuft = Path(ellipseIn: CGRect(x: headX - unit * 0.14, y: headY - unit * 0.29, width: unit * 0.26, height: unit * 0.15))
        ctx.fill(tuft, with: .color(EditorialStyle.cream))
        ctx.stroke(tuft, with: .color(EditorialStyle.ink), lineWidth: 2.2)

        if isSleeping {
            for ex in [headX - unit * 0.06, headX + unit * 0.09] {
                var closedEye = Path()
                closedEye.addArc(center: CGPoint(x: ex, y: headY - unit * 0.02),
                                 radius: unit * 0.048, startAngle: .degrees(15), endAngle: .degrees(165), clockwise: false)
                ctx.stroke(closedEye, with: .color(EditorialStyle.cream), style: StrokeStyle(lineWidth: max(1.8, unit * 0.025), lineCap: .round))
            }
        } else {
            for ex in [headX - unit * 0.06, headX + unit * 0.09] {
                ctx.fill(Path(ellipseIn: CGRect(x: ex - unit * 0.052, y: headY - unit * 0.07, width: unit * 0.104, height: unit * 0.104)), with: .color(EditorialStyle.cream))
                ctx.fill(Path(ellipseIn: CGRect(x: ex - unit * 0.024, y: headY - unit * 0.04, width: unit * 0.048, height: unit * 0.048)), with: .color(EditorialStyle.ink))
            }
        }

        // Rosy blush cheek & warm smile
        ctx.fill(Path(ellipseIn: CGRect(x: headX + unit * 0.06, y: headY + unit * 0.02, width: unit * 0.09, height: unit * 0.05)),
                 with: .color(EditorialStyle.blush.opacity(0.8)))
        var smile = Path()
        smile.addArc(center: CGPoint(x: headX + unit * 0.02, y: headY + unit * 0.08),
                     radius: unit * 0.065, startAngle: .degrees(15), endAngle: .degrees(165), clockwise: false)
        ctx.stroke(smile, with: .color(EditorialStyle.blush), style: StrokeStyle(lineWidth: max(1.8, unit * 0.028), lineCap: .round))
    }

    /// Editorial Duck with crisp navy ink, sunny golden beak, coral scarf & wing!
    private func drawEditorialDuck(ctx: inout GraphicsContext, unit: CGFloat, age: Double) {
        let body = Path(ellipseIn: CGRect(x: -unit * 0.48, y: -unit * 0.22, width: unit * 0.90, height: unit * 0.56))
        ctx.fill(body, with: .color(EditorialStyle.cream))
        ctx.stroke(body, with: .color(EditorialStyle.ink), lineWidth: 2.8)

        // Wing
        var wing = Path()
        wing.addEllipse(in: CGRect(x: -unit * 0.24, y: -unit * 0.08, width: unit * 0.46, height: unit * 0.26))
        ctx.fill(wing, with: .color(EditorialStyle.skyBlue.opacity(0.55)))
        ctx.stroke(wing, with: .color(EditorialStyle.ink), lineWidth: 2.4)

        // Head
        let head = Path(ellipseIn: CGRect(x: unit * 0.14, y: -unit * 0.54, width: unit * 0.42, height: unit * 0.40))
        ctx.fill(head, with: .color(EditorialStyle.cream))
        ctx.stroke(head, with: .color(EditorialStyle.ink), lineWidth: 2.8)

        // Warm golden editorial bill (echoing the reference pelican's golden beak!)
        var bill = Path()
        bill.move(to: CGPoint(x: unit * 0.50, y: -unit * 0.40))
        bill.addQuadCurve(to: CGPoint(x: unit * 0.86, y: -unit * 0.34), control: CGPoint(x: unit * 0.72, y: -unit * 0.44))
        bill.addQuadCurve(to: CGPoint(x: unit * 0.50, y: -unit * 0.22), control: CGPoint(x: unit * 0.74, y: -unit * 0.18))
        bill.closeSubpath()
        ctx.fill(bill, with: .color(EditorialStyle.warmGold))
        ctx.stroke(bill, with: .color(EditorialStyle.ink), style: StrokeStyle(lineWidth: 2.6, lineJoin: .round))

        // Tiny red cap + eye + rosy cheek
        var cap = Path()
        cap.addArc(center: CGPoint(x: unit * 0.34, y: -unit * 0.52), radius: unit * 0.14, startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false)
        cap.closeSubpath()
        ctx.fill(cap, with: .color(EditorialStyle.scarfCoral))
        ctx.stroke(cap, with: .color(EditorialStyle.ink), lineWidth: 2.2)

        ctx.fill(Path(ellipseIn: CGRect(x: unit * 0.36, y: -unit * 0.42, width: unit * 0.08, height: unit * 0.08)), with: .color(EditorialStyle.ink))
        ctx.fill(Path(ellipseIn: CGRect(x: unit * 0.31, y: -unit * 0.33, width: unit * 0.09, height: unit * 0.05)), with: .color(EditorialStyle.blush.opacity(0.75)))

        // Orange-peach paddling feet
        let step = sin(age * 7.0) * unit * 0.06
        for lx in [-unit * 0.12, unit * 0.10] {
            var leg = Path()
            leg.move(to: CGPoint(x: lx, y: unit * 0.32))
            leg.addLine(to: CGPoint(x: lx + step, y: unit * 0.52))
            leg.addLine(to: CGPoint(x: lx + step + unit * 0.12, y: unit * 0.52))
            ctx.stroke(leg, with: .color(EditorialStyle.softPeach), style: StrokeStyle(lineWidth: 4.5, lineCap: .round, lineJoin: .round))
            ctx.stroke(leg, with: .color(EditorialStyle.ink), style: StrokeStyle(lineWidth: 2.0, lineCap: .round, lineJoin: .round))
        }
    }

    private func drawEditorialCow(ctx: inout GraphicsContext, unit: CGFloat, age: Double) {
        drawQuadrupedLegs(ctx: &ctx, unit: unit, age: age)
        let body = Path(roundedRect: CGRect(x: -unit * 0.52, y: -unit * 0.24, width: unit * 0.94, height: unit * 0.52), cornerRadius: unit * 0.24)
        ctx.fill(body, with: .color(EditorialStyle.cream))
        ctx.fill(Path(ellipseIn: CGRect(x: -unit * 0.28, y: -unit * 0.18, width: unit * 0.30, height: unit * 0.24)), with: .color(EditorialStyle.ink.opacity(0.85)))
        ctx.fill(Path(ellipseIn: CGRect(x: unit * 0.04, y: unit * 0.02, width: unit * 0.22, height: unit * 0.18)), with: .color(EditorialStyle.ink.opacity(0.85)))
        ctx.stroke(body, with: .color(EditorialStyle.ink), lineWidth: 2.8)

        let head = Path(roundedRect: CGRect(x: unit * 0.24, y: -unit * 0.42, width: unit * 0.42, height: unit * 0.42), cornerRadius: unit * 0.16)
        ctx.fill(head, with: .color(EditorialStyle.cream))
        ctx.stroke(head, with: .color(EditorialStyle.ink), lineWidth: 2.8)
        let snout = Path(roundedRect: CGRect(x: unit * 0.36, y: -unit * 0.18, width: unit * 0.32, height: unit * 0.18), cornerRadius: unit * 0.09)
        ctx.fill(snout, with: .color(EditorialStyle.blush.opacity(0.8)))
        ctx.stroke(snout, with: .color(EditorialStyle.ink), lineWidth: 2.4)
        ctx.fill(Path(ellipseIn: CGRect(x: unit * 0.44, y: -unit * 0.32, width: unit * 0.08, height: unit * 0.08)), with: .color(EditorialStyle.ink))
    }

    private func drawEditorialDog(ctx: inout GraphicsContext, unit: CGFloat, age: Double) {
        drawQuadrupedLegs(ctx: &ctx, unit: unit, age: age)
        let body = Path(roundedRect: CGRect(x: -unit * 0.46, y: -unit * 0.18, width: unit * 0.84, height: unit * 0.44), cornerRadius: unit * 0.20)
        ctx.fill(body, with: .color(EditorialStyle.softPeach))
        ctx.stroke(body, with: .color(EditorialStyle.ink), lineWidth: 2.8)

        let head = Path(ellipseIn: CGRect(x: unit * 0.20, y: -unit * 0.44, width: unit * 0.42, height: unit * 0.38))
        ctx.fill(head, with: .color(EditorialStyle.softPeach))
        ctx.stroke(head, with: .color(EditorialStyle.ink), lineWidth: 2.8)
        // Floppy ear
        let ear = Path(ellipseIn: CGRect(x: unit * 0.18, y: -unit * 0.32, width: unit * 0.16, height: unit * 0.28))
        ctx.fill(ear, with: .color(EditorialStyle.ink))
        // Coral collar + nose + eye
        ctx.fill(Path(ellipseIn: CGRect(x: unit * 0.56, y: -unit * 0.28, width: unit * 0.10, height: unit * 0.08)), with: .color(EditorialStyle.ink))
        ctx.fill(Path(ellipseIn: CGRect(x: unit * 0.42, y: -unit * 0.34, width: unit * 0.08, height: unit * 0.08)), with: .color(EditorialStyle.ink))
        ctx.fill(Path(ellipseIn: CGRect(x: unit * 0.44, y: -unit * 0.23, width: unit * 0.09, height: unit * 0.05)), with: .color(EditorialStyle.blush.opacity(0.75)))
    }

    private func drawEditorialCat(ctx: inout GraphicsContext, unit: CGFloat, age: Double) {
        drawQuadrupedLegs(ctx: &ctx, unit: unit, age: age)
        // Curled upright tail
        var tail = Path()
        tail.move(to: CGPoint(x: -unit * 0.42, y: -unit * 0.06))
        tail.addQuadCurve(to: CGPoint(x: -unit * 0.58, y: -unit * 0.44), control: CGPoint(x: -unit * 0.66, y: -unit * 0.22))
        ctx.stroke(tail, with: .color(EditorialStyle.ink), style: StrokeStyle(lineWidth: 5.5, lineCap: .round))

        let body = Path(roundedRect: CGRect(x: -unit * 0.44, y: -unit * 0.16, width: unit * 0.80, height: unit * 0.42), cornerRadius: unit * 0.20)
        ctx.fill(body, with: .color(EditorialStyle.dustyLavender))
        ctx.stroke(body, with: .color(EditorialStyle.ink), lineWidth: 2.8)

        let head = Path(ellipseIn: CGRect(x: unit * 0.18, y: -unit * 0.44, width: unit * 0.40, height: unit * 0.36))
        ctx.fill(head, with: .color(EditorialStyle.dustyLavender))
        ctx.stroke(head, with: .color(EditorialStyle.ink), lineWidth: 2.8)
        // Pointy ears
        for ex in [unit * 0.24, unit * 0.44] {
            var ear = Path()
            ear.move(to: CGPoint(x: ex, y: -unit * 0.40))
            ear.addLine(to: CGPoint(x: ex + unit * 0.05, y: -unit * 0.58))
            ear.addLine(to: CGPoint(x: ex + unit * 0.12, y: -unit * 0.40))
            ear.closeSubpath()
            ctx.fill(ear, with: .color(EditorialStyle.dustyLavender))
            ctx.stroke(ear, with: .color(EditorialStyle.ink), style: StrokeStyle(lineWidth: 2.4, lineJoin: .round))
        }
        ctx.fill(Path(ellipseIn: CGRect(x: unit * 0.40, y: -unit * 0.32, width: unit * 0.075, height: unit * 0.075)), with: .color(EditorialStyle.ink))
        ctx.fill(Path(ellipseIn: CGRect(x: unit * 0.44, y: -unit * 0.22, width: unit * 0.09, height: unit * 0.05)), with: .color(EditorialStyle.blush.opacity(0.8)))
    }

    private func drawEditorialFrog(ctx: inout GraphicsContext, unit: CGFloat, age: Double) {
        let body = Path(ellipseIn: CGRect(x: -unit * 0.44, y: -unit * 0.18, width: unit * 0.88, height: unit * 0.54))
        ctx.fill(body, with: .color(EditorialStyle.sageMint))
        ctx.stroke(body, with: .color(EditorialStyle.ink), lineWidth: 2.8)
        // Cream belly
        ctx.fill(Path(ellipseIn: CGRect(x: -unit * 0.24, y: unit * 0.04, width: unit * 0.50, height: unit * 0.26)), with: .color(EditorialStyle.cream))
        // Big perched frog eyes
        for ex in [-unit * 0.16, unit * 0.16] {
            let e = Path(ellipseIn: CGRect(x: ex - unit * 0.13, y: -unit * 0.34, width: unit * 0.26, height: unit * 0.26))
            ctx.fill(e, with: .color(EditorialStyle.cream))
            ctx.stroke(e, with: .color(EditorialStyle.ink), lineWidth: 2.6)
            ctx.fill(Path(ellipseIn: CGRect(x: ex - unit * 0.05, y: -unit * 0.26, width: unit * 0.10, height: unit * 0.10)), with: .color(EditorialStyle.ink))
        }
        var smile = Path()
        smile.addArc(center: CGPoint(x: unit * 0.04, y: -unit * 0.02), radius: unit * 0.18, startAngle: .degrees(10), endAngle: .degrees(170), clockwise: false)
        ctx.stroke(smile, with: .color(EditorialStyle.ink), style: StrokeStyle(lineWidth: 2.4, lineCap: .round))
    }

    private func drawEditorialLion(ctx: inout GraphicsContext, unit: CGFloat, age: Double) {
        drawQuadrupedLegs(ctx: &ctx, unit: unit, age: age)
        let body = Path(roundedRect: CGRect(x: -unit * 0.50, y: -unit * 0.18, width: unit * 0.88, height: unit * 0.46), cornerRadius: unit * 0.22)
        ctx.fill(body, with: .color(EditorialStyle.warmGold))
        ctx.stroke(body, with: .color(EditorialStyle.ink), lineWidth: 2.8)
        // Scalloped coral-orange mane
        let mane = Path(ellipseIn: CGRect(x: unit * 0.10, y: -unit * 0.52, width: unit * 0.56, height: unit * 0.56))
        ctx.fill(mane, with: .color(EditorialStyle.softPeach))
        ctx.stroke(mane, with: .color(EditorialStyle.ink), lineWidth: 2.8)
        let face = Path(ellipseIn: CGRect(x: unit * 0.20, y: -unit * 0.42, width: unit * 0.36, height: unit * 0.36))
        ctx.fill(face, with: .color(EditorialStyle.warmGold))
        ctx.stroke(face, with: .color(EditorialStyle.ink), lineWidth: 2.4)
        ctx.fill(Path(ellipseIn: CGRect(x: unit * 0.38, y: -unit * 0.30, width: unit * 0.075, height: unit * 0.075)), with: .color(EditorialStyle.ink))
    }

    private func drawEditorialElephant(ctx: inout GraphicsContext, unit: CGFloat, age: Double) {
        drawQuadrupedLegs(ctx: &ctx, unit: unit, age: age)
        let body = Path(roundedRect: CGRect(x: -unit * 0.54, y: -unit * 0.28, width: unit * 0.98, height: unit * 0.60), cornerRadius: unit * 0.28)
        ctx.fill(body, with: .color(EditorialStyle.skyBlue))
        ctx.stroke(body, with: .color(EditorialStyle.ink), lineWidth: 2.8)
        // Curved trunk
        var trunk = Path()
        trunk.move(to: CGPoint(x: unit * 0.40, y: -unit * 0.10))
        trunk.addQuadCurve(to: CGPoint(x: unit * 0.72, y: unit * 0.08), control: CGPoint(x: unit * 0.66, y: -unit * 0.04))
        trunk.addQuadCurve(to: CGPoint(x: unit * 0.62, y: -unit * 0.06), control: CGPoint(x: unit * 0.74, y: -unit * 0.02))
        ctx.stroke(trunk, with: .color(EditorialStyle.ink), style: StrokeStyle(lineWidth: 7.5, lineCap: .round))
        ctx.stroke(trunk, with: .color(EditorialStyle.skyBlue), style: StrokeStyle(lineWidth: 3.5, lineCap: .round))
        // Big rounded ear
        let ear = Path(ellipseIn: CGRect(x: unit * 0.08, y: -unit * 0.24, width: unit * 0.26, height: unit * 0.34))
        ctx.fill(ear, with: .color(EditorialStyle.blush.opacity(0.65)))
        ctx.stroke(ear, with: .color(EditorialStyle.ink), lineWidth: 2.4)
        ctx.fill(Path(ellipseIn: CGRect(x: unit * 0.36, y: -unit * 0.18, width: unit * 0.075, height: unit * 0.075)), with: .color(EditorialStyle.ink))
    }

    private func drawQuadrupedLegs(ctx: inout GraphicsContext, unit: CGFloat, age: Double) {
        let stride = sin(age * 6.0) * unit * 0.07
        var legs = Path()
        for lx in [-unit * 0.32, -unit * 0.14, unit * 0.12, unit * 0.28] {
            let s = lx < 0 ? stride : -stride
            legs.move(to: CGPoint(x: lx, y: unit * 0.22))
            legs.addLine(to: CGPoint(x: lx + s, y: unit * 0.52))
        }
        ctx.stroke(legs, with: .color(EditorialStyle.ink), style: StrokeStyle(lineWidth: max(4.5, unit * 0.09), lineCap: .round))
    }

    // MARK: - 4-Point Editorial Sparkles & Comic Sound Tags

    private func drawFourPointSparkle(ctx: inout GraphicsContext, size: CGSize, mote: StardustEntity) {
        let p = mote.age / mote.lifetime
        let alpha = sin(min(1.0, p) * .pi) * 0.88
        let px = mote.x * size.width
        let py = mote.y * size.height
        let r = mote.size * CGFloat(0.70 + 0.30 * alpha)
        var sub = ctx
        sub.opacity = alpha
        sub.fill(fourPointStarPath(center: CGPoint(x: px, y: py), radius: r), with: .color(mote.color))
    }

    private func drawEditorialBubble(ctx: inout GraphicsContext, size: CGSize, bubble: SoundBubbleEntity) {
        let alpha = max(0, 1.0 - pow(bubble.age / bubble.lifetime, 1.5)) * 0.94
        let px = min(max(bubble.x * size.width, 110), size.width - 110)
        let py = max(84, bubble.y * size.height)

        var sub = ctx
        sub.opacity = alpha
        let text = Text(bubble.text)
            .font(.system(size: 24, weight: .heavy, design: .rounded))
            .foregroundColor(EditorialStyle.ink)
        let pill = Path(roundedRect: CGRect(x: px - 104, y: py - 23, width: 208, height: 46), cornerRadius: 23)
        sub.fill(pill, with: .color(EditorialStyle.cream))
        sub.stroke(pill, with: .color(EditorialStyle.ink), lineWidth: 2.8)
        sub.draw(text, at: CGPoint(x: px, y: py))
    }
}
