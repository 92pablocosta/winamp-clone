#!/usr/bin/env bash
# Render the main window offscreen to a PNG and report its size.
#
# Screen capture needs a Screen Recording grant and photographs whatever is on
# top; this runs the view code itself, which is what a coordinate check wants.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

OUT="${1:-/tmp/winamp-shot.png}"

swift build >/dev/null
./Scripts/bundle.sh >/dev/null
./build/Winamp.app/Contents/MacOS/Winamp --render "$OUT"

# A doubled copy is easier to inspect than the 275x116 original.
sips -s format png -Z 825 "$OUT" --out "${OUT%.png}-2x.png" >/dev/null 2>&1 || true
echo "also wrote ${OUT%.png}-2x.png"
