#!/bin/bash

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
BUILD_DIR="$(mktemp -d)"

cleanup() {
    rm -rf "$BUILD_DIR"
}
trap cleanup EXIT

xcrun swiftc -warnings-as-errors -O -framework CoreAudio \
    "$ROOT_DIR/Sources/AudioInputGuard.swift" \
    -o "$BUILD_DIR/audio-input-guard"

"$BUILD_DIR/audio-input-guard" --help >/dev/null
"$BUILD_DIR/audio-input-guard" --list

echo "Build and command checks passed."
