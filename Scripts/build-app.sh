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

# Swift's release build keeps a debug map containing absolute source and object
# paths from the build machine. Strip local symbols before signing so shipped
# binaries never expose the builder's home directory or workspace name.
/usr/bin/strip -x "$APP/Contents/MacOS/$EXECUTABLE"

if [[ -n "${HOME:-}" ]]; then
    HOME_PREFIX="$(cd "$HOME" && pwd -P)/"
    if /usr/bin/grep -aFq "$HOME_PREFIX" "$APP/Contents/MacOS/$EXECUTABLE"; then
        echo "Refusing to package: executable still contains the local home path." >&2
        exit 1
    fi
fi
if /usr/bin/grep -aFq "$ROOT/" "$APP/Contents/MacOS/$EXECUTABLE"; then
    echo "Refusing to package: executable still contains the workspace path." >&2
    exit 1
fi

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
