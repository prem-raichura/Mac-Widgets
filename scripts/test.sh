#!/bin/bash
# Runs the tests with the same SDK and cache folder as build.sh.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# Always use the Command Line Tools, even when Xcode is installed too.
export DEVELOPER_DIR="/Library/Developer/CommandLineTools"
export SDKROOT="/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk"
# With an older SDK, swift does not find the Swift Testing macros by itself.
MACROS="/Library/Developer/CommandLineTools/usr/lib/swift/host/plugins/testing"
exec swift test -Xswiftc -plugin-path -Xswiftc "$MACROS" --package-path "$ROOT" --scratch-path "$HOME/Library/Caches/MACWidgets/build" "$@"
