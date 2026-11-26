#!/bin/bash
# Testserver frisch starten (Wegwerf-Spielstand) und mit dem Testszenario befüllen.
source "$(dirname "$0")/env.sh"
[ -f "$DND_REPO/server/index.js" ] || { echo "Tabletop-Repo nicht gefunden: $DND_REPO (DND_REPO setzen)"; exit 1; }
[ -d "$DND_REPO/node_modules" ] || (cd "$DND_REPO" && npm install --silent)
"$HANDHELD_ROOT/tools/server-stop.sh" 2>/dev/null
rm -rf "$DND_DATA_DIR_TEST"; mkdir -p "$DND_DATA_DIR_TEST"
"$HANDHELD_ROOT/tools/server-start.sh"
for i in $(seq 1 30); do curl -s "$DND_URL/api/public-info" >/dev/null && break; sleep 0.3; done
node "$HANDHELD_ROOT/tools/seed.js"
