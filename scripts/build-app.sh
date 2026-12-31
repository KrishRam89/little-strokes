#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_NAME="LittleStrokes"
DISPLAY_NAME="LittleStrokes"
BUNDLE_ID="com.littlestrokes.macos"
DIST_DIR="$ROOT_DIR/dist"
APP_BUNDLE="$DIST_DIR/$APP_NAME.app"
CONTENTS_DIR="$APP_BUNDLE/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RESOURCES_DIR="$CONTENTS_DIR/Resources"

echo "==> Building $APP_NAME (release)..."
cd "$ROOT_DIR"
swift build -c release ${SWIFT_BUILD_FLAGS:-}

BIN_PATH="$(swift build -c release ${SWIFT_BUILD_FLAGS:-} --show-bin-path)/$APP_NAME"
if [[ ! -f "$BIN_PATH" ]]; then
  echo "Error: compiled binary not found at $BIN_PATH" >&2
  exit 1
fi

echo "==> Packaging $APP_BUNDLE..."
rm -rf "$APP_BUNDLE"
mkdir -p "$MACOS_DIR" "$RESOURCES_DIR"

cp "$BIN_PATH" "$MACOS_DIR/$APP_NAME"
chmod +x "$MACOS_DIR/$APP_NAME"

# Generate LittleStrokes AppIcon.icns directly in Swift (macOS Tahoe glass squircle + crescent moon + brushstroke)
ICON_SCRIPT="$DIST_DIR/gen-icon.swift"
cat > "$ICON_SCRIPT" <<'SWIFT'
import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

let outICNS = CommandLine.arguments[1]
let chunks: [(String, Int)] = [
    ("ic07", 128),
    ("ic08", 256),
    ("ic09", 512),
    ("ic10", 1024)
]

let cs = CGColorSpace(name: CGColorSpace.sRGB)!

func rgba(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1.0) -> CGColor {
    CGColor(colorSpace: cs, components: [r, g, b, a])!
}

func appendUInt32BE(_ data: inout Data, _ value: UInt32) {
    var be = value.bigEndian
    withUnsafeBytes(of: &be) { data.append(contentsOf: $0) }
}

var body = Data()

for (tag, px) in chunks {
    let s = CGFloat(px)
    guard let ctx = CGContext(
        data: nil, width: px, height: px, bitsPerComponent: 8, bytesPerRow: 0,
        space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else { continue }

    ctx.setAllowsAntialiasing(true)
    ctx.setShouldAntialias(true)

    // macOS Tahoe squircle frame
    let inset = s * 0.08
    let card = CGRect(x: inset, y: inset, width: s - inset * 2, height: s - inset * 2)
    let squircle = CGPath(roundedRect: card, cornerWidth: s * 0.22, cornerHeight: s * 0.22, transform: nil)
    ctx.addPath(squircle)
    ctx.clip()

    // Dreamy twilight storybook gradient
    let grad = CGGradient(
        colorsSpace: cs,
        colors: [
            rgba(0.15, 0.19, 0.38),
            rgba(0.41, 0.35, 0.58),
            rgba(0.84, 0.61, 0.60)
        ] as CFArray,
        locations: [0.0, 0.55, 1.0]
    )!
    ctx.drawLinearGradient(grad, start: CGPoint(x: 0, y: s), end: CGPoint(x: s, y: 0), options: [])

    // Soft glass rim highlight at top
    ctx.setStrokeColor(rgba(1, 1, 1, 0.32))
    ctx.setLineWidth(max(2, s * 0.018))
    ctx.addPath(squircle)
    ctx.strokePath()

    // Frosted translucent keycap tile in center
    let keyRect = CGRect(x: s * 0.23, y: s * 0.24, width: s * 0.54, height: s * 0.52)
    let keyPath = CGPath(roundedRect: keyRect, cornerWidth: s * 0.13, cornerHeight: s * 0.13, transform: nil)
    ctx.setFillColor(rgba(1, 1, 1, 0.22))
    ctx.addPath(keyPath)
    ctx.fillPath()
    ctx.setStrokeColor(rgba(1, 1, 1, 0.68))
    ctx.setLineWidth(max(2, s * 0.022))
    ctx.addPath(keyPath)
    ctx.strokePath()

    // Flowing colorful abstract brushstroke ribbon across the keycap ("LittleStrokes")
    ctx.saveGState()
    ctx.setLineCap(.round)
    ctx.setLineJoin(.round)

    let ribbon1 = CGMutablePath()
    ribbon1.move(to: CGPoint(x: s * 0.22, y: s * 0.36))
    ribbon1.addCurve(
        to: CGPoint(x: s * 0.79, y: s * 0.60),
        control1: CGPoint(x: s * 0.42, y: s * 0.66),
        control2: CGPoint(x: s * 0.58, y: s * 0.26)
    )
    ctx.setStrokeColor(rgba(1.0, 0.78, 0.42, 0.94))
    ctx.setLineWidth(max(5, s * 0.088))
    ctx.addPath(ribbon1)
    ctx.strokePath()

    let ribbon2 = CGMutablePath()
    ribbon2.move(to: CGPoint(x: s * 0.28, y: s * 0.52))
    ribbon2.addCurve(
        to: CGPoint(x: s * 0.74, y: s * 0.42),
        control1: CGPoint(x: s * 0.48, y: s * 0.32),
        control2: CGPoint(x: s * 0.60, y: s * 0.64)
    )
    ctx.setStrokeColor(rgba(0.96, 0.46, 0.48, 0.88))
    ctx.setLineWidth(max(4, s * 0.056))
    ctx.addPath(ribbon2)
    ctx.strokePath()
    ctx.restoreGState()

    // Soft glowing crescent moon dot & gentle stars in upper sky
    let moonR = s * 0.072
    let moonC = CGPoint(x: s * 0.31, y: s * 0.79)
    ctx.setFillColor(rgba(1.0, 0.95, 0.78, 0.95))
    ctx.fillEllipse(in: CGRect(x: moonC.x - moonR, y: moonC.y - moonR, width: moonR * 2, height: moonR * 2))

    for (sx, sy, sr) in [(0.72, 0.80, 0.022), (0.80, 0.72, 0.015), (0.64, 0.84, 0.014)] as [(CGFloat, CGFloat, CGFloat)] {
        ctx.setFillColor(rgba(1.0, 0.97, 0.86, 0.90))
        ctx.fillEllipse(in: CGRect(x: (sx - sr) * s, y: (sy - sr) * s, width: sr * 2 * s, height: sr * 2 * s))
    }

    if let img = ctx.makeImage() {
        let pngBuf = NSMutableData()
        if let dest = CGImageDestinationCreateWithData(pngBuf as CFMutableData, UTType.png.identifier as CFString, 1, nil) {
            CGImageDestinationAddImage(dest, img, nil)
            if CGImageDestinationFinalize(dest) {
                let pngData = pngBuf as Data
                body.append(contentsOf: tag.utf8)
                appendUInt32BE(&body, UInt32(8 + pngData.count))
                body.append(pngData)
            }
        }
    }
}

var icns = Data("icns".utf8)
appendUInt32BE(&icns, UInt32(8 + body.count))
icns.append(body)
try icns.write(to: URL(fileURLWithPath: outICNS), options: .atomic)
SWIFT

swift "$ICON_SCRIPT" "$RESOURCES_DIR/AppIcon.icns"
rm -f "$ICON_SCRIPT"

cat > "$CONTENTS_DIR/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>en</string>
    <key>CFBundleDisplayName</key>
    <string>$DISPLAY_NAME</string>
    <key>CFBundleExecutable</key>
    <string>$APP_NAME</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>$BUNDLE_ID</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>$DISPLAY_NAME</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>1.0.0</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSSupportsAutomaticGraphicsSwitching</key>
    <true/>
</dict>
</plist>
EOF

# Ad-hoc sign so macOS Accessibility permissions persist cleanly across launches
codesign --force --deep --sign - "$APP_BUNDLE" >/dev/null 2>&1 || true

echo "==> Done! App bundle created at:"
echo "    $APP_BUNDLE"
