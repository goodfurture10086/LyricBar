#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
APP="${LYRICBAR_APP_PATH:-$PWD/build/Refined/LyricBar.app}"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" "$PWD/build/module-cache"
xcrun swiftc -swift-version 5 -O -target "$(uname -m)-apple-macosx13.0" \
  -module-cache-path "$PWD/build/module-cache" \
  Sources/App.swift Sources/AudioTap.swift Sources/Playback.swift Sources/MetalLyricRenderer.swift Sources/Views.swift Sources/FloatingPanels.swift Sources/Kugou.swift \
  -o "$APP/Contents/MacOS/LyricBar" -framework AppKit -framework SwiftUI -framework CoreText -framework CoreVideo -framework Metal -framework IOSurface -framework CoreAudio -framework Accelerate -lz
cp Info.plist "$APP/Contents/Info.plist"
if [ -f "Resources/AppIcon.icns" ]; then
  cp "Resources/AppIcon.icns" "$APP/Contents/Resources/AppIcon.icns"
fi

BUNDLE_ID="$(plutil -extract CFBundleIdentifier raw -o - Info.plist)"

SIGNING_IDENTITY="${CODESIGN_IDENTITY:-LyricBar Local Signing}"
if security find-identity -v -p codesigning | grep -qF -- "$SIGNING_IDENTITY"; then
  codesign --force --sign "$SIGNING_IDENTITY" "$APP"
  SIGN_DESC="identity: $SIGNING_IDENTITY"
else
  if [ -n "${CODESIGN_IDENTITY:-}" ]; then
    echo "warning: CODESIGN_IDENTITY '$CODESIGN_IDENTITY' not found; falling back to ad-hoc stable requirement" >&2
  fi
  # Do not bind Accessibility/TCC permission to the ad-hoc CDHash, which changes
  # on every rebuild. The identifier requirement stays stable, so the one-time
  # re-authorization after switching to this signature is enough.
  codesign --force --sign - --requirements "=designated => identifier \"$BUNDLE_ID\"" "$APP"
  SIGN_DESC="ad-hoc, stable designated requirement: identifier \"$BUNDLE_ID\""
fi

codesign --verify --deep --strict "$APP"
echo "Built: $APP"
echo "Signed: $SIGN_DESC"
