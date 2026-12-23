#!/bin/bash
# Draws Support/MACWidgets.png and Support/MACWidgetsSmall.png again. Only needed after a change of the mark or the icon.
# Usage: scripts/icon.sh [folder]
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
export DEVELOPER_DIR="/Library/Developer/CommandLineTools"
export SDKROOT="/Library/Developer/CommandLineTools/SDKs/MacOSX26.sdk"
TOOL="$(mktemp -d)"
trap 'rm -rf "$TOOL"' EXIT
swiftc -parse-as-library -swift-version 6 "$ROOT/scripts/icon.swift" "$ROOT/Sources/MACWidgetsCards/RingMark.swift" -o "$TOOL/icon"
"$TOOL/icon" "${1:-$ROOT/Support}"
