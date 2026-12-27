#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
DIST="$ROOT/dist"
APP_NAME="Compare test results"
APP="$DIST/$APP_NAME.app"
VERSION="${1:-}"

if [[ -z "$VERSION" ]]; then
    echo "Usage: $0 <version>" >&2
    exit 2
fi

ARCH="$(uname -m)"
ZIP_NAME="CompareTestResults-$VERSION-macos-$ARCH.zip"
ZIP="$DIST/$ZIP_NAME"

"$ROOT/Scripts/build-app.sh"

rm -f "$ZIP" "$ZIP.sha256"
mkdir -p "$DIST"

# Package only the signed app payload. Resource forks, extended attributes and
# AppleDouble files are unnecessary for distribution and can retain machine
# metadata, so keep the archive clean and portable.
/usr/bin/ditto -c -k --norsrc --noextattr --noacl --noqtn --keepParent "$APP" "$ZIP"
(cd "$DIST" && /usr/bin/shasum -a 256 "$ZIP_NAME" > "$ZIP_NAME.sha256")

printf '\nPackaged:\n%s\n%s\n%s\n' "$ZIP" "$ZIP.sha256" "$(cat "$DIST/$ZIP_NAME.sha256")"
