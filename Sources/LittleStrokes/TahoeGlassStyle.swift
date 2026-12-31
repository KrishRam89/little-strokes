import SwiftUI
import LittleStrokesCore

/// Native Apple macOS Tahoe Liquid Glass surface modifiers with graceful
/// frosted-material fallback on macOS 14–15.
public extension View {
    @ViewBuilder
    func tahoeGlassCard(
        cornerRadius: CGFloat = 20,
        tint: Color? = nil,
        interactive: Bool = false
    ) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        if #available(macOS 26.0, *) {
            let base = tint.map { Glass.regular.tint($0) } ?? Glass.regular
            let finalGlass = interactive ? base.interactive() : base
            self.glassEffect(finalGlass, in: shape)
        } else {
            self
                .background(.regularMaterial, in: shape)
                .overlay(
                    shape.strokeBorder(
                        LinearGradient(
                            colors: [Color.white.opacity(0.36), Color.white.opacity(0.08)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 0.75
                    )
                )
        }
    }

    @ViewBuilder
    func tahoeGlassPill(
        tint: Color? = nil,
        clear: Bool = false,
        interactive: Bool = false
    ) -> some View {
        if #available(macOS 26.0, *) {
            let raw = clear ? Glass.clear : Glass.regular
            let tinted = tint.map { raw.tint($0) } ?? raw
            let finalGlass = interactive ? tinted.interactive() : tinted
            self.glassEffect(finalGlass, in: Capsule())
        } else {
            self
                .background(clear ? .ultraThinMaterial : .regularMaterial, in: Capsule())
                .overlay(
                    Capsule().strokeBorder(Color.white.opacity(0.28), lineWidth: 0.75)
                )
        }
    }
}

/// Subtle, airy frosted atmospheric wash behind glass cards so Liquid Glass
/// refracts soft storybook light without visual clutter.
public struct TahoeAmbientBackdrop: View {
    public let theme: StorybookTheme

    public init(theme: StorybookTheme) {
        self.theme = theme
    }

    public var body: some View {
        ZStack {
            Rectangle()
                .fill(.ultraThinMaterial)

            LinearGradient(
                colors: ambientColors,
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .opacity(0.22)
        }
        .ignoresSafeArea()
    }

    private var ambientColors: [Color] {
        switch theme {
        case .starryMeadow:
            return [
                Color(red: 0.24, green: 0.30, blue: 0.56),
                Color(red: 0.58, green: 0.48, blue: 0.68),
                Color(red: 0.30, green: 0.48, blue: 0.44)
            ]
        case .sleepyClouds:
            return [
                Color(red: 0.34, green: 0.28, blue: 0.58),
                Color(red: 0.76, green: 0.56, blue: 0.68),
                Color(red: 0.88, green: 0.76, blue: 0.76)
            ]
        case .moonlitForest:
            return [
                Color(red: 0.14, green: 0.28, blue: 0.40),
                Color(red: 0.22, green: 0.42, blue: 0.44),
                Color(red: 0.18, green: 0.34, blue: 0.30)
            ]
        case .quietHarbor:
            return [
                Color(red: 0.22, green: 0.32, blue: 0.52),
                Color(red: 0.72, green: 0.58, blue: 0.56),
                Color(red: 0.24, green: 0.40, blue: 0.54)
            ]
        }
    }
}

/// Brand mark combining a frosted keycap & twilight brush flourish.
public struct LittleStrokesMark: View {
    public var size: CGFloat = 28

    public init(size: CGFloat = 28) {
        self.size = size
    }

    public var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.26, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Color(red: 0.24, green: 0.28, blue: 0.54),
                            Color(red: 0.60, green: 0.46, blue: 0.68),
                            Color(red: 0.88, green: 0.64, blue: 0.58)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
            Image(systemName: "paintbrush.pointed.fill")
                .font(.system(size: size * 0.46, weight: .semibold))
                .foregroundStyle(Color(red: 1.0, green: 0.96, blue: 0.86))
                .rotationEffect(.degrees(-12))
        }
        .frame(width: size, height: size)
        .shadow(color: Color.black.opacity(0.14), radius: 4, y: 2)
    }
}
