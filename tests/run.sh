#!/bin/bash
# Testlauf am PC: frischer Testserver + Client mit Skript unter Xvfb (oder echtem Display mit SHOW=1).
# Aufruf: tests/run.sh [tests/tour.lua]   Bilder landen in tests/out/
source "$(dirname "$0")/../tools/env.sh"
SCRIPT=${1:-tests/tour.lua}
cd "$HANDHELD_ROOT"
[ "$NOSEED" = "1" ] || tools/restart.sh > /dev/null
SAVE="${XDG_DATA_HOME:-$HOME/.local/share}/love/dndtabletop"
rm -rf "$SAVE"
if [ "$SHOW" != "1" ]; then
  pgrep Xvfb >/dev/null || (Xvfb :99 -screen 0 1024x768x24 >/dev/null 2>&1 &)
  sleep 0.5
  export DISPLAY=:99
fi
DNDH_SCRIPT="$PWD/$SCRIPT" timeout "${TIMEOUT:-90}" love client 2>&1 | grep -v -E "ALSA|Could not open device"
rm -rf tests/out; mkdir -p tests/out
cp "$SAVE"/shots/*.png tests/out/ 2>/dev/null
ls tests/out
