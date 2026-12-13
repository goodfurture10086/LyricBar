#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"

./check.sh
./build.sh

VERSION="$(plutil -extract CFBundleShortVersionString raw -o - Info.plist)"
ARCH="$(uname -m)"
mkdir -p dist

ARCHIVE="dist/Liuguang-macOS-${ARCH}-v${VERSION}.zip"
rm -f "$ARCHIVE"
ditto -c -k --sequesterRsrc --keepParent "$PWD/build/Refined/LyricBar.app" "$ARCHIVE"

echo "Packaged: $ARCHIVE"
shasum -a 256 "$ARCHIVE"
