#!/bin/bash
# Server neu starten, Spielstand behalten (Test für Wiederverbinden)
"$(dirname "$0")/server-stop.sh"
sleep 0.5
"$(dirname "$0")/server-start.sh"
