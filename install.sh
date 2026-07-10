#!/bin/bash

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")" && pwd)"
DEVICE_NAME="${1:-}"
LABEL="io.github.daniel-p-green.audio-input-guard"
INSTALL_DIR="$HOME/Library/Application Support/AudioInputGuard"
BINARY="$INSTALL_DIR/audio-input-guard"
PLIST="$HOME/Library/LaunchAgents/$LABEL.plist"
LOG_DIR="$HOME/Library/Logs/AudioInputGuard"
BUILD_DIR="$(mktemp -d)"

cleanup() {
    rm -rf "$BUILD_DIR"
}
trap cleanup EXIT

if ! xcrun --find swiftc >/dev/null 2>&1; then
    echo "Swift compiler not found. Install Apple's Command Line Tools with:"
    echo "  xcode-select --install"
    exit 1
fi

xcrun swiftc -O -framework CoreAudio \
    "$ROOT_DIR/Sources/AudioInputGuard.swift" \
    -o "$BUILD_DIR/audio-input-guard"

if [[ -z "$DEVICE_NAME" ]]; then
    echo "Choose one of these connected input devices:"
    echo
    "$BUILD_DIR/audio-input-guard" --list
    echo
    echo "Then install with the exact name in quotes, for example:"
    echo "  ./install.sh \"RØDE PodMic USB\""
    exit 64
fi

if ! "$BUILD_DIR/audio-input-guard" --list | grep -Fxq "$DEVICE_NAME"; then
    echo "Input device not found: $DEVICE_NAME"
    echo "Connect it and run ./install.sh without arguments to list available names."
    exit 1
fi

mkdir -p "$INSTALL_DIR" "$HOME/Library/LaunchAgents" "$LOG_DIR"
install -m 755 "$BUILD_DIR/audio-input-guard" "$BINARY"
codesign --force --sign - "$BINARY" >/dev/null 2>&1

launchctl bootout "gui/$(id -u)/$LABEL" 2>/dev/null || true
rm -f "$PLIST"
plutil -create xml1 "$PLIST"
plutil -insert Label -string "$LABEL" "$PLIST"
plutil -insert ProgramArguments -array "$PLIST"
plutil -insert ProgramArguments.0 -string "$BINARY" "$PLIST"
plutil -insert ProgramArguments.1 -string "--device" "$PLIST"
plutil -insert ProgramArguments.2 -string "$DEVICE_NAME" "$PLIST"
plutil -insert RunAtLoad -bool true "$PLIST"
plutil -insert KeepAlive -bool true "$PLIST"
plutil -insert ProcessType -string Background "$PLIST"
plutil -insert StandardOutPath -string "$LOG_DIR/output.log" "$PLIST"
plutil -insert StandardErrorPath -string "$LOG_DIR/error.log" "$PLIST"
plutil -lint "$PLIST" >/dev/null

launchctl bootstrap "gui/$(id -u)" "$PLIST"
launchctl enable "gui/$(id -u)/$LABEL"
launchctl kickstart -k "gui/$(id -u)/$LABEL"

sleep 1
if ! launchctl print "gui/$(id -u)/$LABEL" 2>/dev/null | grep -q "state = running"; then
    echo "The guard was installed but is not running. Check $LOG_DIR/error.log"
    exit 1
fi

echo "Installed Audio Input Guard."
echo "Preferred input: $DEVICE_NAME"
echo "It is running now and will start automatically when you log in."
