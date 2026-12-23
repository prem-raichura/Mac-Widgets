#!/bin/bash
# Puts a built copy of MAC Widgets in /Applications, replaces an older one, and opens it.
# Usage: scripts/install.sh "<path to MAC Widgets.app>"
set -euo pipefail

APP="${1:?Usage: install.sh <path to MAC Widgets.app>}"
INSTALLED="/Applications/MAC Widgets.app"
LEGACY="/Applications/GoalWidgets.app"
LSREGISTER="/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister"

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
    echo "Another app is already at $INSTALLED. Move or rename it, then try again." >&2
    exit 1
fi

INSTALL_STAGE="$(mktemp -d /Applications/.macwidgets-install.XXXXXX)"
previous="$INSTALL_STAGE/previous.app"
cleanup_install() {
    if [[ -d "$previous" && ! -e "$INSTALLED" ]]; then
        mv "$previous" "$INSTALLED" || {
            echo "The old app could not be put back. Move it from $previous to $INSTALLED." >&2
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
    echo "MAC Widgets is still running. Quit it, then try again." >&2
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
