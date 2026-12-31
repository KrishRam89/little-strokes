import SwiftUI
import AppKit
import UniformTypeIdentifiers
import LittleStrokesCore

@MainActor
public final class ArtStudioViewModel: ObservableObject {
    @Published public var config = ArtConfiguration()
    @Published public var previewImage: NSImage?
    @Published public var isRendering: Bool = false
    @Published public var exportStatus: String?

    private var lastRenderedKey: String = ""

    public init() {}

    public func renderPreview(for session: TypingSession, force: Bool = false) {
        let key = "\(session.id.uuidString)-\(config.style.rawValue)-\(config.palette.rawValue)-\(config.seed)-\(config.includeGalleryFrame)-\(config.customCaption)"
        if !force && key == lastRenderedKey && previewImage != nil {
            return
        }
        lastRenderedKey = key
        isRendering = true

        let currentConfig = config
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let cgImage = AbstractArtRenderer.renderImage(
                session: session,
                config: currentConfig,
                width: 1200,
                height: 800
            )
            DispatchQueue.main.async {
                if let cgImage {
                    self?.previewImage = NSImage(cgImage: cgImage, size: NSSize(width: 1200, height: 800))
                }
                self?.isRendering = false
            }
        }
    }

    public func exportHighResPNG(for session: TypingSession) {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.png]
        let safeTitle = session.title
            .replacingOccurrences(of: "[^A-Za-z0-9\\-_ ]", with: "", options: .regularExpression)
            .replacingOccurrences(of: " ", with: "-")
        panel.nameFieldStringValue = "LittleStrokes-\(safeTitle)-\(config.style.rawValue).png"
        panel.title = "Export LittleStrokes Artwork"

        guard panel.runModal() == .OK, let url = panel.url else { return }

        let currentConfig = config
        exportStatus = "Rendering 3000×2000 artwork..."

        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let data = AbstractArtRenderer.renderPNGData(
                session: session,
                config: currentConfig,
                width: 3000,
                height: 2000
            )
            DispatchQueue.main.async {
                if let data {
                    do {
                        try data.write(to: url, options: .atomic)
                        self?.exportStatus = "Saved \(url.lastPathComponent)"
                    } catch {
                        self?.exportStatus = "Export failed: \(error.localizedDescription)"
                    }
                } else {
                    self?.exportStatus = "Could not render artwork."
                }
            }
        }
    }
}

public struct ArtStudioView: View {
    public let session: TypingSession
    @ObservedObject public var model: ArtStudioViewModel

    public init(session: TypingSession, model: ArtStudioViewModel) {
        self.session = session
        self.model = model
    }

    public var body: some View {
        HStack(spacing: 18) {
            // Left: Museum-Clean Art Preview Stage
            VStack(spacing: 14) {
                ZStack {
                    if let nsImage = model.previewImage {
                        Image(nsImage: nsImage)
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            .shadow(color: Color.black.opacity(0.20), radius: 22, y: 10)
                            .padding(20)
                    } else {
                        ProgressView("Painting hand movement artwork...")
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .tahoeGlassCard(cornerRadius: 22)

                // Compact Frosted Hand-Movement Analytics Bar
                HStack(spacing: 16) {
                    StatBadge(title: "Keys", value: "\(session.keystrokeCount)", icon: "keyboard")
                    StatBadge(title: "Travel", value: String(format: "%.1f×", session.handTravelDistance), icon: "point.topleft.down.to.point.bottomright.curvepath")
                    StatBadge(title: "Balance", value: balanceLabel, icon: "hand.raised.fingers.spread")
                    StatBadge(title: "Chord", value: "\(session.maxChordSize) keys", icon: "sparkles")
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 11)
                .tahoeGlassCard(cornerRadius: 16)
            }

            // Right: Sleek Frosted Tahoe Inspector Panel
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Art Studio")
                            .font(.system(.title3, design: .rounded).bold())
                        Text("Shaped directly by hand movement across the keyboard.")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }

                    // Art Style Selector
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Style")
                            .font(.caption.weight(.semibold))
                            .foregroundColor(.secondary)
                        ForEach(ArtStyle.allCases) { style in
                            Button {
                                model.config.style = style
                            } label: {
                                HStack(spacing: 10) {
                                    Image(systemName: model.config.style == style ? "checkmark.circle.fill" : "circle")
                                        .font(.caption)
                                        .foregroundColor(model.config.style == style ? .accentColor : .secondary)
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text(style.displayName)
                                            .font(.subheadline.weight(.medium))
                                            .foregroundColor(.primary)
                                        Text(style.subtitle)
                                            .font(.caption2)
                                            .foregroundColor(.secondary)
                                            .lineLimit(2)
                                    }
                                    Spacer()
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 7)
                                .background(
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .fill(model.config.style == style ? Color.accentColor.opacity(0.12) : Color.clear)
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    Divider().opacity(0.4)

                    // Palette Selector
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Palette")
                            .font(.caption.weight(.semibold))
                            .foregroundColor(.secondary)
                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                            ForEach(ArtPalette.allCases) { palette in
                                Button {
                                    model.config.palette = palette
                                } label: {
                                    VStack(alignment: .leading, spacing: 5) {
                                        HStack(spacing: 3) {
                                            ForEach(Array(swatches(for: palette).enumerated()), id: \.offset) { _, color in
                                                Circle()
                                                    .fill(color)
                                                    .frame(width: 11, height: 11)
                                            }
                                        }
                                        Text(palette.displayName)
                                            .font(.caption2.weight(.semibold))
                                            .foregroundColor(.primary)
                                            .lineLimit(1)
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(8)
                                    .background(
                                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                                            .fill(model.config.palette == palette ? Color.accentColor.opacity(0.14) : Color.primary.opacity(0.04))
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                                            .strokeBorder(model.config.palette == palette ? Color.accentColor.opacity(0.6) : Color.clear, lineWidth: 1)
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    Divider().opacity(0.4)

                    // Frame & Variation
                    VStack(alignment: .leading, spacing: 10) {
                        Toggle("Gallery Mat Frame", isOn: $model.config.includeGalleryFrame)
                            .font(.subheadline.weight(.medium))

                        if model.config.includeGalleryFrame {
                            TextField("Custom Title (optional)", text: $model.config.customCaption)
                                .textFieldStyle(.roundedBorder)
                        }

                        Button {
                            model.config.seed = UInt64.random(in: 1...999_999)
                        } label: {
                            Label("New Variation", systemImage: "wand.and.stars")
                                .font(.subheadline.weight(.medium))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 8)
                                .tahoeGlassPill(interactive: true)
                        }
                        .buttonStyle(.plain)
                    }

                    Divider().opacity(0.4)

                    // Print-Ready Export CTA
                    VStack(alignment: .leading, spacing: 8) {
                        Button {
                            model.exportHighResPNG(for: session)
                        } label: {
                            Label("Export Print PNG", systemImage: "square.and.arrow.down.fill")
                                .font(.subheadline.weight(.semibold))
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .tahoeGlassPill(tint: Color.accentColor.opacity(0.70), interactive: true)
                        }
                        .buttonStyle(.plain)

                        Text("3000 × 2000 px archival PNG")
                            .font(.caption2)
                            .foregroundColor(.secondary)
                            .frame(maxWidth: .infinity, alignment: .center)

                        if let status = model.exportStatus {
                            Text(status)
                                .font(.caption)
                                .foregroundColor(.secondary)
                                .frame(maxWidth: .infinity, alignment: .center)
                        }
                    }
                }
                .padding(18)
            }
            .frame(width: 280)
            .tahoeGlassCard(cornerRadius: 22)
        }
        .padding(20)
        .onAppear {
            model.renderPreview(for: session)
        }
        .onChange(of: session.id) {
            model.config.customCaption = ""
            model.renderPreview(for: session, force: true)
        }
        .onChange(of: model.config) {
            model.renderPreview(for: session)
        }
    }

    private var balanceLabel: String {
        let rightPct = Int((session.leftRightBalance * 100).rounded())
        let leftPct = 100 - rightPct
        return "\(leftPct)L / \(rightPct)R"
    }

    private func swatches(for palette: ArtPalette) -> [Color] {
        switch palette {
        case .sunsetCoral: return [Color(hex: 0xFF5E5B), Color(hex: 0xFF9F1C), Color(hex: 0x7B2CBF), Color(hex: 0x2EC4B6)]
        case .oceanBreeze: return [Color(hex: 0x0077B6), Color(hex: 0x00B4D8), Color(hex: 0x2A9D8F), Color(hex: 0xF4A261)]
        case .midCentury: return [Color(hex: 0xD64045), Color(hex: 0xE9B44C), Color(hex: 0x1D6F72), Color(hex: 0x3D405B)]
        case .pastelDream: return [Color(hex: 0xFF8FAB), Color(hex: 0xA0C4FF), Color(hex: 0xBDB2FF), Color(hex: 0xCAFFBF)]
        case .neonMidnight: return [Color(hex: 0x00F5D4), Color(hex: 0xF15BB5), Color(hex: 0xFEE440), Color(hex: 0x9B5DE5)]
        case .earthTerracotta: return [Color(hex: 0xC8553D), Color(hex: 0xF28F3B), Color(hex: 0x588B8B), Color(hex: 0x6B8F71)]
        }
    }
}

private struct StatBadge: View {
    let title: String
    let value: String
    let icon: String

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
                .font(.caption)
                .foregroundColor(.accentColor)
            VStack(alignment: .leading, spacing: 1) {
                Text(value)
                    .font(.caption.weight(.bold))
                Text(title)
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private extension Color {
    init(hex: UInt32) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255.0,
            green: Double((hex >> 8) & 0xFF) / 255.0,
            blue: Double(hex & 0xFF) / 255.0
        )
    }
}
