#!/bin/bash

set -euo pipefail

LABEL="io.github.daniel-p-green.audio-input-guard"
INSTALL_DIR="$HOME/Library/Application Support/AudioInputGuard"
PLIST="$HOME/Library/LaunchAgents/$LABEL.plist"

launchctl bootout "gui/$(id -u)/$LABEL" 2>/dev/null || true
rm -f "$PLIST"
rm -rf "$INSTALL_DIR"

echo "Audio Input Guard has been removed."
echo "Logs remain in $HOME/Library/Logs/AudioInputGuard and can be deleted safely."
