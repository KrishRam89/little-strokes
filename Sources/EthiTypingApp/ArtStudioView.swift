import SwiftUI
import AppKit
import UniformTypeIdentifiers
import EthiCore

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
        panel.nameFieldStringValue = "\(safeTitle)-\(config.style.rawValue).png"
        panel.title = "Export Abstract Keyboard Art"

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
                        self?.exportStatus = "Saved to \(url.lastPathComponent)"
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
        HSplitView {
            // Left: Live High-Res Art Canvas Preview
            VStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(Color(NSColor.underPageBackgroundColor))

                    if let nsImage = model.previewImage {
                        Image(nsImage: nsImage)
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                            .shadow(color: Color.black.opacity(0.18), radius: 14, y: 6)
                            .padding(18)
                    } else {
                        ProgressView("Painting hand movement artwork...")
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)

                // Session Hand-Movement Analytics Strip
                HStack(spacing: 16) {
                    StatBadge(title: "Keystrokes", value: "\(session.keystrokeCount)", icon: "keyboard")
                    StatBadge(title: "Hand Travel", value: String(format: "%.1f×", session.handTravelDistance), icon: "point.topleft.down.to.point.bottomright.curvepath")
                    StatBadge(title: "Left / Right", value: balanceLabel, icon: "hand.raised.fingers.spread")
                    StatBadge(title: "Biggest Smash", value: "\(session.maxChordSize) keys", icon: "sparkles")
                    StatBadge(title: "Cars & Animals", value: "\(session.vehicleCount + session.animalCount)", icon: "car.fill")
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(Color(NSColor.controlBackgroundColor))
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            .padding(16)
            .frame(minWidth: 460)

            // Right: Art Style & Export Controls
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Abstract Art Studio")
                            .font(.title3.bold())
                        Text("Generates unique art directly from how your child's hands moved across the keyboard.")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Text("Art Style")
                            .font(.subheadline.weight(.semibold))
                        ForEach(ArtStyle.allCases) { style in
                            Button {
                                model.config.style = style
                            } label: {
                                HStack(alignment: .top, spacing: 10) {
                                    Image(systemName: model.config.style == style ? "checkmark.circle.fill" : "circle")
                                        .foregroundColor(model.config.style == style ? .accentColor : .secondary)
                                        .padding(.top, 2)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(style.displayName)
                                            .font(.subheadline.weight(.medium))
                                            .foregroundColor(.primary)
                                        Text(style.subtitle)
                                            .font(.caption2)
                                            .foregroundColor(.secondary)
                                            .fixedSize(horizontal: false, vertical: true)
                                    }
                                    Spacer()
                                }
                                .padding(8)
                                .background(model.config.style == style ? Color.accentColor.opacity(0.10) : Color.clear)
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    Divider()

                    VStack(alignment: .leading, spacing: 8) {
                        Text("Color Palette")
                            .font(.subheadline.weight(.semibold))
                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                            ForEach(ArtPalette.allCases) { palette in
                                Button {
                                    model.config.palette = palette
                                } label: {
                                    VStack(alignment: .leading, spacing: 6) {
                                        HStack(spacing: 3) {
                                            ForEach(Array(swatches(for: palette).enumerated()), id: \.offset) { _, color in
                                                Circle()
                                                    .fill(color)
                                                    .frame(width: 12, height: 12)
                                            }
                                        }
                                        Text(palette.displayName)
                                            .font(.caption.weight(.medium))
                                            .foregroundColor(.primary)
                                            .lineLimit(1)
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(8)
                                    .background(model.config.palette == palette ? Color.accentColor.opacity(0.14) : Color(NSColor.controlBackgroundColor))
                                    .clipShape(RoundedRectangle(cornerRadius: 8))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 8)
                                            .stroke(model.config.palette == palette ? Color.accentColor : Color.primary.opacity(0.08), lineWidth: 1)
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    Divider()

                    VStack(alignment: .leading, spacing: 10) {
                        Toggle("Gallery Mat Frame & Plaque", isOn: $model.config.includeGalleryFrame)
                            .font(.subheadline.weight(.medium))

                        if model.config.includeGalleryFrame {
                            TextField("Custom Artwork Title (optional)", text: $model.config.customCaption)
                                .textFieldStyle(.roundedBorder)
                        }

                        Button {
                            model.config.seed = UInt64.random(in: 1...999_999)
                        } label: {
                            Label("New Artistic Variation", systemImage: "wand.and.stars")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                    }

                    Divider()

                    VStack(alignment: .leading, spacing: 8) {
                        Button {
                            model.exportHighResPNG(for: session)
                        } label: {
                            Label("Export Print-Ready PNG (3000×2000)", systemImage: "square.and.arrow.down.fill")
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 4)
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.large)

                        if let status = model.exportStatus {
                            Text(status)
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                }
                .padding(16)
            }
            .frame(minWidth: 270, idealWidth: 295, maxWidth: 330)
        }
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
