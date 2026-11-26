#!/bin/bash
# Testlauf: frischer Server + Client mit Skript unter Xvfb. Bilder landen in tests/out/
SCRIPT=${1:-tests/tour.lua}
cd /home/claude/dnd_handheld
[ "$NOSEED" = "1" ] || tools/restart.sh > /dev/null
rm -rf ~/.local/share/love/dndtabletop
pgrep Xvfb >/dev/null || (Xvfb :99 -screen 0 1024x768x24 >/dev/null 2>&1 &) ; sleep 0.5
DISPLAY=:99 DNDH_SCRIPT=$PWD/$SCRIPT timeout ${TIMEOUT:-90} love client 2>&1 2>&1 | grep -v -E "ALSA|Could not open device"
rm -rf tests/out; mkdir -p tests/out
cp ~/.local/share/love/dndtabletop/shots/*.png tests/out/ 2>/dev/null
ls tests/out
