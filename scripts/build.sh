#!/bin/bash
# Builds MAC Widgets with the Command Line Tools only, signs it locally and installs it.
# Usage: scripts/build.sh                     build, install to /Applications and open
#        scripts/build.sh --no-install        build and sign only
#        scripts/build.sh --package <folder>  build and sign only, and put the app in this folder
set -euo pipefail

fail() {
    echo "$1" >&2
    exit 1
}

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TOOLS="/Library/Developer/CommandLineTools"
# The macOS 27 SDK needs a SwiftUI plugin that only ships with Xcode, so use the one for macOS 26.
SDK="$TOOLS/SDKs/MacOSX26.sdk"

[[ "$(sw_vers -productVersion | cut -d. -f1)" -ge 26 ]] || fail "MAC Widgets needs macOS 26 or later."
[[ -x "$TOOLS/usr/bin/swift" ]] || fail "Apple's Command Line Tools are missing. Install them, then run this again:
    xcode-select --install"
[[ -d "$SDK" ]] || fail "The macOS 26 SDK is missing from the Command Line Tools.
Update them in System Settings > General > Software Update, or get them from
https://developer.apple.com/download/all/ and run this again."

VERSION="$(cat "$ROOT/VERSION")"
[[ "$VERSION" =~ ^([0-9]+)\.([0-9]+)\.([0-9]+)$ ]] || fail "VERSION must look like 2.1.0."
# Such as 20100 for 2.1.0, followed by the time. macOS only looks for new widgets when this number changes,
# so two builds must never share one.
BUILD="$((BASH_REMATCH[1] * 10000 + BASH_REMATCH[2] * 100 + BASH_REMATCH[3])).$(date +%s)"

INSTALL=1
SWIFT_OPTIONS=""
case "${1:-}" in
    "") ;;
    --no-install) INSTALL=0 ;;
    --package)
        [[ -n "${2:-}" ]] || fail "Usage: scripts/build.sh --package <folder>"
        INSTALL=0
        # Package managers build in a sandbox of their own, and macOS does not allow one inside another.
        SWIFT_OPTIONS="--disable-sandbox"
        ;;
    *) fail "Unknown option: $1" ;;
esac

# Always use the Command Line Tools, even when Xcode is installed too.
export DEVELOPER_DIR="$TOOLS"
export SDKROOT="$SDK"
# Stage outside the Desktop: Finder metadata there can make codesign fail.
CACHE="$HOME/Library/Caches/MACWidgets"
APP="$CACHE/stage/MAC Widgets.app"
APPEX="$APP/Contents/PlugIns/MACWidgetsExtension.appex"
SAVER="$APP/Contents/PlugIns/MAC Widgets.saver"
ICONSET="$CACHE/stage/MACWidgets.iconset"

# SWIFT_OPTIONS is empty or one option, so it must not be quoted.
build=("$TOOLS/usr/bin/swift" build $SWIFT_OPTIONS --package-path "$ROOT" --scratch-path "$CACHE/build" -c release)
"${build[@]}"
BIN="$("${build[@]}" --show-bin-path)"

rm -rf "$CACHE/stage"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" "$APPEX/Contents/MacOS" "$APPEX/Contents/Resources" "$ICONSET" \
    "$SAVER/Contents/MacOS" "$SAVER/Contents/Resources"
cp "$ROOT/Support/App-Info.plist" "$APP/Contents/Info.plist"
cp "$BIN/MACWidgetsApp" "$APP/Contents/MacOS/MAC Widgets"
cp "$ROOT/Support/Widget-Info.plist" "$APPEX/Contents/Info.plist"
cp "$BIN/MACWidgetsExtension" "$APPEX/Contents/MacOS/"
cp "$ROOT/Support/Saver-Info.plist" "$SAVER/Contents/Info.plist"
cp "$BIN/MACWidgetsSaver" "$SAVER/Contents/MacOS/"
# The small picture in System Settings.
cp "$ROOT/Support/SaverThumbnail.png" "$SAVER/Contents/Resources/thumbnail@2x.png"
sips -z 58 90 "$ROOT/Support/SaverThumbnail.png" --out "$SAVER/Contents/Resources/thumbnail.png" >/dev/null
cp "$ROOT/LICENSE" "$APP/Contents/Resources/"
# Caveat and its licence, in each bundle that draws widgets.
for BUNDLE in "$APP" "$APPEX" "$SAVER"; do
    mkdir -p "$BUNDLE/Contents/Resources/Fonts"
    cp "$ROOT/Support/Fonts/"* "$BUNDLE/Contents/Resources/Fonts/"
done
# Runs inside Apple's perl, which needs its own kind of processor code (arm64e). swift build cannot make that.
# A loadable bundle and not a dylib: Homebrew rewrites dylibs, which would break the signature of the app.
mkdir -p "$APP/Contents/Frameworks"
"$TOOLS/usr/bin/clang" -bundle -fobjc-arc -O2 -Wall -Wextra -framework Foundation \
    -arch arm64 -arch arm64e -arch x86_64 -isysroot "$SDK" -mmacosx-version-min=26.0 \
    "$ROOT/Sources/MediaBridge/MediaBridge.m" -o "$APP/Contents/Frameworks/MediaBridge.so"
for info in "$APP/Contents/Info.plist" "$APPEX/Contents/Info.plist" "$SAVER/Contents/Info.plist"; do
    plutil -replace CFBundleShortVersionString -string "$VERSION" "$info"
    plutil -replace CFBundleVersion -string "$BUILD" "$info"
done

# Up to 32 pixels a simpler drawing of the icon (scripts/icon.sh draws both).
icon() {
    local logo="$ROOT/Support/MACWidgets.png"
    if [[ "$1" -le 32 ]]; then logo="$ROOT/Support/MACWidgetsSmall.png"; fi
    sips -z "$1" "$1" "$logo" --out "$ICONSET/$2.png" >/dev/null
}
for size in 16 32 128 256 512; do
    icon "$size" "icon_${size}x${size}"
    icon $((size * 2)) "icon_${size}x${size}@2x"
done
iconutil -c icns -o "$APP/Contents/Resources/AppIcon.icns" "$ICONSET"
cp "$APP/Contents/Resources/AppIcon.icns" "$APPEX/Contents/Resources/"
xattr -cr "$APP"

# Inside out: what is inside first, then the app that contains it.
codesign --force --sign - --timestamp=none --options runtime "$APP/Contents/Frameworks/MediaBridge.so"
codesign --force --sign - --timestamp=none --options runtime "$SAVER"
codesign --force --sign - --timestamp=none --options runtime \
    --entitlements "$ROOT/Support/Widget.entitlements" "$APPEX"
codesign --force --sign - --timestamp=none --options runtime "$APP"
codesign --verify --deep --strict "$APP"
if [[ "${1:-}" == "--package" ]]; then
    mkdir -p "$2"
    ditto "$APP" "$2/MAC Widgets.app"
    APP="$2/MAC Widgets.app"
fi
echo "Built version $VERSION: $APP"

if [[ "$INSTALL" == 1 ]]; then "$ROOT/scripts/install.sh" "$APP"; fi
