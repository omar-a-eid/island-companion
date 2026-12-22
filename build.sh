#!/bin/zsh
# Builds dist/Island Companion.app for this Mac.
# Set SIGN_AS to a certificate name so that macOS keeps the app's permissions between builds.
set -euo pipefail
cd "${0:A:h}"
SIGN_AS="${SIGN_AS:--}"
# SwiftUI's compiler plugin comes only with Xcode, not with the Command Line Tools.
XCODE="${XCODE:-/Applications/Xcode.app}"
if [[ "${DEVELOPER_DIR:-$(xcode-select -p 2>/dev/null)}" != *.app/* ]]; then
  [[ -d "$XCODE" ]] || { echo "This needs Xcode, free in the App Store. Install it, open it once, then run this again."; exit 1; }
  export DEVELOPER_DIR="$XCODE/Contents/Developer"
fi
SDK="$(xcrun --sdk macosx --show-sdk-version)"
(( ${SDK%%.*} >= 26 )) || { echo "This needs the macOS 26 SDK or newer (found $SDK). Update Xcode."; exit 1; }
swift build -c release -j 4
BUILD="$(swift build -c release --show-bin-path)"
APP="dist/Island Companion.app"
rm -rf "$APP" && mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Frameworks" "$APP/Contents/Resources"
cp "$BUILD/IslandCompanion" "$APP/Contents/MacOS/"
cp "$BUILD/libPlayerBridge.dylib" "$APP/Contents/Frameworks/"
cp -R "$BUILD"/*.bundle "$APP/Contents/Resources/"
cp Info.plist "$APP/Contents/"
cp -R Resources/AppIcon.icns Resources/*.lproj LICENSE THIRD-PARTY-NOTICES.md "$APP/Contents/Resources/"
codesign --force --sign "$SIGN_AS" "$APP/Contents/Frameworks/libPlayerBridge.dylib"
codesign --force --sign "$SIGN_AS" "$APP"
