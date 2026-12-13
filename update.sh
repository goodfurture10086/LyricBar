#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
./build.sh
# Only stop the old app after a successful build.
killall LyricBar 2>/dev/null || true
if [ -d "/Applications/LyricBar.app" ] || [ "${INSTALL_TO_APPLICATIONS:-1}" = "1" ]; then
  rm -rf "/Applications/LyricBar.app"
  ditto "$PWD/build/Refined/LyricBar.app" "/Applications/LyricBar.app"
  open -n "/Applications/LyricBar.app"
else
  open -n "$PWD/build/Refined/LyricBar.app"
fi
