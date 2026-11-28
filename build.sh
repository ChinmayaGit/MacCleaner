#!/bin/bash
# Builds MacCleaner.app into ./build (release, ad-hoc signed).
set -euo pipefail
cd "$(dirname "$0")"

swift build -c release
APP="build/MacCleaner.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$(swift build -c release --show-bin-path)/MacCleaner" "$APP/Contents/MacOS/MacCleaner"
cp Support/Info.plist "$APP/Contents/Info.plist"
cp Support/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
codesign --force --sign - "$APP" >/dev/null
echo "Built $APP"
echo "Run it:      open \"$APP\""
echo "Install it:  cp -R \"$APP\" /Applications/"
