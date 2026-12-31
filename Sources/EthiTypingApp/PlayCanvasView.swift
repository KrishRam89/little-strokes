import SwiftUI
import EthiCore

// MARK: - Animated World Entities

public struct JumpingLetterEntity: Identifiable {
    public let id = UUID()
    public let label: String
    public var x: CGFloat // 0...1 normalized screen width
    public var y: CGFloat // 0...1 normalized screen height (0 = top, 1 = bottom)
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
    public let lifetime: Double = 4.6
    public var bounceCount: Int = 0
    public let eyePhase: Double
}

public struct VehicleEntity: Identifiable {
    public let id = UUID()
    public let kind: PlayEffectKind // .car, .fireTruck, .bus, .train
    public var x: CGFloat // normalized (-0.2 ... 1.2)
    public let laneY: CGFloat // normalized road lane height
    public let direction: CGFloat // +1 left->right, -1 right->left
    public let speed: CGFloat
    public let bodyColor: Color
    public var age: Double = 0
    public var wheelAngle: Double = 0
    public let soundTag: String
}

public struct AnimalEntity: Identifiable {
    public let id = UUID()
    public let kind: PlayEffectKind // .sheep, .cow, .duck, .dog, .cat, .frog, .lion, .elephant
    public var x: CGFloat
    public var baseY: CGFloat
    public let direction: CGFloat
    public let speed: CGFloat
    public let hopFrequency: Double
    public let hopHeight: CGFloat
    public let sizeScale: CGFloat
    public var age: Double = 0
    public let lifetime: Double
    public let soundTag: String
}

public struct ParticleEntity: Identifiable {
    public let id = UUID()
    public var x: CGFloat
    public var y: CGFloat
    public var vx: CGFloat
    public var vy: CGFloat
    public let size: CGFloat
    public let color: Color
    public let isStar: Bool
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
    public let lifetime: Double = 1.5
}

// MARK: - 60fps World Controller (shared by Live Play & Replay!)

@MainActor
public final class PlayWorldController: ObservableObject {
    @Published public var letters: [JumpingLetterEntity] = []
    @Published public var vehicles: [VehicleEntity] = []
    @Published public var animals: [AnimalEntity] = []
    @Published public var particles: [ParticleEntity] = []
    @Published public var bubbles: [SoundBubbleEntity] = []
    @Published public var rainbowFlash: Double = 0
    @Published public var worldTime: Double = 0
    @Published public var exitProgress: Int = 0

    private let palette: [Color] = [
        Color(red: 1.00, green: 0.36, blue: 0.36),
        Color(red: 1.00, green: 0.62, blue: 0.14),
        Color(red: 0.98, green: 0.80, blue: 0.12),
        Color(red: 0.24, green: 0.78, blue: 0.45),
        Color(red: 0.18, green: 0.68, blue: 0.96),
        Color(red: 0.56, green: 0.38, blue: 0.96),
        Color(red: 0.96, green: 0.36, blue: 0.72)
    ]

    private let carColors: [Color] = [
        Color(red: 0.95, green: 0.24, blue: 0.28),
        Color(red: 0.15, green: 0.60, blue: 0.98),
        Color(red: 0.20, green: 0.78, blue: 0.44),
        Color(red: 0.98, green: 0.55, blue: 0.12),
        Color(red: 0.68, green: 0.32, blue: 0.95)
    ]

    private var colorCursor: Int = 0
    private var lastTickDate: Date = Date()

    public init() {}

    public func reset() {
        letters.removeAll()
        vehicles.removeAll()
        animals.removeAll()
        particles.removeAll()
        bubbles.removeAll()
        rainbowFlash = 0
        exitProgress = 0
        lastTickDate = Date()
    }

    public func spawnEvent(_ event: KeystrokeEvent) {
        let baseColor = palette[colorCursor % palette.count]
        let accentColor = palette[(colorCursor + 2) % palette.count]
        colorCursor += 1

        // 1. ALWAYS spawn a playful jumping letter character!
        let spawnX = CGFloat(max(0.08, min(0.92, event.normX)))
        let spawnY: CGFloat = 0.76
        let vx = CGFloat.random(in: -0.18...0.18)
        let vy = CGFloat.random(in: -0.95 ... -0.68)

        let letter = JumpingLetterEntity(
            label: event.displayLabel == "SPACE" ? "★" : event.displayLabel,
            x: spawnX,
            y: spawnY,
            vx: vx,
            vy: vy,
            rotation: Double.random(in: -14...14),
            angularVelocity: Double.random(in: -65...65),
            scale: event.simultaneousKeys >= 2 ? 1.25 : 1.0,
            squashX: 0.78,
            squashY: 1.28,
            color: baseColor,
            accentColor: accentColor,
            eyePhase: Double.random(in: 0...6.28)
        )
        letters.append(letter)
        if letters.count > 26 {
            letters.removeFirst(letters.count - 26)
        }

        // Launch sparkles
        spawnParticles(atX: spawnX, y: spawnY - 0.04, count: event.simultaneousKeys >= 2 ? 16 : 9, baseColor: baseColor)

        // 2. Spawn special cars, sheep, animals, or rainbows!
        switch event.effect {
        case .letterJump:
            break
        case .car, .fireTruck, .bus, .train:
            spawnVehicle(kind: event.effect)
            bubbles.append(SoundBubbleEntity(text: event.effect.soundTag, x: spawnX, y: 0.56, color: baseColor))
        case .sheep:
            spawnAnimal(kind: .sheep, sizeScale: 1.05, startXOffset: 0)
            bubbles.append(SoundBubbleEntity(text: "BAAAA!", x: spawnX, y: 0.44, color: Color(red: 0.25, green: 0.65, blue: 0.35)))
        case .sheepFlock:
            spawnAnimal(kind: .sheep, sizeScale: 1.15, startXOffset: -0.05)
            spawnAnimal(kind: .sheep, sizeScale: 0.80, startXOffset: -0.15)
            spawnAnimal(kind: .sheep, sizeScale: 0.72, startXOffset: -0.23)
            bubbles.append(SoundBubbleEntity(text: "BAA-BAA-BAAAA!", x: 0.5, y: 0.36, color: Color(red: 0.22, green: 0.68, blue: 0.38)))
        case .cow, .duck, .dog, .cat, .frog, .lion, .elephant:
            spawnAnimal(kind: event.effect, sizeScale: 1.05, startXOffset: 0)
            bubbles.append(SoundBubbleEntity(text: event.effect.soundTag, x: spawnX, y: 0.42, color: baseColor))
        case .rainbowBurst:
            rainbowFlash = 1.0
            spawnParticles(atX: 0.5, y: 0.45, count: 28, baseColor: baseColor)
            bubbles.append(SoundBubbleEntity(text: "RAINBOW!", x: 0.5, y: 0.34, color: Color.purple))
        }

        if bubbles.count > 8 {
            bubbles.removeFirst(bubbles.count - 8)
        }
    }

    public func spawnPointerSparkle(normX: CGFloat, normY: CGFloat) {
        let color = palette[colorCursor % palette.count]
        colorCursor += 1
        spawnParticles(atX: normX, y: normY, count: 5, baseColor: color)
    }

    public func spawnRainbowCelebration() {
        rainbowFlash = 1.0
        spawnParticles(atX: 0.5, y: 0.5, count: 20, baseColor: .orange)
    }

    private func spawnVehicle(kind: PlayEffectKind) {
        let dir: CGFloat = Bool.random() ? 1.0 : -1.0
        let startX: CGFloat = dir > 0 ? -0.14 : 1.14
        let lane: CGFloat = dir > 0 ? 0.87 : 0.82
        let speed: CGFloat = kind == .car ? 0.36 : (kind == .fireTruck ? 0.33 : 0.25)
        let color: Color
        switch kind {
        case .fireTruck: color = Color(red: 0.92, green: 0.16, blue: 0.18)
        case .bus: color = Color(red: 0.99, green: 0.78, blue: 0.12)
        case .train: color = Color(red: 0.18, green: 0.56, blue: 0.88)
        default: color = carColors[colorCursor % carColors.count]
        }

        vehicles.append(VehicleEntity(
            kind: kind,
            x: startX,
            laneY: lane,
            direction: dir,
            speed: speed,
            bodyColor: color,
            soundTag: kind.soundTag
        ))
        if vehicles.count > 8 {
            vehicles.removeFirst(vehicles.count - 8)
        }
    }

    private func spawnAnimal(kind: PlayEffectKind, sizeScale: CGFloat, startXOffset: CGFloat) {
        let dir: CGFloat = Bool.random() ? 1.0 : -1.0
        let startX: CGFloat = dir > 0 ? (-0.08 + startXOffset) : (1.08 - startXOffset)
        let baseY: CGFloat = kind == .sheep ? CGFloat.random(in: 0.68...0.76) : CGFloat.random(in: 0.55...0.74)
        animals.append(AnimalEntity(
            kind: kind,
            x: startX,
            baseY: baseY,
            direction: dir,
            speed: CGFloat.random(in: 0.15...0.24),
            hopFrequency: kind == .frog ? 5.2 : 3.6,
            hopHeight: kind == .frog ? 0.11 : 0.065,
            sizeScale: sizeScale,
            lifetime: 7.5,
            soundTag: kind.soundTag
        ))
        if animals.count > 12 {
            animals.removeFirst(animals.count - 12)
        }
    }

    private func spawnParticles(atX x: CGFloat, y: CGFloat, count: Int, baseColor: Color) {
        for i in 0..<count {
            let angle = Double.random(in: 0...(2 * .pi))
            let speed = CGFloat.random(in: 0.08...0.36)
            let pColor = i % 2 == 0 ? baseColor : palette[(colorCursor + i) % palette.count]
            particles.append(ParticleEntity(
                x: x,
                y: y,
                vx: cos(angle) * speed,
                vy: sin(angle) * speed - 0.12,
                size: CGFloat.random(in: 7...18),
                color: pColor,
                isStar: i % 3 == 0,
                lifetime: Double.random(in: 0.75...1.45)
            ))
        }
        if particles.count > 140 {
            particles.removeFirst(particles.count - 140)
        }
    }

    public func tick(now: Date) {
        let rawDt = now.timeIntervalSince(lastTickDate)
        lastTickDate = now
        let dt = min(0.05, max(0.001, rawDt))
        let fdt = CGFloat(dt)
        worldTime += dt

        if rainbowFlash > 0 {
            rainbowFlash = max(0, rainbowFlash - dt * 0.45)
        }

        // Update jumping letters with lively gravity & squash/stretch bounce
        let gravity: CGFloat = 1.65
        let floorY: CGFloat = 0.76
        for i in letters.indices {
            letters[i].age += dt
            letters[i].vy += gravity * fdt
            letters[i].x += letters[i].vx * fdt
            letters[i].y += letters[i].vy * fdt
            letters[i].rotation += letters[i].angularVelocity * dt

            // Softly return squash-and-stretch to 1.0
            letters[i].squashX += (1.0 - letters[i].squashX) * min(1.0, fdt * 11.0)
            letters[i].squashY += (1.0 - letters[i].squashY) * min(1.0, fdt * 11.0)

            // Bounce off left/right screen edges
            if letters[i].x < 0.06 {
                letters[i].x = 0.06
                letters[i].vx = abs(letters[i].vx) * 0.85
            } else if letters[i].x > 0.94 {
                letters[i].x = 0.94
                letters[i].vx = -abs(letters[i].vx) * 0.85
            }

            // Bounce joyfully on the grassy hills!
            if letters[i].y > floorY {
                letters[i].y = floorY
                if abs(letters[i].vy) > 0.14 {
                    letters[i].vy = -abs(letters[i].vy) * 0.66
                    letters[i].vx *= 0.88
                    letters[i].angularVelocity *= 0.72
                    letters[i].squashX = 1.30
                    letters[i].squashY = 0.74
                    letters[i].bounceCount += 1
                } else {
                    // Little idle hop-wiggle on the grass
                    letters[i].vy = -0.24
                    letters[i].squashX = 0.88
                    letters[i].squashY = 1.15
                }
            }
        }
        letters.removeAll { $0.age >= $0.lifetime }

        // Update driving cars, fire trucks, buses, trains
        for i in vehicles.indices {
            vehicles[i].age += dt
            vehicles[i].x += vehicles[i].direction * vehicles[i].speed * fdt
            vehicles[i].wheelAngle += Double(vehicles[i].direction) * dt * 11.0
        }
        vehicles.removeAll { $0.x < -0.35 || $0.x > 1.35 || $0.age > 9.0 }

        // Update bouncing sheep & animals
        for i in animals.indices {
            animals[i].age += dt
            animals[i].x += animals[i].direction * animals[i].speed * fdt
        }
        animals.removeAll { $0.x < -0.30 || $0.x > 1.30 || $0.age >= $0.lifetime }

        // Update confetti/sparkles
        for i in particles.indices {
            particles[i].age += dt
            particles[i].vy += 0.45 * fdt
            particles[i].x += particles[i].vx * fdt
            particles[i].y += particles[i].vy * fdt
        }
        particles.removeAll { $0.age >= $0.lifetime }

        // Update floating sound bubbles
        for i in bubbles.indices {
            bubbles[i].age += dt
            bubbles[i].y -= 0.055 * fdt
        }
        bubbles.removeAll { $0.age >= $0.lifetime }
    }
}

// MARK: - Play Canvas View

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
                        drawSkyAndSun(ctx: &ctx, size: size, time: world.worldTime)
                        if world.rainbowFlash > 0.01 {
                            drawRainbow(ctx: &ctx, size: size, opacity: world.rainbowFlash)
                        }
                        drawClouds(ctx: &ctx, size: size, time: world.worldTime)
                        drawHillsAndRoad(ctx: &ctx, size: size)

                        // Animals on the meadow hills
                        for animal in world.animals {
                            drawAnimal(ctx: &ctx, size: size, animal: animal)
                        }

                        // Jumping letter characters!
                        for letter in world.letters {
                            drawJumpingLetter(ctx: &ctx, size: size, letter: letter)
                        }

                        // Zooming cars, fire trucks, buses, trains on the road
                        for vehicle in world.vehicles {
                            drawVehicle(ctx: &ctx, size: size, vehicle: vehicle)
                        }

                        // Confetti & sparkle bursts
                        for particle in world.particles {
                            drawParticle(ctx: &ctx, size: size, particle: particle)
                        }

                        // Floating comic sound tags ("BAAAA!", "VROOM!", "QUACK!")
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

                    // Subtle welcome prompt when screen is calm
                    if world.letters.isEmpty && world.vehicles.isEmpty && world.animals.isEmpty && showParentHint {
                        VStack(spacing: 12) {
                            Text("Press any keys!")
                                .font(.system(size: 46, weight: .heavy, design: .rounded))
                                .foregroundColor(.white)
                                .shadow(color: Color.black.opacity(0.18), radius: 8, y: 4)
                            Text("Letters jump · Cars zoom · Sheep go Baaaa!")
                                .font(.system(size: 22, weight: .semibold, design: .rounded))
                                .foregroundColor(.white.opacity(0.92))
                                .shadow(color: Color.black.opacity(0.15), radius: 4, y: 2)
                        }
                        .offset(y: -40)
                        .allowsHitTesting(false)
                    }

                    // Discrete corner hint for parents so they can ALWAYS exit effortlessly
                    if showParentHint {
                        VStack {
                            HStack {
                                Spacer()
                                HStack(spacing: 8) {
                                    Circle()
                                        .fill(isFullLockActive ? Color.green : Color.orange)
                                        .frame(width: 7, height: 7)
                                    Text("Parent exit: type \"exit\" or ⌃⌥⌘Q")
                                        .font(.system(size: 11, weight: .medium, design: .rounded))
                                        .foregroundColor(.white.opacity(0.82))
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
                                .background(Color.black.opacity(0.22))
                                .clipShape(Capsule())
                                .padding(14)
                            }
                            Spacer()
                        }
                        .allowsHitTesting(false)
                    }
                }
            }
        }
    }

    // MARK: - Scenery Drawing

    private func drawSkyAndSun(ctx: inout GraphicsContext, size: CGSize, time: Double) {
        let skyGradient = Gradient(colors: [
            Color(red: 0.42, green: 0.78, blue: 0.99),
            Color(red: 0.68, green: 0.90, blue: 1.00),
            Color(red: 0.95, green: 0.98, blue: 0.88)
        ])
        ctx.fill(
            Path(CGRect(origin: .zero, size: size)),
            with: .linearGradient(skyGradient, startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height * 0.78))
        )

        // Smiling animated sun in top-left
        let sunCenter = CGPoint(x: size.width * 0.11, y: size.height * 0.14)
        let sunR = min(size.width, size.height) * 0.068

        // Rotating rays
        for r in 0..<12 {
            let angle = (Double(r) / 12.0) * .pi * 2.0 + time * 0.25
            let p1 = CGPoint(x: sunCenter.x + cos(angle) * sunR * 1.18, y: sunCenter.y + sin(angle) * sunR * 1.18)
            let p2 = CGPoint(x: sunCenter.x + cos(angle) * sunR * 1.55, y: sunCenter.y + sin(angle) * sunR * 1.55)
            var ray = Path()
            ray.move(to: p1)
            ray.addLine(to: p2)
            ctx.stroke(ray, with: .color(Color(red: 1.0, green: 0.86, blue: 0.25).opacity(0.85)),
                       style: StrokeStyle(lineWidth: max(4, sunR * 0.14), lineCap: .round))
        }

        let sunRect = CGRect(x: sunCenter.x - sunR, y: sunCenter.y - sunR, width: sunR * 2, height: sunR * 2)
        ctx.fill(Path(ellipseIn: sunRect), with: .color(Color(red: 1.0, green: 0.85, blue: 0.20)))

        // Cute smiling sun face
        let eyeOffset = sunR * 0.30
        let eyeR = sunR * 0.10
        ctx.fill(Path(ellipseIn: CGRect(x: sunCenter.x - eyeOffset - eyeR, y: sunCenter.y - sunR * 0.14 - eyeR, width: eyeR * 2, height: eyeR * 2)),
                 with: .color(Color(red: 0.35, green: 0.22, blue: 0.05)))
        ctx.fill(Path(ellipseIn: CGRect(x: sunCenter.x + eyeOffset - eyeR, y: sunCenter.y - sunR * 0.14 - eyeR, width: eyeR * 2, height: eyeR * 2)),
                 with: .color(Color(red: 0.35, green: 0.22, blue: 0.05)))
        var smile = Path()
        smile.addArc(center: CGPoint(x: sunCenter.x, y: sunCenter.y + sunR * 0.04),
                     radius: sunR * 0.32, startAngle: .degrees(20), endAngle: .degrees(160), clockwise: false)
        ctx.stroke(smile, with: .color(Color(red: 0.35, green: 0.22, blue: 0.05)),
                   style: StrokeStyle(lineWidth: max(2.5, sunR * 0.07), lineCap: .round))
    }

    private func drawRainbow(ctx: inout GraphicsContext, size: CGSize, opacity: Double) {
        let colors: [Color] = [.red, .orange, .yellow, .green, .blue, .purple]
        let center = CGPoint(x: size.width * 0.5, y: size.height * 0.78)
        let baseR = min(size.width, size.height) * 0.62
        let bandW = min(size.width, size.height) * 0.032

        for (i, color) in colors.enumerated() {
            let r = baseR - CGFloat(i) * bandW
            var arc = Path()
            arc.addArc(center: center, radius: r, startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false)
            ctx.stroke(arc, with: .color(color.opacity(opacity * 0.55)),
                       style: StrokeStyle(lineWidth: bandW + 1, lineCap: .round))
        }
    }

    private func drawClouds(ctx: inout GraphicsContext, size: CGSize, time: Double) {
        let cloudDefs: [(offset: Double, y: CGFloat, scale: CGFloat, speed: Double)] = [
            (0.15, 0.16, 1.0, 0.012),
            (0.55, 0.11, 1.25, 0.009),
            (0.85, 0.22, 0.85, 0.015)
        ]
        for c in cloudDefs {
            let wrapped = (c.offset + time * c.speed).truncatingRemainder(dividingBy: 1.3) - 0.15
            let cx = CGFloat(wrapped) * size.width
            let cy = c.y * size.height
            let r = min(size.width, size.height) * 0.042 * c.scale
            let cloudColor = Color.white.opacity(0.86)
            ctx.fill(Path(ellipseIn: CGRect(x: cx - r * 1.4, y: cy - r * 0.6, width: r * 1.6, height: r * 1.2)), with: .color(cloudColor))
            ctx.fill(Path(ellipseIn: CGRect(x: cx - r * 0.5, y: cy - r * 1.0, width: r * 1.8, height: r * 1.6)), with: .color(cloudColor))
            ctx.fill(Path(ellipseIn: CGRect(x: cx + r * 0.5, y: cy - r * 0.55, width: r * 1.4, height: r * 1.15)), with: .color(cloudColor))
        }
    }

    private func drawHillsAndRoad(ctx: inout GraphicsContext, size: CGSize) {
        // Back rolling green hill
        var backHill = Path()
        backHill.move(to: CGPoint(x: 0, y: size.height * 0.72))
        backHill.addQuadCurve(to: CGPoint(x: size.width * 0.55, y: size.height * 0.70),
                              control: CGPoint(x: size.width * 0.25, y: size.height * 0.58))
        backHill.addQuadCurve(to: CGPoint(x: size.width, y: size.height * 0.74),
                              control: CGPoint(x: size.width * 0.82, y: size.height * 0.60))
        backHill.addLine(to: CGPoint(x: size.width, y: size.height))
        backHill.addLine(to: CGPoint(x: 0, y: size.height))
        backHill.closeSubpath()
        ctx.fill(backHill, with: .color(Color(red: 0.48, green: 0.82, blue: 0.40)))

        // Foreground vibrant meadow
        var frontHill = Path()
        frontHill.move(to: CGPoint(x: 0, y: size.height * 0.77))
        frontHill.addQuadCurve(to: CGPoint(x: size.width, y: size.height * 0.76),
                               control: CGPoint(x: size.width * 0.5, y: size.height * 0.69))
        frontHill.addLine(to: CGPoint(x: size.width, y: size.height))
        frontHill.addLine(to: CGPoint(x: 0, y: size.height))
        frontHill.closeSubpath()
        ctx.fill(frontHill, with: .color(Color(red: 0.36, green: 0.75, blue: 0.32)))

        // Friendly toy road for cars, fire trucks, buses & trains!
        let roadTop = size.height * 0.81
        let roadHeight = size.height * 0.135
        ctx.fill(Path(CGRect(x: 0, y: roadTop, width: size.width, height: roadHeight)),
                 with: .color(Color(red: 0.28, green: 0.31, blue: 0.36)))

        // Dashed sunny road stripe
        var stripe = Path()
        stripe.move(to: CGPoint(x: 0, y: roadTop + roadHeight * 0.5))
        stripe.addLine(to: CGPoint(x: size.width, y: roadTop + roadHeight * 0.5))
        ctx.stroke(stripe, with: .color(Color(red: 1.0, green: 0.84, blue: 0.24).opacity(0.9)),
                   style: StrokeStyle(lineWidth: max(4, size.height * 0.008), lineCap: .round, dash: [28, 24]))
    }

    // MARK: - Jumping Letter Character!

    private func drawJumpingLetter(ctx: inout GraphicsContext, size: CGSize, letter: JumpingLetterEntity) {
        let fadeStart = letter.lifetime - 0.7
        let alpha = letter.age > fadeStart ? max(0, 1.0 - (letter.age - fadeStart) / 0.7) : 1.0

        let px = letter.x * size.width
        let py = letter.y * size.height
        let unit = min(size.width, size.height) * 0.115 * letter.scale

        var sub = ctx
        sub.opacity = alpha
        sub.translateBy(x: px, y: py)
        sub.rotate(by: .degrees(letter.rotation))
        sub.scaleBy(x: letter.squashX, y: letter.squashY)

        // Little kicking cartoon legs & arms!
        let kick = sin(letter.age * 16.0 + letter.eyePhase) * unit * 0.18
        let limbColor = Color(red: 0.18, green: 0.18, blue: 0.24)
        var limbs = Path()
        // Left arm
        limbs.move(to: CGPoint(x: -unit * 0.42, y: 0))
        limbs.addQuadCurve(to: CGPoint(x: -unit * 0.72, y: -unit * 0.18 + kick),
                           control: CGPoint(x: -unit * 0.58, y: unit * 0.05))
        // Right arm
        limbs.move(to: CGPoint(x: unit * 0.42, y: 0))
        limbs.addQuadCurve(to: CGPoint(x: unit * 0.72, y: -unit * 0.18 - kick),
                           control: CGPoint(x: unit * 0.58, y: unit * 0.05))
        // Left leg
        limbs.move(to: CGPoint(x: -unit * 0.18, y: unit * 0.42))
        limbs.addLine(to: CGPoint(x: -unit * 0.26, y: unit * 0.70 + kick * 0.6))
        // Right leg
        limbs.move(to: CGPoint(x: unit * 0.18, y: unit * 0.42))
        limbs.addLine(to: CGPoint(x: unit * 0.26, y: unit * 0.70 - kick * 0.6))
        sub.stroke(limbs, with: .color(limbColor), style: StrokeStyle(lineWidth: max(4, unit * 0.075), lineCap: .round))

        // Rounded vibrant character badge body
        let bodyRect = CGRect(x: -unit * 0.54, y: -unit * 0.54, width: unit * 1.08, height: unit * 1.08)
        let badge = Path(roundedRect: bodyRect, cornerRadius: unit * 0.30)
        sub.fill(badge, with: .color(letter.color))
        sub.stroke(badge, with: .color(.white), style: StrokeStyle(lineWidth: max(4, unit * 0.065)))

        // Big chunky letter on the character
        let fontSize = letter.label.count > 1 ? unit * 0.42 : unit * 0.68
        let text = Text(letter.label)
            .font(.system(size: fontSize, weight: .black, design: .rounded))
            .foregroundColor(.white)
        sub.draw(text, at: CGPoint(x: 0, y: unit * 0.07))

        // Cute googly cartoon eyes perched on top of the character!
        let eyeY = -unit * 0.46
        let eyeSpacing = unit * 0.18
        let eyeR = unit * 0.15
        let pupilR = eyeR * 0.48
        let lookX = CGFloat(cos(letter.age * 4.0 + letter.eyePhase)) * eyeR * 0.22
        let lookY = CGFloat(sin(letter.age * 3.0 + letter.eyePhase)) * eyeR * 0.18

        for sign in [-1.0, 1.0] {
            let ex = CGFloat(sign) * eyeSpacing
            let eRect = CGRect(x: ex - eyeR, y: eyeY - eyeR, width: eyeR * 2, height: eyeR * 2)
            sub.fill(Path(ellipseIn: eRect), with: .color(.white))
            sub.stroke(Path(ellipseIn: eRect), with: .color(limbColor), lineWidth: max(2, unit * 0.025))
            let pRect = CGRect(x: ex + lookX - pupilR, y: eyeY + lookY - pupilR, width: pupilR * 2, height: pupilR * 2)
            sub.fill(Path(ellipseIn: pRect), with: .color(limbColor))
        }

        // Cute little smile below the eyes
        var mouth = Path()
        mouth.addArc(center: CGPoint(x: 0, y: -unit * 0.31), radius: unit * 0.10,
                     startAngle: .degrees(15), endAngle: .degrees(165), clockwise: false)
        sub.stroke(mouth, with: .color(limbColor), style: StrokeStyle(lineWidth: max(2, unit * 0.03), lineCap: .round))
    }

    // MARK: - Vehicles (Cars, Fire Trucks, Buses, Trains!)

    private func drawVehicle(ctx: inout GraphicsContext, size: CGSize, vehicle: VehicleEntity) {
        let px = vehicle.x * size.width
        let bounce = CGFloat(sin(vehicle.age * 16.0)) * 3.5
        let py = vehicle.laneY * size.height + bounce
        let unit = min(size.width, size.height) * 0.15

        var sub = ctx
        sub.translateBy(x: px, y: py)
        if vehicle.direction < 0 {
            sub.scaleBy(x: -1, y: 1)
        }

        // Cute puffing exhaust clouds behind vehicle
        for puff in 0..<3 {
            let phase = (vehicle.age * 2.2 + Double(puff) * 0.33).truncatingRemainder(dividingBy: 1.0)
            let puffX = -unit * (0.72 + CGFloat(phase) * 0.55)
            let puffY = unit * (0.05 - CGFloat(phase) * 0.35)
            let puffR = unit * (0.07 + CGFloat(phase) * 0.12)
            sub.fill(
                Path(ellipseIn: CGRect(x: puffX - puffR, y: puffY - puffR, width: puffR * 2, height: puffR * 2)),
                with: .color(Color.white.opacity(0.65 * (1.0 - phase)))
            )
        }

        switch vehicle.kind {
        case .fireTruck:
            // Fire engine body
            let body = Path(roundedRect: CGRect(x: -unit * 0.72, y: -unit * 0.42, width: unit * 1.44, height: unit * 0.58), cornerRadius: unit * 0.12)
            sub.fill(body, with: .color(vehicle.bodyColor))
            sub.stroke(body, with: .color(.white), lineWidth: 3)
            // White stripe & silver ladder
            sub.fill(Path(CGRect(x: -unit * 0.70, y: -unit * 0.08, width: unit * 1.40, height: unit * 0.09)), with: .color(.white))
            sub.fill(Path(roundedRect: CGRect(x: -unit * 0.62, y: -unit * 0.56, width: unit * 0.85, height: unit * 0.11), cornerRadius: 4),
                     with: .color(Color(white: 0.85)))
            // Cab window
            sub.fill(Path(roundedRect: CGRect(x: unit * 0.25, y: -unit * 0.34, width: unit * 0.38, height: unit * 0.22), cornerRadius: 6),
                     with: .color(Color(red: 0.72, green: 0.92, blue: 1.0)))
            // Flashing blue/red siren beacon
            let flashOn = Int(vehicle.age * 10) % 2 == 0
            sub.fill(Path(ellipseIn: CGRect(x: unit * 0.34, y: -unit * 0.55, width: unit * 0.18, height: unit * 0.15)),
                     with: .color(flashOn ? .yellow : .cyan))

        case .bus:
            // Cheerful yellow school bus
            let body = Path(roundedRect: CGRect(x: -unit * 0.78, y: -unit * 0.46, width: unit * 1.56, height: unit * 0.62), cornerRadius: unit * 0.14)
            sub.fill(body, with: .color(vehicle.bodyColor))
            sub.stroke(body, with: .color(.white), lineWidth: 3)
            // 4 sunny bus windows
            for w in 0..<4 {
                let wx = -unit * 0.64 + CGFloat(w) * unit * 0.34
                sub.fill(Path(roundedRect: CGRect(x: wx, y: -unit * 0.36, width: unit * 0.25, height: unit * 0.22), cornerRadius: 5),
                         with: .color(Color(red: 0.74, green: 0.93, blue: 1.0)))
            }
            // Black bus stripe
            sub.fill(Path(CGRect(x: -unit * 0.76, y: -unit * 0.05, width: unit * 1.52, height: unit * 0.07)), with: .color(Color(white: 0.2)))

        case .train:
            // Steam locomotive
            let boiler = Path(roundedRect: CGRect(x: -unit * 0.65, y: -unit * 0.38, width: unit * 1.32, height: unit * 0.52), cornerRadius: unit * 0.12)
            sub.fill(boiler, with: .color(vehicle.bodyColor))
            let cab = Path(roundedRect: CGRect(x: -unit * 0.65, y: -unit * 0.62, width: unit * 0.52, height: unit * 0.45), cornerRadius: unit * 0.08)
            sub.fill(cab, with: .color(Color(red: 0.95, green: 0.30, blue: 0.25)))
            // Smokestack
            sub.fill(Path(roundedRect: CGRect(x: unit * 0.28, y: -unit * 0.64, width: unit * 0.18, height: unit * 0.28), cornerRadius: 4),
                     with: .color(Color(white: 0.22)))
            // Cab window
            sub.fill(Path(roundedRect: CGRect(x: -unit * 0.55, y: -unit * 0.52, width: unit * 0.32, height: unit * 0.20), cornerRadius: 4),
                     with: .color(Color(red: 1.0, green: 0.94, blue: 0.65)))

        default:
            // Adorable rounded toy car!
            let lower = Path(roundedRect: CGRect(x: -unit * 0.68, y: -unit * 0.26, width: unit * 1.36, height: unit * 0.42), cornerRadius: unit * 0.16)
            sub.fill(lower, with: .color(vehicle.bodyColor))
            sub.stroke(lower, with: .color(.white), lineWidth: 3)

            // Curved roof cabin
            var roof = Path()
            roof.move(to: CGPoint(x: -unit * 0.40, y: -unit * 0.24))
            roof.addQuadCurve(to: CGPoint(x: unit * 0.34, y: -unit * 0.24),
                              control: CGPoint(x: -unit * 0.03, y: -unit * 0.72))
            roof.closeSubpath()
            sub.fill(roof, with: .color(vehicle.bodyColor))
            sub.stroke(roof, with: .color(.white), lineWidth: 3)

            // Bright sky-blue window
            var win = Path()
            win.move(to: CGPoint(x: -unit * 0.28, y: -unit * 0.26))
            win.addQuadCurve(to: CGPoint(x: unit * 0.24, y: -unit * 0.26),
                             control: CGPoint(x: -unit * 0.02, y: -unit * 0.58))
            win.closeSubpath()
            sub.fill(win, with: .color(Color(red: 0.78, green: 0.95, blue: 1.0)))

            // Bright headlight
            sub.fill(Path(ellipseIn: CGRect(x: unit * 0.54, y: -unit * 0.16, width: unit * 0.16, height: unit * 0.14)),
                     with: .color(Color(red: 1.0, green: 0.95, blue: 0.45)))
        }

        // Spinning wheels
        let wheelR = unit * 0.18
        for wx in [-unit * 0.40, unit * 0.40] {
            let center = CGPoint(x: wx, y: unit * 0.16)
            sub.fill(Path(ellipseIn: CGRect(x: center.x - wheelR, y: center.y - wheelR, width: wheelR * 2, height: wheelR * 2)),
                     with: .color(Color(white: 0.16)))
            sub.fill(Path(ellipseIn: CGRect(x: center.x - wheelR * 0.48, y: center.y - wheelR * 0.48, width: wheelR * 0.96, height: wheelR * 0.96)),
                     with: .color(Color(white: 0.88)))
            // Rotating spoke line
            var spoke = Path()
            spoke.move(to: CGPoint(x: center.x + cos(vehicle.wheelAngle) * wheelR * 0.45,
                                   y: center.y + sin(vehicle.wheelAngle) * wheelR * 0.45))
            spoke.addLine(to: CGPoint(x: center.x - cos(vehicle.wheelAngle) * wheelR * 0.45,
                                      y: center.y - sin(vehicle.wheelAngle) * wheelR * 0.45))
            sub.stroke(spoke, with: .color(Color(white: 0.35)), lineWidth: 2.5)
        }
    }

    // MARK: - Fluffy Sheep & Playful Animals!

    private func drawAnimal(ctx: inout GraphicsContext, size: CGSize, animal: AnimalEntity) {
        let hopPhase = abs(sin(animal.age * animal.hopFrequency))
        let px = animal.x * size.width
        let py = (animal.baseY - CGFloat(hopPhase) * animal.hopHeight) * size.height
        let unit = min(size.width, size.height) * 0.125 * animal.sizeScale

        var sub = ctx
        sub.translateBy(x: px, y: py)

        if animal.kind == .sheep || animal.kind == .sheepFlock {
            if animal.direction < 0 {
                sub.scaleBy(x: -1, y: 1)
            }
            drawFluffySheep(ctx: &sub, unit: unit, age: animal.age)
        } else {
            // Expressive giant hopping animal character
            let wobble = sin(animal.age * 9.0) * 8.0
            sub.rotate(by: .degrees(wobble))
            let badgeR = unit * 0.62
            sub.fill(Path(ellipseIn: CGRect(x: -badgeR, y: -badgeR, width: badgeR * 2, height: badgeR * 2)),
                     with: .color(Color.white.opacity(0.88)))
            sub.stroke(Path(ellipseIn: CGRect(x: -badgeR, y: -badgeR, width: badgeR * 2, height: badgeR * 2)),
                       with: .color(Color(red: 1.0, green: 0.72, blue: 0.25)), lineWidth: 4)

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
            sub.draw(Text(emoji).font(.system(size: unit * 0.85)), at: .zero)
        }
    }

    private func drawFluffySheep(ctx: inout GraphicsContext, unit: CGFloat, age: Double) {
        let darkWool = Color(red: 0.22, green: 0.20, blue: 0.24)
        let woolWhite = Color(red: 0.99, green: 0.98, blue: 0.95)
        let woolOutline = Color(red: 0.82, green: 0.80, blue: 0.76)

        // Little bouncing legs
        let stride = sin(age * 11.0) * unit * 0.10
        var legs = Path()
        for lx in [-unit * 0.30, -unit * 0.12, unit * 0.14, unit * 0.30] {
            let s = lx < 0 ? stride : -stride
            legs.move(to: CGPoint(x: lx, y: unit * 0.24))
            legs.addLine(to: CGPoint(x: lx + s, y: unit * 0.56))
        }
        ctx.stroke(legs, with: .color(darkWool), style: StrokeStyle(lineWidth: max(5, unit * 0.10), lineCap: .round))

        // Fluffy cloud-scallop wool body!
        let puffs: [(x: CGFloat, y: CGFloat, r: CGFloat)] = [
            (-0.36, 0.04, 0.26),
            (-0.22, -0.22, 0.28),
            (0.04, -0.26, 0.30),
            (0.28, -0.16, 0.27),
            (0.32, 0.10, 0.25),
            (0.04, 0.18, 0.28),
            (-0.20, 0.16, 0.26),
            (0.0, 0.0, 0.34)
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

        // Cute head on the right side
        let headX = unit * 0.46
        let headY = -unit * 0.08

        // Floppy cute ears
        ctx.fill(Path(ellipseIn: CGRect(x: headX - unit * 0.26, y: headY - unit * 0.10, width: unit * 0.22, height: unit * 0.12)),
                 with: .color(darkWool))
        ctx.fill(Path(ellipseIn: CGRect(x: headX + unit * 0.12, y: headY - unit * 0.10, width: unit * 0.22, height: unit * 0.12)),
                 with: .color(darkWool))

        // Sheep face
        ctx.fill(Path(ellipseIn: CGRect(x: headX - unit * 0.20, y: headY - unit * 0.22, width: unit * 0.40, height: unit * 0.44)),
                 with: .color(darkWool))

        // Fluffy little wool tuft on top of head
        ctx.fill(Path(ellipseIn: CGRect(x: headX - unit * 0.14, y: headY - unit * 0.30, width: unit * 0.26, height: unit * 0.16)),
                 with: .color(woolWhite))

        // Big friendly eyes
        for ex in [headX - unit * 0.06, headX + unit * 0.09] {
            ctx.fill(Path(ellipseIn: CGRect(x: ex - unit * 0.055, y: headY - unit * 0.07, width: unit * 0.11, height: unit * 0.11)),
                     with: .color(.white))
            ctx.fill(Path(ellipseIn: CGRect(x: ex - unit * 0.025, y: headY - unit * 0.04, width: unit * 0.055, height: unit * 0.055)),
                     with: .color(.black))
        }

        // Cute pink smiling mouth
        var smile = Path()
        smile.addArc(center: CGPoint(x: headX + unit * 0.02, y: headY + unit * 0.08),
                     radius: unit * 0.07, startAngle: .degrees(15), endAngle: .degrees(165), clockwise: false)
        ctx.stroke(smile, with: .color(Color(red: 1.0, green: 0.72, blue: 0.76)),
                   style: StrokeStyle(lineWidth: max(2, unit * 0.03), lineCap: .round))
    }

    // MARK: - Particles & Comic Sound Bubbles

    private func drawParticle(ctx: inout GraphicsContext, size: CGSize, particle: ParticleEntity) {
        let alpha = max(0, 1.0 - particle.age / particle.lifetime)
        let px = particle.x * size.width
        let py = particle.y * size.height
        let r = particle.size * CGFloat(0.6 + 0.4 * alpha)
        var sub = ctx
        sub.opacity = alpha
        if particle.isStar {
            sub.fill(starPath(center: CGPoint(x: px, y: py), outerR: r, innerR: r * 0.45), with: .color(particle.color))
        } else {
            sub.fill(Path(ellipseIn: CGRect(x: px - r * 0.5, y: py - r * 0.5, width: r, height: r)), with: .color(particle.color))
        }
    }

    private func starPath(center: CGPoint, outerR: CGFloat, innerR: CGFloat) -> Path {
        var path = Path()
        for i in 0..<10 {
            let angle = (CGFloat(i) * .pi / 5.0) - .pi / 2.0
            let r = i % 2 == 0 ? outerR : innerR
            let pt = CGPoint(x: center.x + cos(angle) * r, y: center.y + sin(angle) * r)
            if i == 0 { path.move(to: pt) } else { path.addLine(to: pt) }
        }
        path.closeSubpath()
        return path
    }

    private func drawSoundBubble(ctx: inout GraphicsContext, size: CGSize, bubble: SoundBubbleEntity) {
        let alpha = max(0, 1.0 - pow(bubble.age / bubble.lifetime, 1.6))
        let px = min(max(bubble.x * size.width, 110), size.width - 110)
        let py = max(80, bubble.y * size.height)

        var sub = ctx
        sub.opacity = alpha
        let text = Text(bubble.text)
            .font(.system(size: 32, weight: .black, design: .rounded))
            .foregroundColor(bubble.color)
        let pill = Path(roundedRect: CGRect(x: px - 125, y: py - 28, width: 250, height: 56), cornerRadius: 28)
        sub.fill(pill, with: .color(Color.white.opacity(0.92)))
        sub.stroke(pill, with: .color(bubble.color), lineWidth: 3.5)
        sub.draw(text, at: CGPoint(x: px, y: py))
    }
}
