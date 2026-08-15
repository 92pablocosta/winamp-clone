#!/usr/bin/env bash
# Assemble build/Winamp.app from the SwiftPM binary.
#
# There is no Xcode on this machine, so the bundle is put together by hand:
# binary, Info.plist, resources, ad-hoc signature.
set -euo pipefail

CONFIG=debug
if [[ "${1:-}" == "--release" ]]; then
    CONFIG=release
fi

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BUILD_DIR="$ROOT/.build/$CONFIG"
BIN="$BUILD_DIR/Winamp"
APP="$ROOT/build/Winamp.app"

VERSION="0.1.0"
BUNDLE_ID="com.pablo.winamp"
MIN_MACOS="14.0"

if [[ ! -x "$BIN" ]]; then
    echo "error: $BIN not found. Run 'swift build' first." >&2
    exit 1
fi

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

cp "$BIN" "$APP/Contents/MacOS/Winamp"

# SwiftPM emits resource bundles beside the binary; they must travel with it.
shopt -s nullglob
for bundle in "$BUILD_DIR"/*.bundle; do
    cp -R "$bundle" "$APP/Contents/Resources/"
done
shopt -u nullglob

# Our own resources: the generated base skin, icons, and so on.
if [[ -d "$ROOT/Resources" ]]; then
    cp -R "$ROOT/Resources/." "$APP/Contents/Resources/"
fi

# Application icon. Generated from the same palette as the skin, converted to
# an iconset and then to .icns. Regenerated only when missing, since it takes a
# second and never changes on its own.
ICON_BMP="$ROOT/build/icon.bmp"
ICNS="$ROOT/build/Winamp.icns"
if [[ ! -f "$ICNS" ]]; then
    if "$BUILD_DIR/GenBaseSkin" --icon "$ICON_BMP" >/dev/null 2>&1; then
        ICONSET="$ROOT/build/Winamp.iconset"
        rm -rf "$ICONSET"
        mkdir -p "$ICONSET"
        sips -s format png "$ICON_BMP" --out "$ICONSET/icon_512x512@2x.png" >/dev/null 2>&1
        for size in 16 32 128 256 512; do
            sips -z $size $size "$ICONSET/icon_512x512@2x.png" \
                --out "$ICONSET/icon_${size}x${size}.png" >/dev/null 2>&1
            sips -z $((size * 2)) $((size * 2)) "$ICONSET/icon_512x512@2x.png" \
                --out "$ICONSET/icon_${size}x${size}@2x.png" >/dev/null 2>&1
        done
        iconutil -c icns "$ICONSET" -o "$ICNS" >/dev/null 2>&1 || true
        rm -rf "$ICONSET"
    fi
fi
[[ -f "$ICNS" ]] && cp "$ICNS" "$APP/Contents/Resources/Winamp.icns"

cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>en</string>
    <key>CFBundleExecutable</key>
    <string>Winamp</string>
    <key>CFBundleIdentifier</key>
    <string>$BUNDLE_ID</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>Winamp</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>$VERSION</string>
    <key>CFBundleVersion</key>
    <string>$VERSION</string>
    <key>CFBundleIconFile</key>
    <string>Winamp</string>
    <key>CFBundleDocumentTypes</key>
    <array>
        <dict>
            <key>CFBundleTypeName</key>
            <string>Audio File</string>
            <key>CFBundleTypeRole</key>
            <string>Viewer</string>
            <key>LSHandlerRank</key>
            <string>Alternate</string>
            <key>LSItemContentTypes</key>
            <array>
                <string>public.mp3</string>
                <string>public.mpeg-4-audio</string>
                <string>public.aifc-audio</string>
                <string>public.aiff-audio</string>
                <string>com.microsoft.waveform-audio</string>
                <string>org.xiph.flac</string>
                <string>public.audio</string>
            </array>
        </dict>
        <dict>
            <key>CFBundleTypeName</key>
            <string>Winamp Skin</string>
            <key>CFBundleTypeRole</key>
            <string>Viewer</string>
            <key>LSHandlerRank</key>
            <string>Owner</string>
            <key>CFBundleTypeExtensions</key>
            <array>
                <string>wsz</string>
            </array>
        </dict>
    </array>
    <key>LSApplicationCategoryType</key>
    <string>public.app-category.music</string>
    <key>LSMinimumSystemVersion</key>
    <string>$MIN_MACOS</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSSupportsAutomaticTermination</key>
    <false/>
    <key>NSSupportsSuddenTermination</key>
    <false/>
</dict>
</plist>
PLIST

# Ad-hoc signature. Enough to launch locally; no developer account involved.
codesign --force --sign - "$APP" 2>/dev/null

echo "built $APP"
