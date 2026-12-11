#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
DIST="$ROOT/dist"
APP_NAME="Compare test results"
EXECUTABLE="CompareTestResults"
APP="$DIST/$APP_NAME.app"

if [[ "$ROOT" == "/" || "$APP" != "$ROOT/dist/Compare test results.app" ]]; then
    echo "Refusing to package at an unexpected path: $APP" >&2
    exit 2
fi

if [[ -d /Applications/Xcode.app/Contents/Developer ]]; then
    export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
fi

cd "$ROOT"
swift build -c release
BIN_DIR="$(swift build -c release --show-bin-path)"
BINARY="$BIN_DIR/$EXECUTABLE"

if [[ ! -x "$BINARY" ]]; then
    echo "$EXECUTABLE executable was not produced at $BINARY" >&2
    exit 1
fi

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BINARY" "$APP/Contents/MacOS/$EXECUTABLE"
cp "$ROOT/Resources/Info.plist" "$APP/Contents/Info.plist"

rm -rf "$DIST/AppIcon.iconset"
swift "$ROOT/Scripts/make-icon.swift" "$DIST/AppIcon.iconset"
iconutil -c icns "$DIST/AppIcon.iconset" -o "$APP/Contents/Resources/AppIcon.icns"
rm -rf "$DIST/AppIcon.iconset"

codesign --force --deep --sign - "$APP"
codesign --verify --deep --strict "$APP"

printf '\nBuilt and signed:\n%s\n' "$APP"
if [[ "${1:-}" == "--open" ]]; then
    open "$APP"
fi
