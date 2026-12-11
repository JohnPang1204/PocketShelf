#!/bin/bash
# Builds PocketShelf.app into ./build
#   ./build.sh            build only
#   ./build.sh --run      build, then launch
#   ./build.sh --install  build, copy to ~/Applications, then launch
set -euo pipefail
cd "$(dirname "$0")"

APP_NAME="PocketShelf"
APP="build/${APP_NAME}.app"

# UNIVERSAL=1 builds for both Apple Silicon and Intel Macs (used by make_dmg.sh).
# Each architecture is compiled separately and merged with lipo, so this works with
# just the Command Line Tools (no full Xcode / xcbuild needed).
if [ "${UNIVERSAL:-0}" = "1" ]; then
  SLICES=()
  for ARCH in arm64 x86_64; do
    TRIPLE="${ARCH}-apple-macosx13.0"
    echo "▸ Compiling (release, ${ARCH})…"
    swift build -c release --triple "$TRIPLE"
    SLICES+=("$(swift build -c release --triple "$TRIPLE" --show-bin-path)/$APP_NAME")
  done
  mkdir -p .build/universal
  lipo -create -output ".build/universal/$APP_NAME" "${SLICES[@]}"
  BIN_PATH=".build/universal/$APP_NAME"
else
  echo "▸ Compiling (release)…"
  swift build -c release
  BIN_PATH="$(swift build -c release --show-bin-path)/$APP_NAME"
fi

echo "▸ Assembling ${APP}…"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN_PATH" "$APP/Contents/MacOS/$APP_NAME"
cp Resources/Info.plist "$APP/Contents/Info.plist"

# App icon: draw one from an SF Symbol-free vector so no assets are needed.
if [ ! -f Resources/AppIcon.icns ]; then
  echo "▸ Generating app icon…"
  swift Scripts/make_icon.swift Resources/AppIcon.iconset >/dev/null
  iconutil -c icns Resources/AppIcon.iconset -o Resources/AppIcon.icns
  rm -rf Resources/AppIcon.iconset
fi
cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"

echo "▸ Signing (ad-hoc)…"
codesign --force --deep --sign - "$APP" >/dev/null

echo "✓ Built $APP"

case "${1:-}" in
  --run)
    pkill -x "$APP_NAME" 2>/dev/null || true
    open "$APP"
    ;;
  --install)
    pkill -x "$APP_NAME" 2>/dev/null || true
    mkdir -p "$HOME/Applications"
    rm -rf "$HOME/Applications/${APP_NAME}.app"
    cp -R "$APP" "$HOME/Applications/"
    open "$HOME/Applications/${APP_NAME}.app"
    echo "✓ Installed to ~/Applications/${APP_NAME}.app"
    ;;
esac
