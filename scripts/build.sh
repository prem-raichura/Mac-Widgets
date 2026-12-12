#!/bin/bash
# Builds MAC Widgets with the Command Line Tools only, signs it locally and installs it.
# Usage: scripts/build.sh            build, install to /Applications and open
#        scripts/build.sh --no-install   build and sign only
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# The macOS 27 SDK needs a SwiftUI plugin that only ships with Xcode, so use 26.5.
# Always use the Command Line Tools, even when Xcode is installed too.
export DEVELOPER_DIR="/Library/Developer/CommandLineTools"
export SDKROOT="/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk"
# Stage outside the Desktop: Finder metadata there can make codesign fail.
CACHE="$HOME/Library/Caches/MACWidgets"
APP="$CACHE/stage/MAC Widgets.app"
APPEX="$APP/Contents/PlugIns/MACWidgetsExtension.appex"
ICONSET="$CACHE/stage/MACWidgets.iconset"
INSTALLED="/Applications/MAC Widgets.app"
LEGACY="/Applications/GoalWidgets.app"
LSREGISTER="/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister"

swift build --package-path "$ROOT" --scratch-path "$CACHE/build" -c release
BIN="$(swift build --package-path "$ROOT" --scratch-path "$CACHE/build" -c release --show-bin-path)"

rm -rf "$CACHE/stage"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" "$APPEX/Contents/MacOS" "$APPEX/Contents/Resources" "$ICONSET"
cp "$ROOT/Support/App-Info.plist" "$APP/Contents/Info.plist"
cp "$BIN/MACWidgetsApp" "$APP/Contents/MacOS/MAC Widgets"
cp "$ROOT/Support/Widget-Info.plist" "$APPEX/Contents/Info.plist"
cp "$BIN/MACWidgetsExtension" "$APPEX/Contents/MacOS/"
cp "$ROOT/LICENSE" "$APP/Contents/Resources/"

logo="$ROOT/Support/MACWidgets.png"
for size in 16 32 128 256 512; do
    retina=$((size * 2))
    sips -z "$size" "$size" "$logo" --out "$ICONSET/icon_${size}x${size}.png" >/dev/null
    sips -z "$retina" "$retina" "$logo" --out "$ICONSET/icon_${size}x${size}@2x.png" >/dev/null
done
iconutil -c icns -o "$APP/Contents/Resources/MACWidgets.icns" "$ICONSET"
cp "$APP/Contents/Resources/MACWidgets.icns" "$APPEX/Contents/Resources/"
xattr -cr "$APP"

# Inside out: the extension first, then the app that contains it.
codesign --force --sign - --timestamp=none --options runtime \
    --entitlements "$ROOT/Support/Widget.entitlements" "$APPEX"
codesign --force --sign - --timestamp=none --options runtime "$APP"
codesign --verify --deep --strict "$APP"
echo "Built $APP"

if [[ "${1:-}" == "--no-install" ]]; then exit 0; fi

is_our_app() {
    local identifier
    identifier="$(plutil -extract CFBundleIdentifier raw "$1/Contents/Info.plist" 2>/dev/null)" || return 1
    [[ "$identifier" == "local.macwidgets.app" || "$identifier" == "local.goalwidgets.app" ]]
}

unregister_legacy() {
    local old_extension="$1/Contents/PlugIns/GoalWidgetsExtension.appex"
    if [[ -d "$old_extension" ]]; then
        pluginkit -r "$old_extension" || true
        "$LSREGISTER" -u "$1" || true
    fi
}

if [[ -e "$INSTALLED" ]] && ! is_our_app "$INSTALLED"; then
    echo "An unrelated app already exists at $INSTALLED." >&2
    exit 1
fi

INSTALL_STAGE="$(mktemp -d /Applications/.macwidgets-install.XXXXXX)"
previous="$INSTALL_STAGE/previous.app"
cleanup_install() {
    if [[ -d "$previous" && ! -e "$INSTALLED" ]]; then
        mv "$previous" "$INSTALLED" || {
            echo "The previous app is available at $previous." >&2
            return
        }
    fi
    rm -rf "$INSTALL_STAGE"
}
trap cleanup_install EXIT

ditto "$APP" "$INSTALL_STAGE/MAC Widgets.app"
codesign --verify --deep --strict "$INSTALL_STAGE/MAC Widgets.app"
pkill -x GoalWidgetsApp || true
pkill -x GoalWidgetsExtension || true
pkill -x "MAC Widgets" || true
pkill -x MACWidgetsExtension || true
# Quitting takes a moment. Swapping the app before that could bring the old copy back to the front.
for _ in {1..50}; do
    pgrep -x "MAC Widgets" >/dev/null || break
    sleep 0.1
done
if pgrep -x "MAC Widgets" >/dev/null; then
    echo "MAC Widgets is still running. Quit it and run this script again." >&2
    exit 1
fi
if [[ -e "$INSTALLED" ]]; then
    unregister_legacy "$INSTALLED"
    mv "$INSTALLED" "$previous"
fi
mv "$INSTALL_STAGE/MAC Widgets.app" "$INSTALLED"

if [[ -d "$LEGACY" ]] && is_our_app "$LEGACY"; then
    unregister_legacy "$LEGACY"
    mv "$LEGACY" "$INSTALL_STAGE/legacy.app"
fi

"$LSREGISTER" -f "$INSTALLED"
open "$INSTALLED"
pluginkit -a "$INSTALLED/Contents/PlugIns/MACWidgetsExtension.appex"
echo "Installed $INSTALLED"
