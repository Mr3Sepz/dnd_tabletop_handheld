#!/bin/bash
# Testserver starten (Spielstand in $DND_DATA_DIR_TEST bleibt erhalten). PID in /tmp/dndtest-server.pid
source "$(dirname "$0")/env.sh"
cd "$DND_REPO"
DND_DATA_DIR="$DND_DATA_DIR_TEST" DND_NO_BROWSER=1 PORT="$DND_PORT" nohup node server/index.js >> /tmp/dndtest-server.log 2>&1 &
echo $! > /tmp/dndtest-server.pid
