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
