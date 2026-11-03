#!/bin/bash
# Builds VolumePad.app.
#
#   ./scripts/build-app.sh             build/VolumePad.app, for this Mac
#   ./scripts/build-app.sh --install   the same, then copies it to /Applications
#   ./scripts/build-app.sh --release   dist/VolumePad-<version>.zip, a universal app for publishing
set -euo pipefail
cd "$(dirname "$0")/.."

BUNDLE_ID=com.rabu.VolumePad
mode=${1:-}

# A real signing identity keeps the Accessibility permission across rebuilds. Without one, sign ad hoc.
identity=$(security find-identity -v -p codesigning | sed -n 's/^ *1) [0-9A-F]* "\(.*\)"$/\1/p')

cdhash() {
    codesign -dvvv "$1" 2>&1 | sed -n 's/^CDHash=//p' || true
}

assemble() {
    local binary=$1 app=$2
    rm -rf "$app"
    mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
    cp "$binary" "$app/Contents/MacOS/VolumePad"
    cp Resources/Info.plist "$app/Contents/Info.plist"
    cp Resources/AppIcon.icns "$app/Contents/Resources/AppIcon.icns"
    codesign --force --sign "${identity:--}" "$app"
}

if [[ "$mode" == "--release" ]]; then
    architectures=(--arch arm64 --arch x86_64)
    swift build -c release "${architectures[@]}"
    assemble "$(swift build -c release "${architectures[@]}" --show-bin-path)/VolumePad" dist/VolumePad.app

    version=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' Resources/Info.plist)
    zip="dist/VolumePad-$version.zip"
    rm -f "$zip"
    # Without these flags, metadata lands inside the bundle as ._ files. Unzip tools other than
    # Finder's leave those in place, which breaks the code signature.
    ditto -c -k --norsrc --noextattr --noacl --keepParent dist/VolumePad.app "$zip"
    # A second copy with the same bundle ID on disk can confuse Launch Services about which one to open.
    rm -rf dist/VolumePad.app
    echo "Built $zip"
    shasum -a 256 "$zip"
    exit 0
fi

APP=build/VolumePad.app
previous_hash=$(cdhash "$APP")

swift build -c release
assemble "$(swift build -c release --show-bin-path)/VolumePad" "$APP"

# An ad hoc signature changes with the code, and macOS ties the permission to it. The old entry would
# still look switched on in System Settings without working, so clear it.
current_hash=$(cdhash "$APP")
if [[ -z "$identity" && -n "$previous_hash" && "$previous_hash" != "$current_hash" ]]; then
    tccutil reset Accessibility "$BUNDLE_ID" >/dev/null 2>&1 || true
    echo "Code changed: allow VolumePad in Accessibility again the next time it opens."
fi

if [[ "$mode" == "--install" ]]; then
    pkill -x VolumePad || true
    rm -rf /Applications/VolumePad.app
    cp -R "$APP" /Applications/
    APP=/Applications/VolumePad.app
fi

echo "Built $APP"
