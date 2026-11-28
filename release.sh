#!/bin/bash
# Builds a distributable release of MacCleaner into ./dist:
#   dist/MacCleaner-<version>.dmg   (drag-to-Applications installer)
#   dist/MacCleaner-<version>.zip
#   dist/SHA256SUMS.txt
#
# Usage:  ./release.sh 1.0.0
#
# Signing (optional, but needed for a warning-free install on other Macs):
#   DEVELOPER_ID="Developer ID Application: Your Name (TEAMID)"
#       -> signs with your Developer ID certificate and hardened runtime
#   NOTARY_PROFILE="maccleaner-notary"
#       -> also notarizes and staples the DMG. Create the profile once with:
#          xcrun notarytool store-credentials maccleaner-notary \
#              --apple-id you@example.com --team-id TEAMID --password <app-specific-password>
# Without DEVELOPER_ID the app is ad-hoc signed (works, but Gatekeeper warns on first launch).
set -euo pipefail
cd "$(dirname "$0")"

VERSION="${1:-}"
if [[ -z "$VERSION" ]]; then
    echo "usage: ./release.sh <version>   e.g. ./release.sh 1.0.0" >&2
    exit 1
fi
SIGN_ID="${DEVELOPER_ID:--}"
ARCH="${ARCH:-universal}"
NAME="MacCleaner"
DIST="dist"
APP="$DIST/$NAME.app"

if [[ "$ARCH" == "arm64" ]]; then
    ARCH_FLAGS=(--arch arm64)
    SUFFIX="-arm64"
    echo "==> Building Apple Silicon (arm64) release binary"
elif [[ "$ARCH" == "x86_64" ]]; then
    ARCH_FLAGS=(--arch x86_64)
    SUFFIX="-x86_64"
    echo "==> Building Intel (x86_64) release binary"
else
    ARCH_FLAGS=(--arch arm64 --arch x86_64)
    SUFFIX=""
    echo "==> Building universal (arm64 + x86_64) release binary"
fi

swift build -c release "${ARCH_FLAGS[@]}"
BIN="$(swift build -c release "${ARCH_FLAGS[@]}" --show-bin-path)/$NAME"

echo "==> Assembling $APP"
rm -rf "$DIST"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/$NAME"
cp Support/Info.plist "$APP/Contents/Info.plist"
cp Support/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
plutil -replace CFBundleShortVersionString -string "$VERSION" "$APP/Contents/Info.plist"
plutil -replace CFBundleVersion -string "$VERSION" "$APP/Contents/Info.plist"
xattr -cr "$APP"

if [[ "$SIGN_ID" == "-" ]]; then
    echo "==> Ad-hoc signing (no DEVELOPER_ID set)"
    codesign --force --deep --entitlements Support/MacCleaner.entitlements --sign - "$APP"
else
    echo "==> Signing with: $SIGN_ID"
    codesign --force --deep --options runtime --timestamp \
        --entitlements Support/MacCleaner.entitlements --sign "$SIGN_ID" "$APP"
fi
codesign --verify --strict --verbose=2 "$APP"

echo "==> Creating DMG"
STAGE="$(mktemp -d)"
cp -R "$APP" "$STAGE/"
ln -s /Applications "$STAGE/Applications"
DMG="$DIST/$NAME-$VERSION$SUFFIX.dmg"
hdiutil create -volname "$NAME $VERSION" -srcfolder "$STAGE" -ov -format UDZO "$DMG" >/dev/null
rm -rf "$STAGE"
xattr -cr "$DMG"
[[ "$SIGN_ID" != "-" ]] && codesign --sign "$SIGN_ID" --timestamp "$DMG"

if [[ -n "${NOTARY_PROFILE:-}" && "$SIGN_ID" != "-" ]]; then
    echo "==> Notarizing (this can take a few minutes)"
    xcrun notarytool submit "$DMG" --keychain-profile "$NOTARY_PROFILE" --wait
    xcrun stapler staple "$DMG"
    xcrun stapler staple "$APP"
fi

echo "==> Creating ZIP"
ZIP="$DIST/$NAME-$VERSION$SUFFIX.zip"
ditto -c -k --keepParent "$APP" "$ZIP"

(cd "$DIST" && shasum -a 256 "$(basename "$DMG")" "$(basename "$ZIP")" > SHA256SUMS.txt)

echo
echo "Done:"
ls -lh "$DIST"/*.dmg "$DIST"/*.zip
cat "$DIST/SHA256SUMS.txt"
echo
echo "Publish:  gh release create v$VERSION $DMG $ZIP $DIST/SHA256SUMS.txt --title \"$NAME $VERSION\" --generate-notes"
