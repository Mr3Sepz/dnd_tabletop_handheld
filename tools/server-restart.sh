#!/bin/bash
# Server neu starten, Spielstand behalten (Test für Wiederverbinden)
pkill -TERM -f "node server/index.js"; sleep 1.5
cd /home/claude/mr3sepz/dnd_tabletop
DND_DATA_DIR=/tmp/dnddata DND_NO_BROWSER=1 PORT=7777 nohup node server/index.js >> /tmp/dndserver.log 2>&1 &
