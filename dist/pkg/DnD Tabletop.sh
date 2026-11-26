#!/bin/bash
# DnD-Tabletop – Spieler-Client (LÖVE 11.5) als PortMaster-Port

XDG_DATA_HOME=${XDG_DATA_HOME:-$HOME/.local/share}

if [ -d "/opt/system/Tools/PortMaster/" ]; then
  controlfolder="/opt/system/Tools/PortMaster"
elif [ -d "/opt/tools/PortMaster/" ]; then
  controlfolder="/opt/tools/PortMaster"
elif [ -d "$XDG_DATA_HOME/PortMaster/" ]; then
  controlfolder="$XDG_DATA_HOME/PortMaster"
else
  controlfolder="/roms/ports/PortMaster"
fi

source $controlfolder/control.txt
[ -f "${controlfolder}/mod_${CFW_NAME}.txt" ] && source "${controlfolder}/mod_${CFW_NAME}.txt"
get_controls

GAMEDIR=/$directory/ports/dndtabletop

cd $GAMEDIR

> "$GAMEDIR/log.txt" && exec > >(tee "$GAMEDIR/log.txt") 2>&1

# Einstellungen, gemerkte Server und Bild-Zwischenspeicher bleiben im Port-Ordner
mkdir -p "$GAMEDIR/conf"
export XDG_DATA_HOME="$GAMEDIR/conf"

export SDL_GAMECONTROLLERCONFIG="$sdl_controllerconfig"
export DNDH_FULLSCREEN=1

# Testhilfen (nur wenn die Dateien im Port-Ordner liegen):
#   debug.txt    -> Tasten, Controller und Bildrate ins log.txt schreiben
#   autotest.lua -> automatischer Testlauf (tests/device_smoke.lua), beendet sich danach selbst
#   server.txt   -> Server-Adresse für den Testlauf, z. B. 192.168.1.20:7788
[ -f "$GAMEDIR/debug.txt" ] && export DNDH_DEBUG=1
[ -f "$GAMEDIR/autotest.lua" ] && export DNDH_SCRIPT="$GAMEDIR/autotest.lua" && export DNDH_DEBUG=1
[ -f "$GAMEDIR/server.txt" ] && export DNDH_SERVER="$(head -n1 "$GAMEDIR/server.txt" | tr -d '\r\n ')"

source $controlfolder/runtimes/love_11.5/love.txt

$GPTOKEYB "$LOVE_GPTK" &
pm_platform_helper "$LOVE_BINARY"
$LOVE_RUN "$GAMEDIR/dndtabletop.love"

pm_finish
