import Foundation
import CoreGraphics
import CoreText
import ImageIO
import UniformTypeIdentifiers

public struct ArtConfiguration: Equatable, Sendable {
    public var style: ArtStyle
    public var palette: ArtPalette
    public var seed: UInt64
    public var includeGalleryFrame: Bool
    public var customCaption: String

    public init(
        style: ArtStyle = .kineticRibbons,
        palette: ArtPalette = .sunsetCoral,
        seed: UInt64 = 42,
        includeGalleryFrame: Bool = true,
        customCaption: String = ""
    ) {
        self.style = style
        self.palette = palette
        self.seed = seed
        self.includeGalleryFrame = includeGalleryFrame
        self.customCaption = customCaption
    }
}

private struct RGBAColor {
    let r: CGFloat
    let g: CGFloat
    let b: CGFloat
    let a: CGFloat

    init(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1.0) {
        self.r = r
        self.g = g
        self.b = b
        self.a = a
    }

    init(hex: UInt32, alpha: CGFloat = 1.0) {
        self.r = CGFloat((hex >> 16) & 0xFF) / 255.0
        self.g = CGFloat((hex >> 8) & 0xFF) / 255.0
        self.b = CGFloat(hex & 0xFF) / 255.0
        self.a = alpha
    }

    func withAlpha(_ alpha: CGFloat) -> RGBAColor {
        RGBAColor(r, g, b, alpha)
    }

    var cgColor: CGColor {
        CGColor(colorSpace: CGColorSpaceCreateDeviceRGB(), components: [r, g, b, a])!
    }
}

private struct PaletteSpec {
    let backgroundTop: RGBAColor
    let backgroundBottom: RGBAColor
    let ink: RGBAColor
    let frameBackground: RGBAColor
    let frameText: RGBAColor
    let accents: [RGBAColor]
}

/// Deterministic fast PRNG (SplitMix64) so art pieces are 100% reproducible per seed.
private struct SeededRNG {
    private var state: UInt64

    init(seed: UInt64) {
        self.state = seed == 0 ? 0x9E3779B97F4A7C15 : seed
    }

    mutating func nextUInt64() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }

    mutating func nextDouble() -> Double {
        Double(nextUInt64() >> 11) / Double(1 << 53)
    }

    mutating func nextCGFloat(in range: ClosedRange<CGFloat>) -> CGFloat {
        let t = CGFloat(nextDouble())
        return range.lowerBound + t * (range.upperBound - range.lowerBound)
    }
}

public enum AbstractArtRenderer {
    public static func renderImage(
        session: TypingSession,
        config: ArtConfiguration,
        width: Int = 1800,
        height: Int = 1200
    ) -> CGImage? {
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue)
        guard let ctx = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: colorSpace,
            bitmapInfo: bitmapInfo.rawValue
        ) else {
            return nil
        }

        ctx.setAllowsAntialiasing(true)
        ctx.setShouldAntialias(true)
        ctx.interpolationQuality = .high

        let fullRect = CGRect(x: 0, y: 0, width: CGFloat(width), height: CGFloat(height))
        let palette = paletteSpec(for: config.palette)

        var rng = SeededRNG(seed: config.seed ^ UInt64(abs(session.id.hashValue)))

        let artRect: CGRect
        if config.includeGalleryFrame {
            // Archival matte border with extra room at the bottom for gallery caption
            ctx.setFillColor(palette.frameBackground.cgColor)
            ctx.fill(fullRect)

            let padX = fullRect.width * 0.065
            let padTop = fullRect.height * 0.07
            let padBottom = fullRect.height * 0.135
            artRect = CGRect(
                x: padX,
                y: padBottom,
                width: fullRect.width - padX * 2,
                height: fullRect.height - padTop - padBottom
            )

            // Subtle shadow under the artwork mat opening
            ctx.saveGState()
            ctx.setShadow(offset: CGSize(width: 0, height: -4), blur: 18, color: RGBAColor(0, 0, 0, 0.14).cgColor)
            ctx.setFillColor(palette.backgroundTop.cgColor)
            ctx.fill(artRect)
            ctx.restoreGState()
        } else {
            artRect = fullRect
        }

        // Clip inside artwork canvas
        ctx.saveGState()
        ctx.clip(to: artRect)

        // Draw gradient backdrop
        drawBackdrop(in: ctx, rect: artRect, palette: palette, style: config.style, rng: &rng)

        // Convert keystroke events into positioned points in CoreGraphics space (origin bottom-left)
        let points = buildTrajectoryPoints(from: session, in: artRect, rng: &rng)

        if points.isEmpty {
            drawEmptyStateArt(in: ctx, rect: artRect, palette: palette, rng: &rng)
        } else {
            switch config.style {
            case .kineticRibbons:
                drawKineticRibbons(in: ctx, rect: artRect, points: points, palette: palette, rng: &rng)
            case .constellationWeb:
                drawConstellationWeb(in: ctx, rect: artRect, points: points, palette: palette, rng: &rng)
            case .watercolorBlooms:
                drawWatercolorBlooms(in: ctx, rect: artRect, points: points, palette: palette, rng: &rng)
            case .bauhausRhythm:
                drawBauhausRhythm(in: ctx, rect: artRect, points: points, palette: palette, rng: &rng)
            case .topographicWaves:
                drawTopographicWaves(in: ctx, rect: artRect, points: points, palette: palette, rng: &rng)
            }
        }

        ctx.restoreGState()

        if config.includeGalleryFrame {
            // Crisp hairline border around artwork
            ctx.setStrokeColor(palette.frameText.withAlpha(0.22).cgColor)
            ctx.setLineWidth(max(1.0, fullRect.width * 0.0012))
            ctx.stroke(artRect)

            drawGalleryPlaque(
                in: ctx,
                fullRect: fullRect,
                artRect: artRect,
                session: session,
                config: config,
                palette: palette
            )
        }

        return ctx.makeImage()
    }

    public static func renderPNGData(
        session: TypingSession,
        config: ArtConfiguration,
        width: Int = 2400,
        height: Int = 1600
    ) -> Data? {
        guard let cgImage = renderImage(session: session, config: config, width: width, height: height) else {
            return nil
        }
        let data = NSMutableData()
        guard let dest = CGImageDestinationCreateWithData(
            data as CFMutableData,
            UTType.png.identifier as CFString,
            1,
            nil
        ) else {
            return nil
        }
        CGImageDestinationAddImage(dest, cgImage, nil)
        guard CGImageDestinationFinalize(dest) else { return nil }
        return data as Data
    }

    // MARK: - Trajectory Preprocessing

    private struct ArtPoint {
        let point: CGPoint
        let normX: Double
        let normY: Double
        let dt: Double
        let speed: Double
        let simultaneousKeys: Int
        let keyCode: UInt16
        let effect: PlayEffectKind
        let progress: Double // 0...1 through session
        let repeatWeight: Double
    }

    private static func buildTrajectoryPoints(
        from session: TypingSession,
        in rect: CGRect,
        rng: inout SeededRNG
    ) -> [ArtPoint] {
        guard !session.events.isEmpty else { return [] }

        let insetX = rect.width * 0.09
        let insetY = rect.height * 0.11
        let inner = rect.insetBy(dx: insetX, dy: insetY)

        var keyCounts: [UInt16: Int] = [:]
        for ev in session.events {
            keyCounts[ev.keyCode, default: 0] += 1
        }
        let maxKeyCount = Double(max(1, keyCounts.values.max() ?? 1))

        var result: [ArtPoint] = []
        result.reserveCapacity(session.events.count)

        let totalCount = max(1, session.events.count - 1)
        var prevPos: CGPoint?
        var prevTime: TimeInterval = session.events[0].timestamp

        for (idx, ev) in session.events.enumerated() {
            // Add subtle organic hand-jitter so repeated taps on the same key bloom naturally
            let jitterScale = min(inner.width, inner.height) * 0.022
            let jx = rng.nextCGFloat(in: -jitterScale...jitterScale)
            let jy = rng.nextCGFloat(in: -jitterScale...jitterScale)

            // Flip Y because normY = 0 is top row of keyboard, CoreGraphics y = maxY is top
            let px = inner.minX + CGFloat(ev.normX) * inner.width + jx
            let py = inner.maxY - CGFloat(ev.normY) * inner.height + jy
            let pt = CGPoint(
                x: min(max(px, rect.minX + 12), rect.maxX - 12),
                y: min(max(py, rect.minY + 12), rect.maxY - 12)
            )

            let dt = idx == 0 ? 0.25 : max(0.015, ev.timestamp - prevTime)
            let dist: Double
            if let prev = prevPos {
                dist = Double(hypot(pt.x - prev.x, pt.y - prev.y)) / Double(max(1, rect.width))
            } else {
                dist = 0.05
            }
            let speed = min(8.0, dist / dt)
            let weight = Double(keyCounts[ev.keyCode] ?? 1) / maxKeyCount

            result.append(ArtPoint(
                point: pt,
                normX: ev.normX,
                normY: ev.normY,
                dt: dt,
                speed: speed,
                simultaneousKeys: ev.simultaneousKeys,
                keyCode: ev.keyCode,
                effect: ev.effect,
                progress: Double(idx) / Double(totalCount),
                repeatWeight: weight
            ))

            prevPos = pt
            prevTime = ev.timestamp
        }

        return result
    }

    // MARK: - Backdrop

    private static func drawBackdrop(
        in ctx: CGContext,
        rect: CGRect,
        palette: PaletteSpec,
        style: ArtStyle,
        rng: inout SeededRNG
    ) {
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let colors = [palette.backgroundTop.cgColor, palette.backgroundBottom.cgColor] as CFArray
        if let grad = CGGradient(colorsSpace: colorSpace, colors: colors, locations: [0.0, 1.0]) {
            ctx.drawLinearGradient(
                grad,
                start: CGPoint(x: rect.minX, y: rect.maxY),
                end: CGPoint(x: rect.maxX, y: rect.minY),
                options: []
            )
        } else {
            ctx.setFillColor(palette.backgroundTop.cgColor)
            ctx.fill(rect)
        }

        // Subtle atmospheric paper/ambient grain dots
        let grainCount = style == .constellationWeb ? 260 : 180
        for _ in 0..<grainCount {
            let gx = rng.nextCGFloat(in: rect.minX...rect.maxX)
            let gy = rng.nextCGFloat(in: rect.minY...rect.maxY)
            let gr = rng.nextCGFloat(in: 0.6...2.2)
            let alpha = style == .constellationWeb
                ? rng.nextCGFloat(in: 0.08...0.38)
                : rng.nextCGFloat(in: 0.02...0.06)
            let color = style == .constellationWeb ? RGBAColor(1, 1, 1, alpha) : palette.ink.withAlpha(alpha)
            ctx.setFillColor(color.cgColor)
            ctx.fillEllipse(in: CGRect(x: gx - gr, y: gy - gr, width: gr * 2, height: gr * 2))
        }
    }

    // MARK: - Style 1: Kinetic Ribbons

    private static func drawKineticRibbons(
        in ctx: CGContext,
        rect: CGRect,
        points: [ArtPoint],
        palette: PaletteSpec,
        rng: inout SeededRNG
    ) {
        let scale = min(rect.width, rect.height) / 1000.0

        // Soft ambient color clouds behind high-activity zones
        for p in points where p.repeatWeight > 0.35 || p.simultaneousKeys >= 2 {
            let color = palette.accents[Int(p.keyCode) % palette.accents.count]
            let r = (34.0 + CGFloat(p.repeatWeight) * 70.0) * scale
            drawSoftRadialGlow(in: ctx, center: p.point, radius: r, color: color.withAlpha(0.14))
        }

        // Flowing multi-strand calligraphic hand ribbons
        if points.count >= 2 {
            for strand in 0..<3 {
                let strandOffset = CGFloat(strand - 1) * 7.5 * scale
                let strandAlpha: CGFloat = strand == 1 ? 0.85 : 0.36

                for i in 1..<points.count {
                    let prev = points[i - 1]
                    let curr = points[i]
                    let next = i + 1 < points.count ? points[i + 1] : curr

                    let accentIdx = Int((curr.progress * Double(palette.accents.count * 2)).rounded()) % palette.accents.count
                    let baseColor = palette.accents[accentIdx]

                    // Slower movement = thicker rich brush stroke; fast leap = crisp whip stroke
                    let thickness = max(2.0, min(26.0, CGFloat(18.0 / (1.0 + curr.speed * 0.65)))) * scale
                    let widthMultiplier: CGFloat = strand == 1 ? 1.0 : 0.42

                    let mid1 = CGPoint(
                        x: (prev.point.x + curr.point.x) * 0.5 + strandOffset,
                        y: (prev.point.y + curr.point.y) * 0.5 + strandOffset * 0.6
                    )
                    let mid2 = CGPoint(
                        x: (curr.point.x + next.point.x) * 0.5 + strandOffset,
                        y: (curr.point.y + next.point.y) * 0.5 - strandOffset * 0.6
                    )

                    ctx.saveGState()
                    ctx.setStrokeColor(baseColor.withAlpha(strandAlpha).cgColor)
                    ctx.setLineWidth(thickness * widthMultiplier)
                    ctx.setLineCap(.round)
                    ctx.setLineJoin(.round)

                    ctx.beginPath()
                    ctx.move(to: mid1)
                    ctx.addQuadCurve(to: mid2, control: CGPoint(x: curr.point.x + strandOffset, y: curr.point.y + strandOffset))
                    ctx.strokePath()
                    ctx.restoreGState()
                }
            }
        }

        // Expressive accents at pauses, palm smashes, and animal/vehicle moments
        for (i, p) in points.enumerated() {
            let color = palette.accents[(i + Int(p.keyCode)) % palette.accents.count]

            if p.simultaneousKeys >= 2 || p.effect.isAnimal || p.effect.isVehicle {
                let rays = 6 + min(8, p.simultaneousKeys * 2)
                let outerR = (26.0 + CGFloat(p.simultaneousKeys) * 14.0) * scale
                ctx.saveGState()
                ctx.setStrokeColor(color.withAlpha(0.75).cgColor)
                ctx.setLineWidth(2.2 * scale)
                ctx.setLineCap(.round)
                for r in 0..<rays {
                    let angle = (CGFloat(r) / CGFloat(rays)) * .pi * 2.0 + rng.nextCGFloat(in: -0.15...0.15)
                    let innerR = outerR * 0.35
                    ctx.beginPath()
                    ctx.move(to: CGPoint(x: p.point.x + cos(angle) * innerR, y: p.point.y + sin(angle) * innerR))
                    ctx.addLine(to: CGPoint(x: p.point.x + cos(angle) * outerR, y: p.point.y + sin(angle) * outerR))
                    ctx.strokePath()
                }
                ctx.restoreGState()
            }

            if p.dt > 0.55 || i == 0 || i == points.count - 1 {
                let radius = (8.0 + min(22.0, CGFloat(p.dt) * 7.0)) * scale
                ctx.setFillColor(color.withAlpha(0.88).cgColor)
                ctx.fillEllipse(in: CGRect(x: p.point.x - radius, y: p.point.y - radius, width: radius * 2, height: radius * 2))
                ctx.setStrokeColor(palette.ink.withAlpha(0.35).cgColor)
                ctx.setLineWidth(1.8 * scale)
                ctx.strokeEllipse(in: CGRect(x: p.point.x - radius * 1.45, y: p.point.y - radius * 1.45, width: radius * 2.9, height: radius * 2.9))
            }
        }
    }

    // MARK: - Style 2: Constellation Web

    private static func drawConstellationWeb(
        in ctx: CGContext,
        rect: CGRect,
        points: [ArtPoint],
        palette: PaletteSpec,
        rng: inout SeededRNG
    ) {
        let scale = min(rect.width, rect.height) / 1000.0

        // Deep cosmos tint overlay for luminous star contrast
        ctx.setFillColor(RGBAColor(0.05, 0.07, 0.14, 0.72).cgColor)
        ctx.fill(rect)

        // Subtle orbital coordinate grid
        ctx.saveGState()
        ctx.setStrokeColor(RGBAColor(1, 1, 1, 0.07).cgColor)
        ctx.setLineWidth(1.0 * scale)
        let center = CGPoint(x: rect.midX, y: rect.midY)
        for ring in 1...5 {
            let r = CGFloat(ring) * min(rect.width, rect.height) * 0.115
            ctx.strokeEllipse(in: CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2))
        }
        ctx.restoreGState()

        // Rapid 3-point cluster translucent triangles
        if points.count >= 3 {
            for i in 2..<points.count {
                let a = points[i - 2]
                let b = points[i - 1]
                let c = points[i]
                if b.dt < 0.45 && c.dt < 0.45 {
                    let accent = palette.accents[i % palette.accents.count]
                    ctx.saveGState()
                    ctx.setFillColor(accent.withAlpha(0.11).cgColor)
                    ctx.beginPath()
                    ctx.move(to: a.point)
                    ctx.addLine(to: b.point)
                    ctx.addLine(to: c.point)
                    ctx.closePath()
                    ctx.fillPath()
                    ctx.restoreGState()
                }
            }
        }

        // Constellation edges linking sequential hand movements
        if points.count >= 2 {
            for i in 1..<points.count {
                let p1 = points[i - 1]
                let p2 = points[i]
                let accent = palette.accents[i % palette.accents.count]

                ctx.saveGState()
                ctx.setStrokeColor(accent.withAlpha(0.45).cgColor)
                ctx.setLineWidth((1.2 + CGFloat(min(2.5, 1.0 / max(0.2, p2.dt)))) * scale)
                ctx.beginPath()
                ctx.move(to: p1.point)
                ctx.addLine(to: p2.point)
                ctx.strokePath()
                ctx.restoreGState()
            }
        }

        // Glowing star nodes sized by frequency & palm smashes
        for (idx, p) in points.enumerated() {
            let accent = palette.accents[Int(p.keyCode) % palette.accents.count]
            let glowR = (18.0 + CGFloat(p.repeatWeight) * 34.0 + CGFloat(p.simultaneousKeys) * 6.0) * scale
            drawSoftRadialGlow(in: ctx, center: p.point, radius: glowR, color: accent.withAlpha(0.42))

            let starR = (3.5 + CGFloat(p.repeatWeight) * 7.5) * scale
            ctx.setFillColor(RGBAColor(1, 1, 1, 0.94).cgColor)
            ctx.fillEllipse(in: CGRect(x: p.point.x - starR, y: p.point.y - starR, width: starR * 2, height: starR * 2))

            if p.simultaneousKeys >= 2 || p.effect.isAnimal || p.effect.isVehicle || idx % 9 == 0 {
                let orbitR = starR * rng.nextCGFloat(in: 2.8...5.0)
                ctx.setStrokeColor(accent.withAlpha(0.6).cgColor)
                ctx.setLineWidth(1.2 * scale)
                ctx.strokeEllipse(in: CGRect(x: p.point.x - orbitR, y: p.point.y - orbitR, width: orbitR * 2, height: orbitR * 2))
            }
        }
    }

    // MARK: - Style 3: Watercolor Blooms

    private static func drawWatercolorBlooms(
        in ctx: CGContext,
        rect: CGRect,
        points: [ArtPoint],
        palette: PaletteSpec,
        rng: inout SeededRNG
    ) {
        let scale = min(rect.width, rect.height) / 1000.0

        // Layered organic pigment washes for each keystroke
        for (idx, p) in points.enumerated() {
            let accent = palette.accents[(Int(p.keyCode) + idx / 3) % palette.accents.count]
            let baseRadius = (28.0 + CGFloat(p.repeatWeight) * 58.0 + CGFloat(min(p.dt, 1.5)) * 22.0) * scale

            // 4 stacked irregular translucent watercolor petals
            for layer in 0..<4 {
                let ox = rng.nextCGFloat(in: -baseRadius * 0.28...baseRadius * 0.28)
                let oy = rng.nextCGFloat(in: -baseRadius * 0.28...baseRadius * 0.28)
                let r = baseRadius * rng.nextCGFloat(in: 0.65...1.18)
                let alpha: CGFloat = layer == 0 ? 0.14 : 0.085
                drawOrganicBlob(
                    in: ctx,
                    center: CGPoint(x: p.point.x + ox, y: p.point.y + oy),
                    radius: r,
                    color: accent.withAlpha(alpha),
                    rng: &rng
                )
            }

            // Fine paint splatter flung along hand direction
            if idx > 0 {
                let prev = points[idx - 1].point
                let dx = p.point.x - prev.x
                let dy = p.point.y - prev.y
                let droplets = 3 + p.simultaneousKeys * 2
                for _ in 0..<droplets {
                    let t = rng.nextCGFloat(in: 0.15...1.15)
                    let spread = (14.0 + CGFloat(p.speed) * 10.0) * scale
                    let sx = prev.x + dx * t + rng.nextCGFloat(in: -spread...spread)
                    let sy = prev.y + dy * t + rng.nextCGFloat(in: -spread...spread)
                    let dr = rng.nextCGFloat(in: 1.5...6.5) * scale
                    ctx.setFillColor(accent.withAlpha(rng.nextCGFloat(in: 0.25...0.65)).cgColor)
                    ctx.fillEllipse(in: CGRect(x: sx - dr, y: sy - dr, width: dr * 2, height: dr * 2))
                }
            }
        }

        // Delicate ink pen trace connecting the toddler's hand journey
        if points.count >= 2 {
            ctx.saveGState()
            ctx.setStrokeColor(palette.ink.withAlpha(0.24).cgColor)
            ctx.setLineWidth(1.6 * scale)
            ctx.setLineCap(.round)
            ctx.beginPath()
            ctx.move(to: points[0].point)
            for i in 1..<points.count {
                let prev = points[i - 1].point
                let curr = points[i].point
                let mid = CGPoint(x: (prev.x + curr.x) * 0.5, y: (prev.y + curr.y) * 0.5)
                ctx.addQuadCurve(to: mid, control: prev)
            }
            ctx.strokePath()
            ctx.restoreGState()
        }
    }

    // MARK: - Style 4: Bauhaus Rhythm

    private static func drawBauhausRhythm(
        in ctx: CGContext,
        rect: CGRect,
        points: [ArtPoint],
        palette: PaletteSpec,
        rng: inout SeededRNG
    ) {
        let scale = min(rect.width, rect.height) / 1000.0

        // Architectural background grid blocks driven by left/center/right keyboard density
        let leftRatio = CGFloat(points.filter { $0.normX < 0.36 }.count) / CGFloat(max(1, points.count))
        let rightRatio = CGFloat(points.filter { $0.normX > 0.64 }.count) / CGFloat(max(1, points.count))

        ctx.setFillColor(palette.accents[0].withAlpha(0.14).cgColor)
        ctx.fill(CGRect(
            x: rect.minX,
            y: rect.minY,
            width: rect.width * max(0.18, min(0.55, leftRatio + 0.15)),
            height: rect.height * 0.42
        ))

        ctx.setFillColor(palette.accents[min(2, palette.accents.count - 1)].withAlpha(0.14).cgColor)
        let rightW = rect.width * max(0.18, min(0.55, rightRatio + 0.15))
        ctx.fill(CGRect(
            x: rect.maxX - rightW,
            y: rect.maxY - rect.height * 0.38,
            width: rightW,
            height: rect.height * 0.38
        ))

        // Bold structural diagonals connecting large hand leaps
        if points.count >= 2 {
            for i in 1..<points.count {
                let p1 = points[i - 1]
                let p2 = points[i]
                let dist = hypot(p2.point.x - p1.point.x, p2.point.y - p1.point.y)
                if dist > rect.width * 0.18 {
                    ctx.saveGState()
                    ctx.setStrokeColor(palette.ink.withAlpha(0.55).cgColor)
                    ctx.setLineWidth((2.5 + CGFloat(min(3.5, Double(p2.simultaneousKeys)))) * scale)
                    ctx.beginPath()
                    ctx.move(to: p1.point)
                    ctx.addLine(to: p2.point)
                    ctx.strokePath()
                    ctx.restoreGState()
                }
            }
        }

        // Geometric Kandinsky / Miró shapes at keystroke positions
        let step = max(1, points.count / 45)
        for i in stride(from: 0, to: points.count, by: step) {
            let p = points[i]
            let color = palette.accents[(Int(p.keyCode) + i) % palette.accents.count]
            let size = (24.0 + CGFloat(p.repeatWeight) * 72.0 + CGFloat(p.simultaneousKeys) * 10.0) * scale

            let shapeChoice = (Int(p.keyCode) + i) % 4
            ctx.saveGState()
            switch shapeChoice {
            case 0:
                // Solid circle + contrasting offset ring
                ctx.setFillColor(color.withAlpha(0.84).cgColor)
                ctx.fillEllipse(in: CGRect(x: p.point.x - size * 0.5, y: p.point.y - size * 0.5, width: size, height: size))
                ctx.setStrokeColor(palette.ink.withAlpha(0.8).cgColor)
                ctx.setLineWidth(2.4 * scale)
                ctx.strokeEllipse(in: CGRect(
                    x: p.point.x - size * 0.45 + 6 * scale,
                    y: p.point.y - size * 0.45 - 6 * scale,
                    width: size * 0.9,
                    height: size * 0.9
                ))
            case 1:
                // Semicircle / Bauhaus wedge
                let startAngle = rng.nextCGFloat(in: 0...(2 * .pi))
                ctx.setFillColor(color.withAlpha(0.82).cgColor)
                ctx.beginPath()
                ctx.move(to: p.point)
                ctx.addArc(center: p.point, radius: size * 0.65, startAngle: startAngle, endAngle: startAngle + .pi, clockwise: false)
                ctx.closePath()
                ctx.fillPath()
            case 2:
                // Rotated bar/rectangle
                ctx.translateBy(x: p.point.x, y: p.point.y)
                ctx.rotate(by: CGFloat(p.normX - 0.5) * 1.4)
                ctx.setFillColor(color.withAlpha(0.82).cgColor)
                ctx.fill(CGRect(x: -size * 0.75, y: -size * 0.18, width: size * 1.5, height: size * 0.36))
            default:
                // Crisp triangle
                ctx.setFillColor(color.withAlpha(0.78).cgColor)
                ctx.beginPath()
                ctx.move(to: CGPoint(x: p.point.x, y: p.point.y + size * 0.62))
                ctx.addLine(to: CGPoint(x: p.point.x - size * 0.56, y: p.point.y - size * 0.42))
                ctx.addLine(to: CGPoint(x: p.point.x + size * 0.56, y: p.point.y - size * 0.42))
                ctx.closePath()
                ctx.fillPath()
            }
            ctx.restoreGState()
        }

        // Rhythm cadence strip along the bottom edge
        let barCount = min(64, points.count)
        let stripY = rect.minY + rect.height * 0.045
        let stripLeft = rect.minX + rect.width * 0.08
        let stripW = rect.width * 0.84
        let barW = (stripW / CGFloat(max(1, barCount))) * 0.62
        for b in 0..<barCount {
            let idx = (b * points.count) / max(1, barCount)
            let p = points[idx]
            let h = (8.0 + min(36.0, CGFloat(p.speed) * 12.0 + CGFloat(p.simultaneousKeys) * 6.0)) * scale
            let x = stripLeft + (CGFloat(b) / CGFloat(max(1, barCount))) * stripW
            let c = palette.accents[b % palette.accents.count]
            ctx.setFillColor(c.withAlpha(0.85).cgColor)
            ctx.fill(CGRect(x: x, y: stripY, width: max(2.0, barW), height: h))
        }
    }

    // MARK: - Style 5: Topographic Waves

    private static func drawTopographicWaves(
        in ctx: CGContext,
        rect: CGRect,
        points: [ArtPoint],
        palette: PaletteSpec,
        rng: inout SeededRNG
    ) {
        let scale = min(rect.width, rect.height) / 1000.0

        // Sample a smooth density heightfield from where little fingers landed across the keyboard
        let samplePoints: [ArtPoint]
        if points.count > 160 {
            let strideStep = max(1, points.count / 160)
            samplePoints = stride(from: 0, to: points.count, by: strideStep).map { points[$0] }
        } else {
            samplePoints = points
        }

        let sigma = min(rect.width, rect.height) * 0.095
        let twoSigmaSq = 2.0 * sigma * sigma

        let ridgeCount = 44
        let stepsX = 110

        for row in 0..<ridgeCount {
            let tRow = CGFloat(row) / CGFloat(ridgeCount - 1)
            let baseY = rect.minY + rect.height * (0.07 + tRow * 0.86)
            let accentIdx = Int(tRow * CGFloat(palette.accents.count - 1))
            let color = palette.accents[min(palette.accents.count - 1, max(0, accentIdx))]

            var ridgePts: [CGPoint] = []
            ridgePts.reserveCapacity(stepsX + 1)

            for col in 0...stepsX {
                let tx = CGFloat(col) / CGFloat(stepsX)
                let x = rect.minX + tx * rect.width

                var elevation: CGFloat = 0
                for p in samplePoints {
                    let dx = x - p.point.x
                    let dy = baseY - p.point.y
                    let d2 = dx * dx + dy * dy
                    if d2 < twoSigmaSq * 4.0 {
                        let weight = CGFloat(1.0 + Double(p.simultaneousKeys - 1) * 0.5)
                        elevation += exp(-d2 / twoSigmaSq) * weight
                    }
                }

                let lift = min(rect.height * 0.14, elevation * 15.0 * scale)
                let gentleWave = sin(tx * .pi * 4.0 + tRow * 6.0) * 3.5 * scale
                ridgePts.append(CGPoint(x: x, y: baseY + lift + gentleWave))
            }

            // Fill translucent ridge curtain below wave for Joy Division / topographic depth
            ctx.saveGState()
            ctx.beginPath()
            ctx.move(to: CGPoint(x: rect.minX, y: baseY - 12 * scale))
            for pt in ridgePts {
                ctx.addLine(to: pt)
            }
            ctx.addLine(to: CGPoint(x: rect.maxX, y: baseY - 12 * scale))
            ctx.closePath()
            ctx.setFillColor(palette.backgroundBottom.withAlpha(0.28).cgColor)
            ctx.fillPath()

            // Draw glowing topographic contour line
            ctx.beginPath()
            if let first = ridgePts.first {
                ctx.move(to: first)
                for pt in ridgePts.dropFirst() {
                    ctx.addLine(to: pt)
                }
            }
            ctx.setStrokeColor(color.withAlpha(0.84).cgColor)
            ctx.setLineWidth((1.8 + tRow * 1.4) * scale)
            ctx.setLineCap(.round)
            ctx.setLineJoin(.round)
            ctx.strokePath()
            ctx.restoreGState()
        }

        // Peak beacon rings at top hotspot coordinates
        var seen: Set<UInt16> = []
        let hotspots = points.sorted { $0.repeatWeight > $1.repeatWeight }
        var drawnPeaks = 0
        for p in hotspots where !seen.contains(p.keyCode) && drawnPeaks < 7 {
            seen.insert(p.keyCode)
            drawnPeaks += 1
            let color = palette.accents[drawnPeaks % palette.accents.count]
            let r = (10.0 + CGFloat(p.repeatWeight) * 24.0) * scale
            ctx.setStrokeColor(color.withAlpha(0.75).cgColor)
            ctx.setLineWidth(2.0 * scale)
            ctx.strokeEllipse(in: CGRect(x: p.point.x - r, y: p.point.y - r, width: r * 2, height: r * 2))
            let innerR = r * rng.nextCGFloat(in: 0.35...0.55)
            ctx.setFillColor(color.withAlpha(0.7).cgColor)
            ctx.fillEllipse(in: CGRect(x: p.point.x - innerR, y: p.point.y - innerR, width: innerR * 2, height: innerR * 2))
        }
    }

    // MARK: - Helpers

    private static func drawEmptyStateArt(
        in ctx: CGContext,
        rect: CGRect,
        palette: PaletteSpec,
        rng: inout SeededRNG
    ) {
        let center = CGPoint(x: rect.midX, y: rect.midY)
        for (i, c) in palette.accents.enumerated() {
            let r = min(rect.width, rect.height) * CGFloat(0.12 + Double(i) * 0.06)
            let ox = rng.nextCGFloat(in: -30...30)
            let oy = rng.nextCGFloat(in: -30...30)
            drawSoftRadialGlow(in: ctx, center: CGPoint(x: center.x + ox, y: center.y + oy), radius: r, color: c.withAlpha(0.28))
        }
    }

    private static func drawSoftRadialGlow(
        in ctx: CGContext,
        center: CGPoint,
        radius: CGFloat,
        color: RGBAColor
    ) {
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let colors = [color.cgColor, color.withAlpha(0.0).cgColor] as CFArray
        guard let grad = CGGradient(colorsSpace: colorSpace, colors: colors, locations: [0.0, 1.0]) else { return }
        ctx.drawRadialGradient(
            grad,
            startCenter: center,
            startRadius: 0,
            endCenter: center,
            endRadius: max(1, radius),
            options: [.drawsAfterEndLocation]
        )
    }

    private static func drawOrganicBlob(
        in ctx: CGContext,
        center: CGPoint,
        radius: CGFloat,
        color: RGBAColor,
        rng: inout SeededRNG
    ) {
        let vertices = 10
        var pts: [CGPoint] = []
        pts.reserveCapacity(vertices)
        for v in 0..<vertices {
            let angle = (CGFloat(v) / CGFloat(vertices)) * .pi * 2.0
            let r = radius * rng.nextCGFloat(in: 0.72...1.24)
            pts.append(CGPoint(x: center.x + cos(angle) * r, y: center.y + sin(angle) * r))
        }

        ctx.saveGState()
        ctx.setFillColor(color.cgColor)
        ctx.beginPath()
        let startMid = CGPoint(x: (pts[vertices - 1].x + pts[0].x) * 0.5, y: (pts[vertices - 1].y + pts[0].y) * 0.5)
        ctx.move(to: startMid)
        for v in 0..<vertices {
            let curr = pts[v]
            let next = pts[(v + 1) % vertices]
            let mid = CGPoint(x: (curr.x + next.x) * 0.5, y: (curr.y + next.y) * 0.5)
            ctx.addQuadCurve(to: mid, control: curr)
        }
        ctx.closePath()
        ctx.fillPath()
        ctx.restoreGState()
    }

    private static func drawGalleryPlaque(
        in ctx: CGContext,
        fullRect: CGRect,
        artRect: CGRect,
        session: TypingSession,
        config: ArtConfiguration,
        palette: PaletteSpec
    ) {
        let titleText = config.customCaption.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? session.title
            : config.customCaption

        let travelString = String(format: "%.1f", session.handTravelDistance)
        let metaText = "\(session.keystrokeCount) keystrokes · \(session.formattedDuration) · \(travelString) keyboard lengths · \(config.style.displayName)"

        let titleFontSize = max(14, fullRect.height * 0.022)
        let metaFontSize = max(10, fullRect.height * 0.0135)

        let titleFont = CTFontCreateWithName("AvenirNext-DemiBold" as CFString, titleFontSize, nil)
        let metaFont = CTFontCreateWithName("AvenirNext-Regular" as CFString, metaFontSize, nil)

        drawCenteredText(
            titleText,
            font: titleFont,
            color: palette.frameText.cgColor,
            centerX: fullRect.midX,
            baselineY: artRect.minY * 0.58,
            in: ctx
        )

        drawCenteredText(
            metaText,
            font: metaFont,
            color: palette.frameText.withAlpha(0.62).cgColor,
            centerX: fullRect.midX,
            baselineY: artRect.minY * 0.28,
            in: ctx
        )
    }

    private static func drawCenteredText(
        _ text: String,
        font: CTFont,
        color: CGColor,
        centerX: CGFloat,
        baselineY: CGFloat,
        in ctx: CGContext
    ) {
        let attrs: [CFString: Any] = [
            kCTFontAttributeName: font,
            kCTForegroundColorAttributeName: color
        ]
        let attrStr = CFAttributedStringCreate(kCFAllocatorDefault, text as CFString, attrs as CFDictionary)!
        let line = CTLineCreateWithAttributedString(attrStr)
        let bounds = CTLineGetBoundsWithOptions(line, [])
        ctx.saveGState()
        ctx.textMatrix = .identity
        ctx.textPosition = CGPoint(x: centerX - bounds.width * 0.5, y: baselineY)
        CTLineDraw(line, ctx)
        ctx.restoreGState()
    }

    // MARK: - Palettes

    private static func paletteSpec(for palette: ArtPalette) -> PaletteSpec {
        switch palette {
        case .sunsetCoral:
            return PaletteSpec(
                backgroundTop: RGBAColor(hex: 0xFFF8F0),
                backgroundBottom: RGBAColor(hex: 0xFFE9DB),
                ink: RGBAColor(hex: 0x2B213A),
                frameBackground: RGBAColor(hex: 0xFAF6F0),
                frameText: RGBAColor(hex: 0x2B213A),
                accents: [
                    RGBAColor(hex: 0xFF5E5B),
                    RGBAColor(hex: 0xFF9F1C),
                    RGBAColor(hex: 0xFFBF69),
                    RGBAColor(hex: 0xE71D36),
                    RGBAColor(hex: 0x7B2CBF),
                    RGBAColor(hex: 0x2EC4B6)
                ]
            )
        case .oceanBreeze:
            return PaletteSpec(
                backgroundTop: RGBAColor(hex: 0xF1FAFF),
                backgroundBottom: RGBAColor(hex: 0xD8F1F8),
                ink: RGBAColor(hex: 0x0B2545),
                frameBackground: RGBAColor(hex: 0xF7FBFC),
                frameText: RGBAColor(hex: 0x0B2545),
                accents: [
                    RGBAColor(hex: 0x0077B6),
                    RGBAColor(hex: 0x00B4D8),
                    RGBAColor(hex: 0x48CAE4),
                    RGBAColor(hex: 0x2A9D8F),
                    RGBAColor(hex: 0xF4A261),
                    RGBAColor(hex: 0x1D3557)
                ]
            )
        case .midCentury:
            return PaletteSpec(
                backgroundTop: RGBAColor(hex: 0xF8F3E6),
                backgroundBottom: RGBAColor(hex: 0xEFE6D0),
                ink: RGBAColor(hex: 0x1C1B18),
                frameBackground: RGBAColor(hex: 0xFAF7F0),
                frameText: RGBAColor(hex: 0x1C1B18),
                accents: [
                    RGBAColor(hex: 0xD64045),
                    RGBAColor(hex: 0xE9B44C),
                    RGBAColor(hex: 0x1D6F72),
                    RGBAColor(hex: 0x294D61),
                    RGBAColor(hex: 0xE07A5F),
                    RGBAColor(hex: 0x3D405B)
                ]
            )
        case .pastelDream:
            return PaletteSpec(
                backgroundTop: RGBAColor(hex: 0xFDFBFF),
                backgroundBottom: RGBAColor(hex: 0xF2ECFF),
                ink: RGBAColor(hex: 0x433859),
                frameBackground: RGBAColor(hex: 0xFCFBFE),
                frameText: RGBAColor(hex: 0x433859),
                accents: [
                    RGBAColor(hex: 0xFF8FAB),
                    RGBAColor(hex: 0xA0C4FF),
                    RGBAColor(hex: 0xBDB2FF),
                    RGBAColor(hex: 0x9BF6FF),
                    RGBAColor(hex: 0xCAFFBF),
                    RGBAColor(hex: 0xFFD6A5)
                ]
            )
        case .neonMidnight:
            return PaletteSpec(
                backgroundTop: RGBAColor(hex: 0x0B0E1D),
                backgroundBottom: RGBAColor(hex: 0x161B36),
                ink: RGBAColor(hex: 0xF1F5FF),
                frameBackground: RGBAColor(hex: 0x121524),
                frameText: RGBAColor(hex: 0xE7ECFF),
                accents: [
                    RGBAColor(hex: 0x00F5D4),
                    RGBAColor(hex: 0xF15BB5),
                    RGBAColor(hex: 0xFEE440),
                    RGBAColor(hex: 0x00BBF9),
                    RGBAColor(hex: 0x9B5DE5),
                    RGBAColor(hex: 0xFF6B6B)
                ]
            )
        case .earthTerracotta:
            return PaletteSpec(
                backgroundTop: RGBAColor(hex: 0xF7EFE6),
                backgroundBottom: RGBAColor(hex: 0xEADAC8),
                ink: RGBAColor(hex: 0x3A2618),
                frameBackground: RGBAColor(hex: 0xFAF5EE),
                frameText: RGBAColor(hex: 0x3A2618),
                accents: [
                    RGBAColor(hex: 0xC8553D),
                    RGBAColor(hex: 0xF28F3B),
                    RGBAColor(hex: 0x588B8B),
                    RGBAColor(hex: 0x8F5D46),
                    RGBAColor(hex: 0x6B8F71),
                    RGBAColor(hex: 0xD4A373)
                ]
            )
        }
    }
}
