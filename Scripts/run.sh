#!/usr/bin/env bash
# Build, bundle, launch.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

# A previous copy still running would keep the old binary on screen.
pkill -x Winamp 2>/dev/null || true

if [[ "${1:-}" == "--release" ]]; then
    swift build -c release
    ./Scripts/bundle.sh --release
else
    swift build
    ./Scripts/bundle.sh
fi

open ./build/Winamp.app
