import SwiftUI
import EthiCore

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

    /// Warm, matte picture-book gouache palette (never glaring neon)
    private let storybookPalette: [Color] = [
        Color(red: 0.86, green: 0.45, blue: 0.42), // Soft terracotta coral
        Color(red: 0.88, green: 0.66, blue: 0.34), // Warm honey ochre
        Color(red: 0.47, green: 0.70, blue: 0.56), // Calm sage green
        Color(red: 0.45, green: 0.64, blue: 0.82), // Dusty storybook blue
        Color(red: 0.66, green: 0.53, blue: 0.77), // Soft lavender plum
        Color(red: 0.84, green: 0.56, blue: 0.65)  // Dusty rose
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

    /// Quiet moonbeam twinkle when a key is pressed in the sleeping "All Done" phase.
    public func spawnSleepyTwinkle(normX: Double) {
        let x = CGFloat(max(0.10, min(0.90, normX)))
        let y = CGFloat.random(in: 0.20...0.48)
        stardust.append(StardustEntity(
            x: x, y: y, vx: 0, vy: -0.018,
            size: 10,
            color: Color(red: 1.0, green: 0.94, blue: 0.74),
            lifetime: 1.8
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

        // Deterministic color per keyCode (consistent cause-and-effect, never random flashing)
        let baseColor = storybookPalette[Int(event.keyCode) % storybookPalette.count]
        let spawnX = CGFloat(max(0.09, min(0.91, event.normX)))
        let spawnY: CGFloat = 0.75

        // Gentle deterministic drift & unhurried hop
        let driftDir: CGFloat = (event.normX < 0.5) ? 0.045 : -0.045
        let jumpStrength: CGFloat = sensoryProfile == .calmStorybook ? -0.58 : -0.72

        let letter = JumpingLetterEntity(
            label: event.displayLabel == "SPACE" ? "★" : event.displayLabel,
            x: spawnX,
            y: spawnY,
            vx: driftDir,
            vy: jumpStrength,
            rotation: Double((Int(event.keyCode) % 9) - 4) * 1.6,
            angularVelocity: Double((Int(event.keyCode) % 5) - 2) * 5.0,
            scale: 1.0,
            squashX: 0.88,
            squashY: 1.14,
            color: baseColor,
            eyePhase: Double(event.keyCode % 7)
        )
        letters.append(letter)
        if letters.count > sensoryProfile.maxLettersOnScreen {
            letters.removeFirst(letters.count - sensoryProfile.maxLettersOnScreen)
        }

        // Calm mode uses only a couple soft golden motes instead of chaotic confetti
        spawnGentleMotes(atX: spawnX, y: spawnY - 0.04, count: sensoryProfile == .calmStorybook ? 3 : 6)

        // Update co-play parent whisper
        coPlayPrompt = CoPlayPromptEngine.prompt(for: event.effect, phase: phase, label: event.displayLabel)

        switch event.effect {
        case .letterJump, .rainbowBurst:
            break
        case .car, .fireTruck, .bus, .train:
            spawnVehicle(kind: event.effect)
            addBubble(event.effect.soundTag, x: spawnX, y: 0.56, color: baseColor)
        case .sheep:
            spawnAnimal(kind: .sheep, sizeScale: 1.05, startXOffset: 0)
            addBubble("Baaaa!", x: spawnX, y: 0.46, color: Color(red: 0.44, green: 0.66, blue: 0.52))
        case .sheepFlock:
            spawnAnimal(kind: .sheep, sizeScale: 1.10, startXOffset: -0.04)
            spawnAnimal(kind: .sheep, sizeScale: 0.80, startXOffset: -0.15)
            addBubble("Baa-Baaaa!", x: 0.5, y: 0.42, color: Color(red: 0.44, green: 0.66, blue: 0.52))
        case .cow, .duck, .dog, .cat, .frog, .lion, .elephant:
            spawnAnimal(kind: event.effect, sizeScale: 1.0, startXOffset: 0)
            addBubble(event.effect.soundTag, x: spawnX, y: 0.46, color: baseColor)
        }
    }

    public func spawnPointerSparkle(normX: CGFloat, normY: CGFloat) {
        guard stardust.count < 20 else { return }
        stardust.append(StardustEntity(
            x: normX, y: normY,
            vx: CGFloat.random(in: -0.015...0.015),
            vy: -0.025,
            size: 7,
            color: Color(red: 1.0, green: 0.94, blue: 0.72),
            lifetime: 1.2
        ))
    }

    private func addBubble(_ text: String, x: CGFloat, y: CGFloat, color: Color) {
        bubbles.append(SoundBubbleEntity(text: text, x: x, y: y, color: color))
        if bubbles.count > 3 {
            bubbles.removeFirst(bubbles.count - 3)
        }
    }

    private func spawnVehicle(kind: PlayEffectKind) {
        // Consistent gentle left-to-right movement (predictable real-world reading flow)
        let color: Color
        switch kind {
        case .fireTruck: color = Color(red: 0.80, green: 0.30, blue: 0.30)
        case .bus: color = Color(red: 0.88, green: 0.71, blue: 0.30)
        case .train: color = Color(red: 0.35, green: 0.55, blue: 0.72)
        default: color = Color(red: 0.82, green: 0.36, blue: 0.35) // Friendly storybook red car
        }

        let baseSpeed: CGFloat = kind == .car ? 0.19 : 0.16
        vehicles.append(VehicleEntity(
            kind: kind,
            x: -0.14,
            laneY: 0.86,
            direction: 1.0,
            speed: baseSpeed * CGFloat(sensoryProfile.motionSpeedScale),
            bodyColor: color
        ))
        if vehicles.count > sensoryProfile.maxVehiclesOnScreen {
            vehicles.removeFirst(vehicles.count - sensoryProfile.maxVehiclesOnScreen)
        }
    }

    private func spawnAnimal(kind: PlayEffectKind, sizeScale: CGFloat, startXOffset: CGFloat) {
        let baseY: CGFloat = kind == .sheep ? 0.71 : 0.66
        let baseSpeed: CGFloat = kind == .sheep ? 0.12 : 0.13
        animals.append(AnimalEntity(
            kind: kind,
            x: -0.08 + startXOffset,
            baseY: baseY,
            direction: 1.0,
            speed: baseSpeed * CGFloat(sensoryProfile.motionSpeedScale),
            hopFrequency: kind == .frog ? 3.2 : 2.3,
            hopHeight: kind == .frog ? 0.065 : 0.042,
            sizeScale: sizeScale,
            lifetime: 10.5
        ))
        if animals.count > sensoryProfile.maxAnimalsOnScreen {
            animals.removeFirst(animals.count - sensoryProfile.maxAnimalsOnScreen)
        }
    }

    private func spawnGentleMotes(atX x: CGFloat, y: CGFloat, count: Int) {
        for i in 0..<count {
            let angle = (Double(i) / Double(max(1, count))) * .pi + .pi
            let speed: CGFloat = 0.045
            stardust.append(StardustEntity(
                x: x, y: y,
                vx: cos(angle) * speed,
                vy: sin(angle) * speed - 0.03,
                size: CGFloat(6 + (i % 3) * 2),
                color: Color(red: 1.0, green: 0.93, blue: 0.72),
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

        // Slow motion smoothly during twilight wind-down (down to 55% pace)
        let windDownSlow = phase == .windingDown ? (1.0 - windDownProgress * 0.45) : (phase == .sleeping ? 0.35 : 1.0)
        let pace = CGFloat(sensoryProfile.motionSpeedScale * windDownSlow)
        let fdt = CGFloat(dt) * pace

        // Update gently hopping letter characters
        let gravity: CGFloat = 1.15
        let floorY: CGFloat = 0.75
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
                    letters[i].vy = -abs(letters[i].vy) * 0.55
                    letters[i].vx *= 0.80
                    letters[i].angularVelocity *= 0.60
                    letters[i].squashX = 1.16
                    letters[i].squashY = 0.86
                } else {
                    letters[i].vy = 0
                    letters[i].vx *= 0.90
                    letters[i].rotation *= 0.92
                }
            }
        }
        letters.removeAll { $0.age >= $0.lifetime }

        // Update gently rolling vehicles (cars slow to a peaceful stop while sleeping)
        for i in vehicles.indices {
            vehicles[i].age += dt
            let vehicleMove = phase == .sleeping ? CGFloat(0) : vehicles[i].speed * CGFloat(dt) * CGFloat(windDownSlow)
            vehicles[i].x += vehicles[i].direction * vehicleMove
            vehicles[i].wheelAngle += Double(vehicleMove) * 28.0
        }
        vehicles.removeAll { $0.x < -0.35 || $0.x > 1.35 || $0.age > 16.0 }

        // Update calmly hopping sheep & animals
        for i in animals.indices {
            animals[i].age += dt
            if phase != .sleeping {
                animals[i].x += animals[i].direction * animals[i].speed * CGFloat(dt) * CGFloat(windDownSlow)
            }
        }
        animals.removeAll { $0.x < -0.30 || $0.x > 1.30 || $0.age >= $0.lifetime }

        // Update floating golden stardust motes
        for i in stardust.indices {
            stardust[i].age += dt
            stardust[i].x += stardust[i].vx * CGFloat(dt)
            stardust[i].y += stardust[i].vy * CGFloat(dt)
        }
        stardust.removeAll { $0.age >= $0.lifetime }

        // Update gentle sound tags
        for i in bubbles.indices {
            bubbles[i].age += dt
            bubbles[i].y -= 0.032 * CGFloat(dt)
        }
        bubbles.removeAll { $0.age >= $0.lifetime }
    }
}

// MARK: - Dreamy Bedtime Story Canvas View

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
                        drawStorybookBackdrop(ctx: &ctx, size: size, theme: world.theme, time: world.worldTime, windDown: world.windDownProgress)

                        // Active storybook animals
                        for animal in world.animals {
                            drawAnimal(ctx: &ctx, size: size, animal: animal, isSleepy: world.phase != .storytime)
                        }

                        // Gently hopping letter characters
                        for letter in world.letters {
                            drawJumpingLetter(ctx: &ctx, size: size, letter: letter)
                        }

                        // Unhurried storybook vehicles
                        for vehicle in world.vehicles {
                            drawVehicle(ctx: &ctx, size: size, vehicle: vehicle, headlightsOff: world.phase == .sleeping)
                        }

                        // Sleeping sheep & parked car centerpiece during "All Done / Goodnight" phase
                        if world.phase == .sleeping {
                            drawGoodnightSleepingScene(ctx: &ctx, size: size, time: world.worldTime)
                        }

                        // Soft warm stardust motes
                        for mote in world.stardust {
                            drawStardustMote(ctx: &ctx, size: size, mote: mote)
                        }

                        // Soft storybook sound tags
                        for bubble in world.bubbles {
                            drawSoundBubble(ctx: &ctx, size: size, bubble: bubble)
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

                    // Warm amber bedtime low-blue-light overlay during evening hours
                    if world.isNightAmberFilterActive {
                        Color(red: 1.0, green: 0.62, blue: 0.22)
                            .opacity(0.14)
                            .blendMode(.multiply)
                            .allowsHitTesting(false)
                    }

                    // Gentle twilight curtain darkening smoothly during wind-down
                    if world.windDownProgress > 0.01 {
                        Color(red: 0.06, green: 0.07, blue: 0.16)
                            .opacity(world.windDownProgress * 0.26)
                            .allowsHitTesting(false)
                    }

                    // Calm center prompt when waiting or when goodnight/all-done arrives
                    if world.phase == .sleeping {
                        VStack(spacing: 12) {
                            Text("Goodnight, sheep. Goodnight, car.")
                                .font(.system(size: 38, weight: .bold, design: .rounded))
                                .foregroundColor(Color(red: 1.0, green: 0.96, blue: 0.86))
                                .shadow(color: Color.black.opacity(0.35), radius: 8, y: 3)
                            Text("All done for now — see you next storytime!")
                                .font(.system(size: 20, weight: .medium, design: .rounded))
                                .foregroundColor(Color(red: 0.94, green: 0.90, blue: 0.82).opacity(0.92))
                        }
                        .offset(y: -85)
                        .allowsHitTesting(false)
                    } else if world.letters.isEmpty && world.vehicles.isEmpty && world.animals.isEmpty && showParentHint {
                        VStack(spacing: 10) {
                            Text("Once upon a key...")
                                .font(.system(size: 38, weight: .bold, design: .rounded))
                                .foregroundColor(Color(red: 1.0, green: 0.96, blue: 0.88).opacity(0.92))
                                .shadow(color: Color.black.opacity(0.25), radius: 8, y: 3)
                            Text("Tap a key gently to meet hopping letters, a red car, and a fluffy sheep")
                                .font(.system(size: 18, weight: .medium, design: .rounded))
                                .foregroundColor(Color(red: 0.94, green: 0.92, blue: 0.96).opacity(0.84))
                        }
                        .offset(y: -55)
                        .allowsHitTesting(false)
                    }

                    // Subtle top HUD for parents (Co-Play Whisper + Exit/Timer badge)
                    if showParentHint {
                        VStack {
                            HStack(alignment: .top, spacing: 12) {
                                // Subtle Joint Media Engagement whisper for the parent sitting beside the toddler
                                if world.showCoPlayPrompts {
                                    HStack(spacing: 7) {
                                        Image(systemName: "bubble.left.and.bubble.right.fill")
                                            .font(.system(size: 10))
                                            .foregroundColor(Color(red: 1.0, green: 0.92, blue: 0.72).opacity(0.75))
                                        Text(world.coPlayPrompt)
                                            .font(.system(size: 11, weight: .medium, design: .rounded))
                                            .foregroundColor(Color.white.opacity(0.78))
                                            .lineLimit(2)
                                    }
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 6)
                                    .background(Color.black.opacity(0.22))
                                    .clipShape(Capsule())
                                }

                                Spacer()

                                HStack(spacing: 8) {
                                    Circle()
                                        .fill(isFullLockActive ? Color.green.opacity(0.85) : Color.orange)
                                        .frame(width: 7, height: 7)

                                    if let remaining = world.remainingSeconds {
                                        Text(formatRemaining(remaining))
                                            .font(.system(size: 11, weight: .semibold, design: .monospaced))
                                            .foregroundColor(world.phase == .windingDown ? Color(red: 1.0, green: 0.85, blue: 0.55) : Color.white.opacity(0.82))
                                        Text("·")
                                            .foregroundColor(.white.opacity(0.4))
                                    }

                                    Text("exit · ⌃⌥⌘Q · ⌃⌥⌘W sleep")
                                        .font(.system(size: 11, weight: .medium, design: .rounded))
                                        .foregroundColor(.white.opacity(0.78))

                                    if world.exitProgress > 0 {
                                        HStack(spacing: 3) {
                                            ForEach(0..<4, id: \.self) { idx in
                                                Circle()
                                                    .fill(idx < world.exitProgress ? Color.white : Color.white.opacity(0.28))
                                                    .frame(width: 5, height: 5)
                                            }
                                        }
                                    }
                                }
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(Color.black.opacity(0.24))
                                .clipShape(Capsule())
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

    // MARK: - 4 Dreamy Bedtime Story Backdrops

    private func drawStorybookBackdrop(
        ctx: inout GraphicsContext,
        size: CGSize,
        theme: StorybookTheme,
        time: Double,
        windDown: Double
    ) {
        switch theme {
        case .starryMeadow:
            drawStarryMeadowBackdrop(ctx: &ctx, size: size, time: time, windDown: windDown)
        case .sleepyClouds:
            drawSleepyCloudsBackdrop(ctx: &ctx, size: size, time: time, windDown: windDown)
        case .moonlitForest:
            drawMoonlitForestBackdrop(ctx: &ctx, size: size, time: time, windDown: windDown)
        case .quietHarbor:
            drawQuietHarborBackdrop(ctx: &ctx, size: size, time: time, windDown: windDown)
        }
    }

    private func drawStarryMeadowBackdrop(ctx: inout GraphicsContext, size: CGSize, time: Double, windDown: Double) {
        // Dreamy twilight watercolor sky (periwinkle -> dusty lavender -> warm peach-cream horizon)
        let sky = Gradient(colors: [
            Color(red: 0.16, green: 0.21, blue: 0.40),
            Color(red: 0.34, green: 0.36, blue: 0.56),
            Color(red: 0.64, green: 0.55, blue: 0.66),
            Color(red: 0.86, green: 0.74, blue: 0.68)
        ])
        ctx.fill(Path(CGRect(origin: .zero, size: size)),
                 with: .linearGradient(sky, startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height * 0.78)))

        drawGentleStars(ctx: &ctx, size: size, time: time, density: 26 + Int(windDown * 14))
        drawSmilingCrescentMoon(ctx: &ctx, center: CGPoint(x: size.width * 0.14, y: size.height * (0.17 + windDown * 0.04)), radius: min(size.width, size.height) * 0.068, isSleepy: windDown > 0.35)
        drawDreamyClouds(ctx: &ctx, size: size, time: time, tint: Color(red: 0.94, green: 0.89, blue: 0.92).opacity(0.32))

        // Back twilight hill
        var backHill = Path()
        backHill.move(to: CGPoint(x: 0, y: size.height * 0.70))
        backHill.addQuadCurve(to: CGPoint(x: size.width * 0.58, y: size.height * 0.69),
                              control: CGPoint(x: size.width * 0.28, y: size.height * 0.56))
        backHill.addQuadCurve(to: CGPoint(x: size.width, y: size.height * 0.72),
                              control: CGPoint(x: size.width * 0.84, y: size.height * 0.58))
        backHill.addLine(to: CGPoint(x: size.width, y: size.height))
        backHill.addLine(to: CGPoint(x: 0, y: size.height))
        backHill.closeSubpath()
        ctx.fill(backHill, with: .color(Color(red: 0.26, green: 0.42, blue: 0.40)))

        // Cozy little storybook cottage on the distant hill with warm glowing amber window
        let cottageX = size.width * 0.78
        let cottageY = size.height * 0.645
        let cw = min(size.width, size.height) * 0.065
        ctx.fill(Path(roundedRect: CGRect(x: cottageX - cw * 0.5, y: cottageY - cw * 0.45, width: cw, height: cw * 0.65), cornerRadius: 4),
                 with: .color(Color(red: 0.22, green: 0.27, blue: 0.34)))
        var roof = Path()
        roof.move(to: CGPoint(x: cottageX - cw * 0.65, y: cottageY - cw * 0.42))
        roof.addLine(to: CGPoint(x: cottageX, y: cottageY - cw * 0.90))
        roof.addLine(to: CGPoint(x: cottageX + cw * 0.65, y: cottageY - cw * 0.42))
        roof.closeSubpath()
        ctx.fill(roof, with: .color(Color(red: 0.44, green: 0.29, blue: 0.34)))
        // Warm amber cottage window glow
        let winRect = CGRect(x: cottageX - cw * 0.14, y: cottageY - cw * 0.26, width: cw * 0.28, height: cw * 0.26)
        ctx.fill(Path(roundedRect: winRect, cornerRadius: 3), with: .color(Color(red: 1.0, green: 0.85, blue: 0.48)))

        // Foreground velvety sage hill
        var frontHill = Path()
        frontHill.move(to: CGPoint(x: 0, y: size.height * 0.76))
        frontHill.addQuadCurve(to: CGPoint(x: size.width, y: size.height * 0.75),
                               control: CGPoint(x: size.width * 0.5, y: size.height * 0.68))
        frontHill.addLine(to: CGPoint(x: size.width, y: size.height))
        frontHill.addLine(to: CGPoint(x: 0, y: size.height))
        frontHill.closeSubpath()
        ctx.fill(frontHill, with: .color(Color(red: 0.22, green: 0.37, blue: 0.33)))

        drawQuietStorybookLane(ctx: &ctx, size: size, roadColor: Color(red: 0.24, green: 0.26, blue: 0.34), stripeColor: Color(red: 0.94, green: 0.86, blue: 0.62).opacity(0.55))
    }

    private func drawSleepyCloudsBackdrop(ctx: inout GraphicsContext, size: CGSize, time: Double, windDown: Double) {
        let sky = Gradient(colors: [
            Color(red: 0.20, green: 0.18, blue: 0.38),
            Color(red: 0.44, green: 0.35, blue: 0.56),
            Color(red: 0.76, green: 0.56, blue: 0.65),
            Color(red: 0.94, green: 0.81, blue: 0.76)
        ])
        ctx.fill(Path(CGRect(origin: .zero, size: size)),
                 with: .linearGradient(sky, startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height * 0.82)))

        drawGentleStars(ctx: &ctx, size: size, time: time, density: 28 + Int(windDown * 12))

        // Paper crescent moon gently hanging by a golden storybook thread
        let moonX = size.width * 0.18
        let moonY = size.height * 0.21 + CGFloat(sin(time * 0.7)) * 4.0
        var thread = Path()
        thread.move(to: CGPoint(x: moonX, y: 0))
        thread.addLine(to: CGPoint(x: moonX, y: moonY - min(size.width, size.height) * 0.05))
        ctx.stroke(thread, with: .color(Color(red: 1.0, green: 0.92, blue: 0.72).opacity(0.45)), lineWidth: 1.5)
        drawSmilingCrescentMoon(ctx: &ctx, center: CGPoint(x: moonX, y: moonY), radius: min(size.width, size.height) * 0.064, isSleepy: windDown > 0.35)

        // Pastel distant storybook castle silhouette resting on the clouds
        let castleX = size.width * 0.76
        let castleBaseY = size.height * 0.70
        let u = min(size.width, size.height) * 0.095
        let towerColor = Color(red: 0.37, green: 0.32, blue: 0.50).opacity(0.85)
        let spireColor = Color(red: 0.55, green: 0.41, blue: 0.58)
        for (dx, hScale) in [(-0.75, 0.82), (0.0, 1.15), (0.75, 0.85)] as [(CGFloat, CGFloat)] {
            let tx = castleX + dx * u
            let tw = u * 0.46
            let th = u * hScale
            ctx.fill(Path(roundedRect: CGRect(x: tx - tw * 0.5, y: castleBaseY - th, width: tw, height: th), cornerRadius: 4), with: .color(towerColor))
            var spire = Path()
            spire.move(to: CGPoint(x: tx - tw * 0.62, y: castleBaseY - th + 2))
            spire.addLine(to: CGPoint(x: tx, y: castleBaseY - th - u * 0.45))
            spire.addLine(to: CGPoint(x: tx + tw * 0.62, y: castleBaseY - th + 2))
            spire.closeSubpath()
            ctx.fill(spire, with: .color(spireColor))
            // Soft golden arched castle window
            ctx.fill(Path(roundedRect: CGRect(x: tx - tw * 0.14, y: castleBaseY - th * 0.62, width: tw * 0.28, height: tw * 0.36), cornerRadius: tw * 0.14),
                     with: .color(Color(red: 1.0, green: 0.88, blue: 0.56).opacity(0.92)))
        }

        // Plush pillow cloud banks across the meadow horizon
        drawDreamyClouds(ctx: &ctx, size: size, time: time, tint: Color(red: 0.98, green: 0.93, blue: 0.96).opacity(0.45))
        let bankColor1 = Color(red: 0.85, green: 0.78, blue: 0.88).opacity(0.88)
        let bankColor2 = Color(red: 0.76, green: 0.70, blue: 0.84)
        for i in 0..<8 {
            let cx = (CGFloat(i) / 7.0) * size.width
            let r = min(size.width, size.height) * (0.14 + CGFloat(i % 3) * 0.03)
            ctx.fill(Path(ellipseIn: CGRect(x: cx - r, y: size.height * 0.69 - r * 0.45, width: r * 2, height: r * 1.4)), with: .color(bankColor1))
        }
        ctx.fill(Path(CGRect(x: 0, y: size.height * 0.75, width: size.width, height: size.height * 0.25)), with: .color(bankColor2))

        drawQuietStorybookLane(ctx: &ctx, size: size, roadColor: Color(red: 0.48, green: 0.44, blue: 0.60), stripeColor: Color(red: 1.0, green: 0.93, blue: 0.76).opacity(0.60))
    }

    private func drawMoonlitForestBackdrop(ctx: inout GraphicsContext, size: CGSize, time: Double, windDown: Double) {
        let sky = Gradient(colors: [
            Color(red: 0.10, green: 0.18, blue: 0.28),
            Color(red: 0.16, green: 0.29, blue: 0.37),
            Color(red: 0.28, green: 0.44, blue: 0.47)
        ])
        ctx.fill(Path(CGRect(origin: .zero, size: size)),
                 with: .linearGradient(sky, startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height * 0.78)))

        drawGentleStars(ctx: &ctx, size: size, time: time, density: 24 + Int(windDown * 12))

        // Warm glowing full storybook moon
        let moonCenter = CGPoint(x: size.width * 0.82, y: size.height * 0.18)
        let moonR = min(size.width, size.height) * 0.072
        ctx.fill(Path(ellipseIn: CGRect(x: moonCenter.x - moonR * 1.7, y: moonCenter.y - moonR * 1.7, width: moonR * 3.4, height: moonR * 3.4)),
                 with: .color(Color(red: 1.0, green: 0.95, blue: 0.76).opacity(0.14)))
        ctx.fill(Path(ellipseIn: CGRect(x: moonCenter.x - moonR, y: moonCenter.y - moonR, width: moonR * 2, height: moonR * 2)),
                 with: .color(Color(red: 0.99, green: 0.95, blue: 0.82)))

        // Layered rounded storybook pine trees
        let pinePositions: [(x: CGFloat, scale: CGFloat, shade: Color)] = [
            (0.08, 1.05, Color(red: 0.13, green: 0.28, blue: 0.28)),
            (0.18, 0.82, Color(red: 0.16, green: 0.33, blue: 0.31)),
            (0.32, 0.72, Color(red: 0.14, green: 0.30, blue: 0.29)),
            (0.66, 0.78, Color(red: 0.15, green: 0.31, blue: 0.30)),
            (0.84, 0.96, Color(red: 0.13, green: 0.28, blue: 0.28)),
            (0.94, 1.12, Color(red: 0.11, green: 0.24, blue: 0.25))
        ]
        for tree in pinePositions {
            let tx = tree.x * size.width
            let baseY = size.height * 0.76
            let th = min(size.width, size.height) * 0.24 * tree.scale
            let tw = th * 0.56
            // Trunk
            ctx.fill(Path(CGRect(x: tx - tw * 0.08, y: baseY - th * 0.18, width: tw * 0.16, height: th * 0.22)),
                     with: .color(Color(red: 0.24, green: 0.20, blue: 0.18)))
            // Soft 3-tier rounded pine silhouette
            for tier in 0..<3 {
                let tierY = baseY - th * (0.20 + CGFloat(tier) * 0.26)
                let tierW = tw * (1.0 - CGFloat(tier) * 0.22)
                var tri = Path()
                tri.move(to: CGPoint(x: tx, y: tierY - th * 0.34))
                tri.addQuadCurve(to: CGPoint(x: tx + tierW * 0.5, y: tierY), control: CGPoint(x: tx + tierW * 0.32, y: tierY - th * 0.12))
                tri.addLine(to: CGPoint(x: tx - tierW * 0.5, y: tierY))
                tri.addQuadCurve(to: CGPoint(x: tx, y: tierY - th * 0.34), control: CGPoint(x: tx - tierW * 0.32, y: tierY - th * 0.12))
                tri.closeSubpath()
                ctx.fill(tri, with: .color(tree.shade))
            }
        }

        // Slow drifting warm lantern fireflies
        for f in 0..<12 {
            let seed = Double(f) * 1.73
            let fx = (0.08 + 0.84 * (0.5 + 0.5 * sin(time * 0.18 + seed))) * size.width
            let fy = (0.48 + 0.24 * (0.5 + 0.5 * cos(time * 0.24 + seed * 1.3))) * size.height
            let glow = 0.30 + 0.45 * (0.5 + 0.5 * sin(time * 1.1 + seed * 2.0))
            ctx.fill(Path(ellipseIn: CGRect(x: fx - 7, y: fy - 7, width: 14, height: 14)),
                     with: .color(Color(red: 1.0, green: 0.90, blue: 0.48).opacity(glow * 0.35)))
            ctx.fill(Path(ellipseIn: CGRect(x: fx - 2.5, y: fy - 2.5, width: 5, height: 5)),
                     with: .color(Color(red: 1.0, green: 0.96, blue: 0.72).opacity(glow)))
        }

        // Mossy meadow floor
        var meadow = Path()
        meadow.move(to: CGPoint(x: 0, y: size.height * 0.76))
        meadow.addQuadCurve(to: CGPoint(x: size.width, y: size.height * 0.76), control: CGPoint(x: size.width * 0.5, y: size.height * 0.71))
        meadow.addLine(to: CGPoint(x: size.width, y: size.height))
        meadow.addLine(to: CGPoint(x: 0, y: size.height))
        meadow.closeSubpath()
        ctx.fill(meadow, with: .color(Color(red: 0.18, green: 0.33, blue: 0.28)))

        drawQuietStorybookLane(ctx: &ctx, size: size, roadColor: Color(red: 0.26, green: 0.25, blue: 0.27), stripeColor: Color(red: 0.96, green: 0.88, blue: 0.65).opacity(0.45))
    }

    private func drawQuietHarborBackdrop(ctx: inout GraphicsContext, size: CGSize, time: Double, windDown: Double) {
        let sky = Gradient(colors: [
            Color(red: 0.18, green: 0.25, blue: 0.42),
            Color(red: 0.42, green: 0.45, blue: 0.60),
            Color(red: 0.82, green: 0.66, blue: 0.60),
            Color(red: 0.94, green: 0.79, blue: 0.66)
        ])
        ctx.fill(Path(CGRect(origin: .zero, size: size)),
                 with: .linearGradient(sky, startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height * 0.68)))

        drawGentleStars(ctx: &ctx, size: size, time: time, density: 20 + Int(windDown * 12))
        drawSmilingCrescentMoon(ctx: &ctx, center: CGPoint(x: size.width * 0.16, y: size.height * 0.16), radius: min(size.width, size.height) * 0.06, isSleepy: windDown > 0.35)

        // Calm twilight harbor ocean
        let seaTop = size.height * 0.62
        let seaGrad = Gradient(colors: [
            Color(red: 0.24, green: 0.38, blue: 0.52),
            Color(red: 0.18, green: 0.30, blue: 0.44)
        ])
        ctx.fill(Path(CGRect(x: 0, y: seaTop, width: size.width, height: size.height * 0.20)),
                 with: .linearGradient(seaGrad, startPoint: CGPoint(x: 0, y: seaTop), endPoint: CGPoint(x: 0, y: size.height * 0.82)))

        // Slow gentle breathing moon reflections on water
        for row in 0..<4 {
            let ry = seaTop + CGFloat(row + 1) * size.height * 0.032
            let rw = size.width * (0.09 - CGFloat(row) * 0.014) + CGFloat(sin(time * 0.9 + Double(row))) * 8
            ctx.fill(Path(roundedRect: CGRect(x: size.width * 0.16 - rw * 0.5, y: ry, width: rw, height: 3.5), cornerRadius: 2),
                     with: .color(Color(red: 1.0, green: 0.94, blue: 0.78).opacity(0.32)))
        }

        // Cozy red-and-cream lighthouse on right rocky headland with steady warm glow (never flashing)
        let lhX = size.width * 0.84
        let lhBaseY = size.height * 0.71
        let u = min(size.width, size.height) * 0.09
        // Soft steady lantern halo
        ctx.fill(Path(ellipseIn: CGRect(x: lhX - u * 0.95, y: lhBaseY - u * 1.65 - u * 0.95, width: u * 1.9, height: u * 1.9)),
                 with: .color(Color(red: 1.0, green: 0.92, blue: 0.62).opacity(0.22)))
        // Tower body
        var tower = Path()
        tower.move(to: CGPoint(x: lhX - u * 0.26, y: lhBaseY))
        tower.addLine(to: CGPoint(x: lhX - u * 0.17, y: lhBaseY - u * 1.5))
        tower.addLine(to: CGPoint(x: lhX + u * 0.17, y: lhBaseY - u * 1.5))
        tower.addLine(to: CGPoint(x: lhX + u * 0.26, y: lhBaseY))
        tower.closeSubpath()
        ctx.fill(tower, with: .color(Color(red: 0.95, green: 0.92, blue: 0.86)))
        // Red stripes
        ctx.fill(Path(CGRect(x: lhX - u * 0.22, y: lhBaseY - u * 0.55, width: u * 0.44, height: u * 0.24)), with: .color(Color(red: 0.78, green: 0.30, blue: 0.30)))
        ctx.fill(Path(CGRect(x: lhX - u * 0.19, y: lhBaseY - u * 1.15, width: u * 0.38, height: u * 0.22)), with: .color(Color(red: 0.78, green: 0.30, blue: 0.30)))
        // Warm lantern room
        ctx.fill(Path(roundedRect: CGRect(x: lhX - u * 0.14, y: lhBaseY - u * 1.78, width: u * 0.28, height: u * 0.28), cornerRadius: 4),
                 with: .color(Color(red: 1.0, green: 0.90, blue: 0.54)))

        // Coastal grassy headland
        var shore = Path()
        shore.move(to: CGPoint(x: 0, y: size.height * 0.76))
        shore.addQuadCurve(to: CGPoint(x: size.width, y: size.height * 0.72), control: CGPoint(x: size.width * 0.65, y: size.height * 0.75))
        shore.addLine(to: CGPoint(x: size.width, y: size.height))
        shore.addLine(to: CGPoint(x: 0, y: size.height))
        shore.closeSubpath()
        ctx.fill(shore, with: .color(Color(red: 0.25, green: 0.40, blue: 0.36)))

        drawQuietStorybookLane(ctx: &ctx, size: size, roadColor: Color(red: 0.29, green: 0.31, blue: 0.37), stripeColor: Color(red: 0.96, green: 0.89, blue: 0.68).opacity(0.50))
    }

    // MARK: - Shared Storybook Scenery Helpers

    private func drawGentleStars(ctx: inout GraphicsContext, size: CGSize, time: Double, density: Int) {
        for i in 0..<density {
            // Deterministic starfield positions
            let sx = CGFloat(((i * 73 + 19) % 94) + 3) / 100.0 * size.width
            let sy = CGFloat(((i * 41 + 11) % 48) + 4) / 100.0 * size.height
            let r = CGFloat(1.4 + Double(i % 3) * 0.8)
            // Very slow, calm breathing luminance (never jarring strobe)
            let breath = 0.35 + 0.45 * (0.5 + 0.5 * sin(time * 0.65 + Double(i) * 1.4))
            ctx.fill(Path(ellipseIn: CGRect(x: sx - r, y: sy - r, width: r * 2, height: r * 2)),
                     with: .color(Color(red: 1.0, green: 0.96, blue: 0.84).opacity(breath)))
        }
    }

    private func drawSmilingCrescentMoon(ctx: inout GraphicsContext, center: CGPoint, radius: CGFloat, isSleepy: Bool) {
        // Soft warm moon glow
        ctx.fill(Path(ellipseIn: CGRect(x: center.x - radius * 1.75, y: center.y - radius * 1.75, width: radius * 3.5, height: radius * 3.5)),
                 with: .color(Color(red: 1.0, green: 0.94, blue: 0.72).opacity(0.14)))

        // Warm cream moon disc
        let moonColor = Color(red: 0.99, green: 0.94, blue: 0.76)
        ctx.fill(Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)),
                 with: .color(moonColor))

        // Gentle face (peaceful closed sleeping eyes during wind-down!)
        let faceColor = Color(red: 0.45, green: 0.38, blue: 0.28)
        if isSleepy {
            for sign in [-1.0, 1.0] {
                var eye = Path()
                eye.addArc(center: CGPoint(x: center.x + CGFloat(sign) * radius * 0.28, y: center.y - radius * 0.08),
                           radius: radius * 0.12, startAngle: .degrees(15), endAngle: .degrees(165), clockwise: false)
                ctx.stroke(eye, with: .color(faceColor), style: StrokeStyle(lineWidth: max(2, radius * 0.055), lineCap: .round))
            }
        } else {
            let er = radius * 0.085
            for sign in [-1.0, 1.0] {
                let ex = center.x + CGFloat(sign) * radius * 0.28
                ctx.fill(Path(ellipseIn: CGRect(x: ex - er, y: center.y - radius * 0.14 - er, width: er * 2, height: er * 2)),
                         with: .color(faceColor))
            }
        }

        var smile = Path()
        smile.addArc(center: CGPoint(x: center.x, y: center.y + radius * 0.08),
                     radius: radius * 0.24, startAngle: .degrees(20), endAngle: .degrees(160), clockwise: false)
        ctx.stroke(smile, with: .color(faceColor), style: StrokeStyle(lineWidth: max(2, radius * 0.055), lineCap: .round))
    }

    private func drawDreamyClouds(ctx: inout GraphicsContext, size: CGSize, time: Double, tint: Color) {
        let clouds: [(offset: Double, y: CGFloat, scale: CGFloat, speed: Double)] = [
            (0.18, 0.20, 1.0, 0.0045),
            (0.62, 0.14, 1.2, 0.0032),
            (0.88, 0.27, 0.85, 0.0052)
        ]
        for c in clouds {
            let wrapped = (c.offset + time * c.speed).truncatingRemainder(dividingBy: 1.3) - 0.15
            let cx = CGFloat(wrapped) * size.width
            let cy = c.y * size.height
            let r = min(size.width, size.height) * 0.044 * c.scale
            ctx.fill(Path(ellipseIn: CGRect(x: cx - r * 1.4, y: cy - r * 0.6, width: r * 1.6, height: r * 1.2)), with: .color(tint))
            ctx.fill(Path(ellipseIn: CGRect(x: cx - r * 0.5, y: cy - r * 1.0, width: r * 1.8, height: r * 1.6)), with: .color(tint))
            ctx.fill(Path(ellipseIn: CGRect(x: cx + r * 0.5, y: cy - r * 0.55, width: r * 1.4, height: r * 1.15)), with: .color(tint))
        }
    }

    private func drawQuietStorybookLane(ctx: inout GraphicsContext, size: CGSize, roadColor: Color, stripeColor: Color) {
        let roadTop = size.height * 0.81
        let roadHeight = size.height * 0.13
        ctx.fill(Path(CGRect(x: 0, y: roadTop, width: size.width, height: roadHeight)), with: .color(roadColor))

        var stripe = Path()
        stripe.move(to: CGPoint(x: 0, y: roadTop + roadHeight * 0.5))
        stripe.addLine(to: CGPoint(x: size.width, y: roadTop + roadHeight * 0.5))
        ctx.stroke(stripe, with: .color(stripeColor),
                   style: StrokeStyle(lineWidth: max(3, size.height * 0.006), lineCap: .round, dash: [24, 24]))
    }

    // MARK: - Goodnight / "All Done" Sleeping Scene

    private func drawGoodnightSleepingScene(ctx: inout GraphicsContext, size: CGSize, time: Double) {
        let unit = min(size.width, size.height) * 0.13

        // Cozy sleeping sheep curled up on the meadow hill
        var sheepCtx = ctx
        let sx = size.width * 0.38
        let sy = size.height * 0.72
        sheepCtx.translateBy(x: sx, y: sy)
        drawFluffySheep(ctx: &sheepCtx, unit: unit, age: time * 0.2, isSleeping: true)

        // Gentle floating "z z z" rising slowly above the sleeping sheep
        for i in 0..<3 {
            let phase = (time * 0.35 + Double(i) * 0.33).truncatingRemainder(dividingBy: 1.0)
            let zx = sx + unit * (0.55 + CGFloat(phase) * 0.35)
            let zy = sy - unit * (0.28 + CGFloat(phase) * 0.75)
            let alpha = sin(phase * .pi) * 0.85
            var zCtx = ctx
            zCtx.opacity = alpha
            let zText = Text("z")
                .font(.system(size: 18 + CGFloat(i) * 5, weight: .bold, design: .rounded))
                .foregroundColor(Color(red: 1.0, green: 0.96, blue: 0.84))
            zCtx.draw(zText, at: CGPoint(x: zx, y: zy))
        }

        // Parked sleeping toy car resting quietly on the lane with dimmed headlights
        let parkedCar = VehicleEntity(
            kind: .car,
            x: 0.64,
            laneY: 0.86,
            direction: 1.0,
            speed: 0,
            bodyColor: Color(red: 0.74, green: 0.35, blue: 0.35),
            age: 0,
            wheelAngle: 0
        )
        drawVehicle(ctx: &ctx, size: size, vehicle: parkedCar, headlightsOff: true)
    }

    // MARK: - Calm Jumping Letter Character

    private func drawJumpingLetter(ctx: inout GraphicsContext, size: CGSize, letter: JumpingLetterEntity) {
        let fadeStart = letter.lifetime - 0.9
        let alpha = letter.age > fadeStart ? max(0, 1.0 - (letter.age - fadeStart) / 0.9) : 1.0

        let px = letter.x * size.width
        let py = letter.y * size.height
        let unit = min(size.width, size.height) * 0.108 * letter.scale

        var sub = ctx
        sub.opacity = alpha
        sub.translateBy(x: px, y: py)
        sub.rotate(by: .degrees(letter.rotation))
        sub.scaleBy(x: letter.squashX, y: letter.squashY)

        // Gentle swinging arms & feet (calm storybook motion, never jittery)
        let sway = sin(letter.age * 5.0 + letter.eyePhase) * unit * 0.08
        let limbColor = Color(red: 0.24, green: 0.23, blue: 0.30)
        var limbs = Path()
        limbs.move(to: CGPoint(x: -unit * 0.42, y: 0))
        limbs.addQuadCurve(to: CGPoint(x: -unit * 0.66, y: -unit * 0.10 + sway),
                           control: CGPoint(x: -unit * 0.54, y: unit * 0.05))
        limbs.move(to: CGPoint(x: unit * 0.42, y: 0))
        limbs.addQuadCurve(to: CGPoint(x: unit * 0.66, y: -unit * 0.10 - sway),
                           control: CGPoint(x: unit * 0.54, y: unit * 0.05))
        limbs.move(to: CGPoint(x: -unit * 0.17, y: unit * 0.42))
        limbs.addLine(to: CGPoint(x: -unit * 0.22, y: unit * 0.64 + sway * 0.4))
        limbs.move(to: CGPoint(x: unit * 0.17, y: unit * 0.42))
        limbs.addLine(to: CGPoint(x: unit * 0.22, y: unit * 0.64 - sway * 0.4))
        sub.stroke(limbs, with: .color(limbColor), style: StrokeStyle(lineWidth: max(3.5, unit * 0.068), lineCap: .round))

        // Warm matte wooden-block style letter character
        let bodyRect = CGRect(x: -unit * 0.52, y: -unit * 0.52, width: unit * 1.04, height: unit * 1.04)
        let badge = Path(roundedRect: bodyRect, cornerRadius: unit * 0.28)
        sub.fill(badge, with: .color(letter.color))
        sub.stroke(badge, with: .color(Color(red: 0.99, green: 0.96, blue: 0.90)), style: StrokeStyle(lineWidth: max(3.5, unit * 0.058)))

        let fontSize = letter.label.count > 1 ? unit * 0.40 : unit * 0.64
        let text = Text(letter.label)
            .font(.system(size: fontSize, weight: .bold, design: .rounded))
            .foregroundColor(Color(red: 0.99, green: 0.97, blue: 0.93))
        sub.draw(text, at: CGPoint(x: 0, y: unit * 0.08))

        // Friendly storybook eyes perched gently on top
        let eyeY = -unit * 0.44
        let eyeSpacing = unit * 0.17
        let eyeR = unit * 0.135
        let pupilR = eyeR * 0.45
        for sign in [-1.0, 1.0] {
            let ex = CGFloat(sign) * eyeSpacing
            let eRect = CGRect(x: ex - eyeR, y: eyeY - eyeR, width: eyeR * 2, height: eyeR * 2)
            sub.fill(Path(ellipseIn: eRect), with: .color(Color(red: 0.99, green: 0.97, blue: 0.93)))
            sub.stroke(Path(ellipseIn: eRect), with: .color(limbColor), lineWidth: max(1.8, unit * 0.022))
            let pRect = CGRect(x: ex - pupilR, y: eyeY - pupilR, width: pupilR * 2, height: pupilR * 2)
            sub.fill(Path(ellipseIn: pRect), with: .color(limbColor))
        }

        var mouth = Path()
        mouth.addArc(center: CGPoint(x: 0, y: -unit * 0.30), radius: unit * 0.09,
                     startAngle: .degrees(15), endAngle: .degrees(165), clockwise: false)
        sub.stroke(mouth, with: .color(limbColor), style: StrokeStyle(lineWidth: max(2, unit * 0.028), lineCap: .round))
    }

    // MARK: - Calm Storybook Vehicles

    private func drawVehicle(ctx: inout GraphicsContext, size: CGSize, vehicle: VehicleEntity, headlightsOff: Bool) {
        let px = vehicle.x * size.width
        let gentleRock = headlightsOff ? 0 : CGFloat(sin(vehicle.age * 7.0)) * 2.0
        let py = vehicle.laneY * size.height + gentleRock
        let unit = min(size.width, size.height) * 0.145
        let creamOutline = Color(red: 0.98, green: 0.95, blue: 0.88)

        var sub = ctx
        sub.translateBy(x: px, y: py)
        if vehicle.direction < 0 {
            sub.scaleBy(x: -1, y: 1)
        }

        // Soft warm headlight beam on the twilight lane (turns off when sleeping)
        if !headlightsOff {
            var beam = Path()
            beam.move(to: CGPoint(x: unit * 0.62, y: -unit * 0.08))
            beam.addLine(to: CGPoint(x: unit * 1.45, y: -unit * 0.28))
            beam.addLine(to: CGPoint(x: unit * 1.45, y: unit * 0.22))
            beam.closeSubpath()
            sub.fill(beam, with: .color(Color(red: 1.0, green: 0.93, blue: 0.64).opacity(0.18)))
        }

        switch vehicle.kind {
        case .fireTruck:
            let body = Path(roundedRect: CGRect(x: -unit * 0.72, y: -unit * 0.42, width: unit * 1.44, height: unit * 0.58), cornerRadius: unit * 0.12)
            sub.fill(body, with: .color(vehicle.bodyColor))
            sub.stroke(body, with: .color(creamOutline), lineWidth: 2.5)
            sub.fill(Path(CGRect(x: -unit * 0.70, y: -unit * 0.08, width: unit * 1.40, height: unit * 0.08)), with: .color(creamOutline))
            sub.fill(Path(roundedRect: CGRect(x: -unit * 0.62, y: -unit * 0.54, width: unit * 0.84, height: unit * 0.10), cornerRadius: 4),
                     with: .color(Color(red: 0.84, green: 0.82, blue: 0.78)))
            sub.fill(Path(roundedRect: CGRect(x: unit * 0.25, y: -unit * 0.34, width: unit * 0.38, height: unit * 0.22), cornerRadius: 6),
                     with: .color(Color(red: 0.98, green: 0.91, blue: 0.68)))
            // Steady warm golden lantern (NO harsh flashing strobe!)
            sub.fill(Path(ellipseIn: CGRect(x: unit * 0.34, y: -unit * 0.54, width: unit * 0.16, height: unit * 0.14)),
                     with: .color(Color(red: 1.0, green: 0.88, blue: 0.48)))

        case .bus:
            let body = Path(roundedRect: CGRect(x: -unit * 0.78, y: -unit * 0.46, width: unit * 1.56, height: unit * 0.62), cornerRadius: unit * 0.14)
            sub.fill(body, with: .color(vehicle.bodyColor))
            sub.stroke(body, with: .color(creamOutline), lineWidth: 2.5)
            for w in 0..<4 {
                let wx = -unit * 0.64 + CGFloat(w) * unit * 0.34
                sub.fill(Path(roundedRect: CGRect(x: wx, y: -unit * 0.36, width: unit * 0.25, height: unit * 0.22), cornerRadius: 5),
                         with: .color(Color(red: 0.98, green: 0.92, blue: 0.72)))
            }
            sub.fill(Path(CGRect(x: -unit * 0.76, y: -unit * 0.05, width: unit * 1.52, height: unit * 0.06)), with: .color(Color(white: 0.24)))

        case .train:
            let boiler = Path(roundedRect: CGRect(x: -unit * 0.65, y: -unit * 0.38, width: unit * 1.32, height: unit * 0.52), cornerRadius: unit * 0.12)
            sub.fill(boiler, with: .color(vehicle.bodyColor))
            let cab = Path(roundedRect: CGRect(x: -unit * 0.65, y: -unit * 0.62, width: unit * 0.52, height: unit * 0.45), cornerRadius: unit * 0.08)
            sub.fill(cab, with: .color(Color(red: 0.80, green: 0.35, blue: 0.34)))
            sub.fill(Path(roundedRect: CGRect(x: unit * 0.28, y: -unit * 0.64, width: unit * 0.18, height: unit * 0.28), cornerRadius: 4),
                     with: .color(Color(white: 0.24)))
            sub.fill(Path(roundedRect: CGRect(x: -unit * 0.55, y: -unit * 0.52, width: unit * 0.32, height: unit * 0.20), cornerRadius: 4),
                     with: .color(Color(red: 1.0, green: 0.92, blue: 0.66)))

        default:
            // Friendly rounded wooden-toy car
            let lower = Path(roundedRect: CGRect(x: -unit * 0.68, y: -unit * 0.26, width: unit * 1.36, height: unit * 0.42), cornerRadius: unit * 0.16)
            sub.fill(lower, with: .color(vehicle.bodyColor))
            sub.stroke(lower, with: .color(creamOutline), lineWidth: 2.5)

            var roof = Path()
            roof.move(to: CGPoint(x: -unit * 0.40, y: -unit * 0.24))
            roof.addQuadCurve(to: CGPoint(x: unit * 0.34, y: -unit * 0.24),
                              control: CGPoint(x: -unit * 0.03, y: -unit * 0.70))
            roof.closeSubpath()
            sub.fill(roof, with: .color(vehicle.bodyColor))
            sub.stroke(roof, with: .color(creamOutline), lineWidth: 2.5)

            var win = Path()
            win.move(to: CGPoint(x: -unit * 0.28, y: -unit * 0.26))
            win.addQuadCurve(to: CGPoint(x: unit * 0.24, y: -unit * 0.26),
                             control: CGPoint(x: -unit * 0.02, y: -unit * 0.56))
            win.closeSubpath()
            sub.fill(win, with: .color(Color(red: 0.98, green: 0.92, blue: 0.74)))

            sub.fill(Path(ellipseIn: CGRect(x: unit * 0.54, y: -unit * 0.16, width: unit * 0.15, height: unit * 0.13)),
                     with: .color(headlightsOff ? Color(white: 0.55) : Color(red: 1.0, green: 0.93, blue: 0.58)))
        }

        // Gently turning wheels
        let wheelR = unit * 0.175
        for wx in [-unit * 0.40, unit * 0.40] {
            let center = CGPoint(x: wx, y: unit * 0.16)
            sub.fill(Path(ellipseIn: CGRect(x: center.x - wheelR, y: center.y - wheelR, width: wheelR * 2, height: wheelR * 2)),
                     with: .color(Color(red: 0.20, green: 0.21, blue: 0.26)))
            sub.fill(Path(ellipseIn: CGRect(x: center.x - wheelR * 0.46, y: center.y - wheelR * 0.46, width: wheelR * 0.92, height: wheelR * 0.92)),
                     with: .color(creamOutline))
            var spoke = Path()
            spoke.move(to: CGPoint(x: center.x + cos(vehicle.wheelAngle) * wheelR * 0.44,
                                   y: center.y + sin(vehicle.wheelAngle) * wheelR * 0.44))
            spoke.addLine(to: CGPoint(x: center.x - cos(vehicle.wheelAngle) * wheelR * 0.44,
                                      y: center.y - sin(vehicle.wheelAngle) * wheelR * 0.44))
            sub.stroke(spoke, with: .color(Color(white: 0.42)), lineWidth: 2.0)
        }
    }

    // MARK: - Fluffy Sheep & Gentle Animals

    private func drawAnimal(ctx: inout GraphicsContext, size: CGSize, animal: AnimalEntity, isSleepy: Bool) {
        let hopPhase = abs(sin(animal.age * animal.hopFrequency))
        let hopAmp = isSleepy ? animal.hopHeight * 0.45 : animal.hopHeight
        let px = animal.x * size.width
        let py = (animal.baseY - CGFloat(hopPhase) * hopAmp) * size.height
        let unit = min(size.width, size.height) * 0.12 * animal.sizeScale

        var sub = ctx
        sub.translateBy(x: px, y: py)

        if animal.kind == .sheep || animal.kind == .sheepFlock {
            if animal.direction < 0 { sub.scaleBy(x: -1, y: 1) }
            drawFluffySheep(ctx: &sub, unit: unit, age: animal.age, isSleeping: isSleepy)
        } else {
            let wobble = sin(animal.age * 4.5) * 4.5
            sub.rotate(by: .degrees(wobble))
            let badgeR = unit * 0.60
            sub.fill(Path(ellipseIn: CGRect(x: -badgeR, y: -badgeR, width: badgeR * 2, height: badgeR * 2)),
                     with: .color(Color(red: 0.99, green: 0.96, blue: 0.90).opacity(0.92)))
            sub.stroke(Path(ellipseIn: CGRect(x: -badgeR, y: -badgeR, width: badgeR * 2, height: badgeR * 2)),
                       with: .color(Color(red: 0.88, green: 0.72, blue: 0.44)), lineWidth: 3)

            let emoji: String
            switch animal.kind {
            case .cow: emoji = "🐮"
            case .duck: emoji = "🦆"
            case .dog: emoji = "🐶"
            case .cat: emoji = "🐱"
            case .frog: emoji = "🐸"
            case .lion: emoji = "🦁"
            case .elephant: emoji = "🐘"
            default: emoji = "🐑"
            }
            sub.draw(Text(emoji).font(.system(size: unit * 0.82)), at: .zero)
        }
    }

    private func drawFluffySheep(ctx: inout GraphicsContext, unit: CGFloat, age: Double, isSleeping: Bool) {
        let darkWool = Color(red: 0.24, green: 0.22, blue: 0.28)
        let woolWhite = Color(red: 0.98, green: 0.96, blue: 0.91)
        let woolOutline = Color(red: 0.78, green: 0.76, blue: 0.74)

        // Legs tuck gently when sleeping
        if !isSleeping {
            let stride = sin(age * 6.5) * unit * 0.08
            var legs = Path()
            for lx in [-unit * 0.30, -unit * 0.12, unit * 0.14, unit * 0.30] {
                let s = lx < 0 ? stride : -stride
                legs.move(to: CGPoint(x: lx, y: unit * 0.24))
                legs.addLine(to: CGPoint(x: lx + s, y: unit * 0.54))
            }
            ctx.stroke(legs, with: .color(darkWool), style: StrokeStyle(lineWidth: max(4.5, unit * 0.095), lineCap: .round))
        }

        let puffs: [(x: CGFloat, y: CGFloat, r: CGFloat)] = [
            (-0.36, 0.04, 0.26), (-0.22, -0.22, 0.28), (0.04, -0.26, 0.30),
            (0.28, -0.16, 0.27), (0.32, 0.10, 0.25), (0.04, 0.18, 0.28),
            (-0.20, 0.16, 0.26), (0.0, 0.0, 0.34)
        ]
        for p in puffs {
            let rect = CGRect(x: (p.x - p.r) * unit, y: (p.y - p.r) * unit, width: p.r * 2 * unit, height: p.r * 2 * unit)
            ctx.fill(Path(ellipseIn: rect), with: .color(woolOutline))
        }
        for p in puffs {
            let r = p.r * 0.92
            let rect = CGRect(x: (p.x - r) * unit, y: (p.y - r) * unit, width: r * 2 * unit, height: r * 2 * unit)
            ctx.fill(Path(ellipseIn: rect), with: .color(woolWhite))
        }

        let headX = unit * 0.45
        let headY = isSleeping ? unit * 0.02 : -unit * 0.08

        ctx.fill(Path(ellipseIn: CGRect(x: headX - unit * 0.25, y: headY - unit * 0.09, width: unit * 0.21, height: unit * 0.11)), with: .color(darkWool))
        ctx.fill(Path(ellipseIn: CGRect(x: headX + unit * 0.12, y: headY - unit * 0.09, width: unit * 0.21, height: unit * 0.11)), with: .color(darkWool))
        ctx.fill(Path(ellipseIn: CGRect(x: headX - unit * 0.20, y: headY - unit * 0.22, width: unit * 0.40, height: unit * 0.43)), with: .color(darkWool))
        ctx.fill(Path(ellipseIn: CGRect(x: headX - unit * 0.14, y: headY - unit * 0.29, width: unit * 0.26, height: unit * 0.15)), with: .color(woolWhite))

        if isSleeping {
            // Closed happy sleeping eyes
            for ex in [headX - unit * 0.06, headX + unit * 0.09] {
                var closedEye = Path()
                closedEye.addArc(center: CGPoint(x: ex, y: headY - unit * 0.02),
                                 radius: unit * 0.048, startAngle: .degrees(15), endAngle: .degrees(165), clockwise: false)
                ctx.stroke(closedEye, with: .color(woolWhite), style: StrokeStyle(lineWidth: max(1.8, unit * 0.025), lineCap: .round))
            }
        } else {
            for ex in [headX - unit * 0.06, headX + unit * 0.09] {
                ctx.fill(Path(ellipseIn: CGRect(x: ex - unit * 0.052, y: headY - unit * 0.07, width: unit * 0.104, height: unit * 0.104)), with: .color(woolWhite))
                ctx.fill(Path(ellipseIn: CGRect(x: ex - unit * 0.024, y: headY - unit * 0.04, width: unit * 0.048, height: unit * 0.048)), with: .color(.black))
            }
        }

        var smile = Path()
        smile.addArc(center: CGPoint(x: headX + unit * 0.02, y: headY + unit * 0.08),
                     radius: unit * 0.065, startAngle: .degrees(15), endAngle: .degrees(165), clockwise: false)
        ctx.stroke(smile, with: .color(Color(red: 0.96, green: 0.72, blue: 0.74)),
                   style: StrokeStyle(lineWidth: max(1.8, unit * 0.028), lineCap: .round))
    }

    // MARK: - Soft Stardust Motes & Sound Bubbles

    private func drawStardustMote(ctx: inout GraphicsContext, size: CGSize, mote: StardustEntity) {
        let p = mote.age / mote.lifetime
        let alpha = sin(min(1.0, p) * .pi) * 0.78
        let px = mote.x * size.width
        let py = mote.y * size.height
        let r = mote.size * CGFloat(0.75 + 0.25 * alpha)
        var sub = ctx
        sub.opacity = alpha
        sub.fill(Path(ellipseIn: CGRect(x: px - r, y: py - r, width: r * 2, height: r * 2)),
                 with: .color(mote.color.opacity(0.35)))
        sub.fill(Path(ellipseIn: CGRect(x: px - r * 0.45, y: py - r * 0.45, width: r * 0.9, height: r * 0.9)),
                 with: .color(mote.color))
    }

    private func drawSoundBubble(ctx: inout GraphicsContext, size: CGSize, bubble: SoundBubbleEntity) {
        let alpha = max(0, 1.0 - pow(bubble.age / bubble.lifetime, 1.5)) * 0.90
        let px = min(max(bubble.x * size.width, 110), size.width - 110)
        let py = max(84, bubble.y * size.height)

        var sub = ctx
        sub.opacity = alpha
        let text = Text(bubble.text)
            .font(.system(size: 26, weight: .bold, design: .rounded))
            .foregroundColor(bubble.color)
        let pill = Path(roundedRect: CGRect(x: px - 108, y: py - 24, width: 216, height: 48), cornerRadius: 24)
        sub.fill(pill, with: .color(Color(red: 0.99, green: 0.96, blue: 0.90).opacity(0.92)))
        sub.stroke(pill, with: .color(bubble.color.opacity(0.75)), lineWidth: 2.5)
        sub.draw(text, at: CGPoint(x: px, y: py))
    }
}
