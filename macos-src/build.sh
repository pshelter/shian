#!/bin/bash
set -e

PROJECT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
WEB_DIR="$PROJECT_DIR/web"
ICON_SRC="$WEB_DIR/icons/icon-original.jpg"
APP_BUNDLE="$PROJECT_DIR/时安.app"

export TMPDIR=/tmp
TMP_DIR="/tmp/shian_build_$$"
mkdir -p "$TMP_DIR"

echo "1/4 生成 iOS & PWA 高清 PNG 图标..."
sips -s format png -z 1024 1024 "$ICON_SRC" --out "$WEB_DIR/icons/icon-1024.png" >/dev/null
sips -s format png -z 512 512   "$ICON_SRC" --out "$WEB_DIR/icons/icon-512.png"  >/dev/null
sips -s format png -z 192 192   "$ICON_SRC" --out "$WEB_DIR/icons/icon-192.png"  >/dev/null
sips -s format png -z 180 180   "$ICON_SRC" --out "$WEB_DIR/icons/apple-touch-icon-180.png" >/dev/null

echo "2/4 生成 macOS 圆角图标 (.icns)..."
SQUIRCLE_PNG="$TMP_DIR/macos-icon-1024.png"

swift - "$WEB_DIR/icons/icon-1024.png" "$SQUIRCLE_PNG" << 'EOF'
import Cocoa

let args = CommandLine.arguments
let srcPath = args[1]
let dstPath = args[2]

guard let srcImg = NSImage(contentsOfFile: srcPath) else {
    fputs("Failed to load source icon\n", stderr)
    exit(1)
}

let size = 1024
let colorSpace = CGColorSpaceCreateDeviceRGB()
guard let ctx = CGContext(
    data: nil,
    width: size,
    height: size,
    bitsPerComponent: 8,
    bytesPerRow: size * 4,
    space: colorSpace,
    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
) else {
    fputs("Failed to create CGContext\n", stderr)
    exit(1)
}

let nsCtx = NSGraphicsContext(cgContext: ctx, flipped: false)
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = nsCtx

NSColor.clear.set()
NSRect(x: 0, y: 0, width: size, height: size).fill()

let inset: CGFloat = 100
let rect = NSRect(x: inset, y: inset, width: CGFloat(size) - inset * 2, height: CGFloat(size) - inset * 2)
let path = NSBezierPath(roundedRect: rect, xRadius: 185, yRadius: 185)

let shadow = NSShadow()
shadow.shadowOffset = NSSize(width: 0, height: -14)
shadow.shadowBlurRadius = 26
shadow.shadowColor = NSColor(calibratedWhite: 0, alpha: 0.24)
shadow.set()

NSColor.white.setFill()
path.fill()

ctx.saveGState()
path.addClip()
srcImg.draw(in: rect, from: .zero, operation: .sourceOver, fraction: 1.0)
ctx.restoreGState()

NSGraphicsContext.restoreGraphicsState()

guard let cgImg = ctx.makeImage() else {
    fputs("Failed to make image\n", stderr)
    exit(1)
}
let rep = NSBitmapImageRep(cgImage: cgImg)
if let pngData = rep.representation(using: .png, properties: [:]) {
    try pngData.write(to: URL(fileURLWithPath: dstPath))
}
EOF

ICONSET="$TMP_DIR/AppIcon.iconset"
mkdir -p "$ICONSET"
sips -s format png -z 1024 1024 "$SQUIRCLE_PNG" --out "$ICONSET/1024.png" >/dev/null
sips -s format png -z 512 512   "$SQUIRCLE_PNG" --out "$ICONSET/512.png"  >/dev/null
sips -s format png -z 256 256   "$SQUIRCLE_PNG" --out "$ICONSET/256.png"  >/dev/null
sips -s format png -z 128 128   "$SQUIRCLE_PNG" --out "$ICONSET/128.png"  >/dev/null

ICNS_OUT="$TMP_DIR/AppIcon.icns"
python3 - "$ICONSET" "$ICNS_OUT" << 'PYEOF'
import os, struct, sys

iconset_dir, out_path = sys.argv[1], sys.argv[2]
entries = [
    (b"ic07", "128.png"),
    (b"ic08", "256.png"),
    (b"ic09", "512.png"),
    (b"ic10", "1024.png"),
]
chunks = []
for tag, fname in entries:
    with open(os.path.join(iconset_dir, fname), "rb") as f:
        data = f.read()
    chunks.append(tag + struct.pack(">I", len(data) + 8) + data)

body = b"".join(chunks)
with open(out_path, "wb") as f:
    f.write(b"icns" + struct.pack(">I", len(body) + 8) + body)
PYEOF

echo "3/4 编译并签名 Mac 原生应用「时安.app」(兼容 macOS 14+)..."
rm -rf "$APP_BUNDLE"
mkdir -p "$APP_BUNDLE/Contents/MacOS"
mkdir -p "$APP_BUNDLE/Contents/Resources/web"

swiftc -O -target arm64-apple-macosx14.0 "$PROJECT_DIR/macos-src/main.swift" -framework Cocoa -framework WebKit -o "$APP_BUNDLE/Contents/MacOS/ShiAn"
cp "$ICNS_OUT" "$APP_BUNDLE/Contents/Resources/AppIcon.icns"
cp -R "$WEB_DIR/" "$APP_BUNDLE/Contents/Resources/web/"

cat > "$APP_BUNDLE/Contents/Info.plist" << 'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleDevelopmentRegion</key>
  <string>zh_CN</string>
  <key>CFBundleExecutable</key>
  <string>ShiAn</string>
  <key>CFBundleIconFile</key>
  <string>AppIcon</string>
  <key>CFBundleIdentifier</key>
  <string>local.personal.shian</string>
  <key>CFBundleInfoDictionaryVersion</key>
  <string>6.0</string>
  <key>CFBundleName</key>
  <string>时安</string>
  <key>CFBundleDisplayName</key>
  <string>时安</string>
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
</dict>
</plist>
PLIST

xattr -cr "$APP_BUNDLE" 2>/dev/null || true
codesign --force --deep --sign - "$APP_BUNDLE"

echo "4/4 清理临时文件..."
rm -rf "$TMP_DIR"
touch "$APP_BUNDLE"

echo "✅ 构建完成：$APP_BUNDLE"
