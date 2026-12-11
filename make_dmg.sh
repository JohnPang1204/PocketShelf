#!/bin/bash
# Builds a universal (Apple Silicon + Intel) PocketShelf.app and packs it into a DMG
# with the usual "drag to Applications" layout.
#
#   ./make_dmg.sh                         → build/PocketShelf-1.0.dmg (ad-hoc signed)
#
# Optional, if you have a paid Apple Developer account, set these so friends get
# no security warning at all:
#   DEVELOPER_ID="Developer ID Application: Your Name (TEAMID)"
#   NOTARY_PROFILE="pocketshelf"   # created once with: xcrun notarytool store-credentials pocketshelf
set -euo pipefail
cd "$(dirname "$0")"

APP_NAME="PocketShelf"
VERSION="$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' Resources/Info.plist)"
APP="build/${APP_NAME}.app"
DMG="build/${APP_NAME}-${VERSION}.dmg"

UNIVERSAL=1 ./build.sh

if [ -n "${DEVELOPER_ID:-}" ]; then
  echo "▸ Signing with Developer ID (hardened runtime)…"
  codesign --force --deep --options runtime --timestamp --sign "$DEVELOPER_ID" "$APP"
fi

echo "▸ Creating DMG…"
STAGING="$(mktemp -d)"
cp -R "$APP" "$STAGING/"
ln -s /Applications "$STAGING/Applications"
rm -f "$DMG"
hdiutil create -volname "$APP_NAME" -srcfolder "$STAGING" -ov -format UDZO "$DMG" >/dev/null
rm -rf "$STAGING"

if [ -n "${DEVELOPER_ID:-}" ]; then
  codesign --force --sign "$DEVELOPER_ID" --timestamp "$DMG"
  if [ -n "${NOTARY_PROFILE:-}" ]; then
    echo "▸ Notarizing (takes a few minutes)…"
    xcrun notarytool submit "$DMG" --keychain-profile "$NOTARY_PROFILE" --wait
    xcrun stapler staple "$DMG"
  fi
fi

echo "✓ $DMG"
lipo -archs "$APP/Contents/MacOS/$APP_NAME" | sed 's/^/  architectures: /'
