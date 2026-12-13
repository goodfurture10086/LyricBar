#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p build/module-cache
xcrun swiftc -swift-version 5 -module-cache-path "$PWD/build/module-cache" Sources/AudioTap.swift Sources/Playback.swift Sources/Kugou.swift Tests/PlaybackChecks.swift -o build/PlaybackChecks -framework CoreAudio -framework Accelerate -lz
build/PlaybackChecks
plutil -lint Info.plist LyricBar.xcodeproj/project.pbxproj
