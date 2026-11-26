#!/bin/bash
# Testserver sauber beenden (speichert den Spielstand)
[ -f /tmp/dndtest-server.pid ] || exit 0
kill -TERM "$(cat /tmp/dndtest-server.pid)" 2>/dev/null
for i in $(seq 1 20); do kill -0 "$(cat /tmp/dndtest-server.pid)" 2>/dev/null || break; sleep 0.2; done
rm -f /tmp/dndtest-server.pid
