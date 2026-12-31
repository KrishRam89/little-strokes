#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_NAME="EthiTypingApp"
DISPLAY_NAME="Ethi Typing App"
BUNDLE_ID="com.ethitypingapp.macos"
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

# Generate playful AppIcon.icns directly in Swift (PNG-backed ICNS, no iconutil dependency)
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

    let inset = s * 0.08
    let card = CGRect(x: inset, y: inset, width: s - inset * 2, height: s - inset * 2)
    let path = CGPath(roundedRect: card, cornerWidth: s * 0.22, cornerHeight: s * 0.22, transform: nil)
    ctx.addPath(path)
    ctx.clip()

    let grad = CGGradient(
        colorsSpace: cs,
        colors: [rgba(0.28, 0.76, 1.0), rgba(0.99, 0.56, 0.24)] as CFArray,
        locations: [0.0, 1.0]
    )!
    ctx.drawLinearGradient(grad, start: CGPoint(x: 0, y: s), end: CGPoint(x: s, y: 0), options: [])

    ctx.setFillColor(rgba(0.36, 0.78, 0.36))
    ctx.fillEllipse(in: CGRect(x: -s * 0.1, y: -s * 0.22, width: s * 1.2, height: s * 0.55))

    let badgeRect = CGRect(x: s * 0.24, y: s * 0.28, width: s * 0.52, height: s * 0.50)
    let badgePath = CGPath(roundedRect: badgeRect, cornerWidth: s * 0.12, cornerHeight: s * 0.12, transform: nil)
    ctx.setFillColor(rgba(1.0, 0.36, 0.38))
    ctx.addPath(badgePath)
    ctx.fillPath()
    ctx.setStrokeColor(rgba(1, 1, 1))
    ctx.setLineWidth(max(1.5, s * 0.032))
    ctx.addPath(badgePath)
    ctx.strokePath()

    let eyeR = s * 0.075
    let eyeY = s * 0.75
    for ex in [s * 0.41, s * 0.59] {
        ctx.setFillColor(rgba(1, 1, 1))
        ctx.fillEllipse(in: CGRect(x: ex - eyeR, y: eyeY - eyeR, width: eyeR * 2, height: eyeR * 2))
        ctx.setFillColor(rgba(0.15, 0.15, 0.20))
        let pr = eyeR * 0.48
        ctx.fillEllipse(in: CGRect(x: ex - pr, y: eyeY - pr, width: pr * 2, height: pr * 2))
    }

    ctx.setFillColor(rgba(1.0, 0.92, 0.25))
    ctx.fillEllipse(in: CGRect(x: s * 0.72, y: s * 0.74, width: s * 0.12, height: s * 0.12))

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
