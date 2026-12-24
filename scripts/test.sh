#!/bin/bash
# Runs the tests with the same SDK and cache folder as build.sh.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# Always use the Command Line Tools, even when Xcode is installed too.
export DEVELOPER_DIR="/Library/Developer/CommandLineTools"
export SDKROOT="/Library/Developer/CommandLineTools/SDKs/MacOSX26.sdk"
# With an older SDK, swift does not find the Swift Testing macros by itself.
MACROS="/Library/Developer/CommandLineTools/usr/lib/swift/host/plugins/testing"
LOG="$(mktemp)"
trap 'rm -f "$LOG"' EXIT
swift test -Xswiftc -plugin-path -Xswiftc "$MACROS" --package-path "$ROOT" --scratch-path "$HOME/Library/Caches/MACWidgets/build" "$@" 2>&1 | tee "$LOG"

# A test program that quits in the middle still reports success. Each run that started must also say how it ended.
started="$(grep -c "Test run started" "$LOG" || true)"
ended="$(grep -c "Test run with" "$LOG" || true)"
if [[ "$started" != "$ended" ]]; then
    echo "Only $ended of $started test runs reached their end. Run the tests again." >&2
    exit 1
fi
