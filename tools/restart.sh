#!/bin/bash
# Testserver frisch starten und befüllen
pkill -f "node server/index.js" ; sleep 0.5
rm -rf /tmp/dnddata; mkdir -p /tmp/dnddata
cd /home/claude/mr3sepz/dnd_tabletop
DND_DATA_DIR=/tmp/dnddata DND_NO_BROWSER=1 PORT=7777 nohup node server/index.js > /tmp/dndserver.log 2>&1 &
sleep 1.5
node /home/claude/dnd_handheld/tools/seed.js
