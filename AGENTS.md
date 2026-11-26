# Hinweise für Coding-Agenten

Spieler-Client (LÖVE 11.5, Lua/LuaJIT) für das selbst gehostete DnD-Tabletop (`../dnd_tabletop`, Node.js-Server). Zielgerät: Anbernic RG35XX SP mit muOS, ausgeliefert als PortMaster-Port. Überblick und Aufbau: `README.md`.

## Aktuelle Aufgabe: Test auf dem Gerät

Genaue Anleitung: **`docs/GERAETETEST.md`**. Kurzfassung:

1. `tools/restart.sh` – Testserver mit Testszene auf Port 7788 (Wegwerf-Spielstand)
2. `tools/build-port.sh` – Paket bauen, per `scp` nach `ports/dndtabletop/` und `ROMS/Ports/` kopieren
3. `tests/device_smoke.lua` als `ports/dndtabletop/autotest.lua` und `server.txt` mit `<PC-IP>:7788` aufs Gerät, Mensch startet den Port
4. `node tools/verify-device.js`, `log.txt` und Screenshots holen, Tastentest mit dem Menschen
5. Bericht nach `docs/testberichte/`

## Regeln

- Sprache im Projekt (Texte, Kommentare, Commits, Berichte): Deutsch.
- Server-Repo `dnd_tabletop` nicht ändern; der Client spricht nur das vorhandene Socket.IO-Protokoll (HTTP-Long-Polling).
- Auf dem Gerät nur `ports/dndtabletop/` und `ROMS/Ports/DnD Tabletop.sh` anfassen. Systemänderungen, Neustarts und Starts per SSH nur nach Rückfrage.
- Änderungen am Client auf eigenem Branch, vorher und nachher die PC-Tests laufen lassen:
  ```bash
  tests/run.sh tests/actions.lua && node tools/verify.js
  TIMEOUT=120 tests/run.sh tests/resilience.lua
  ```
  (braucht `love`, `Xvfb`, Node.js; `DND_REPO` setzen, falls das Server-Repo nicht daneben liegt)
- Grenzen von LÖVE 11.5 beachten: keine WebP/GIF-Bilder, OpenGL ES auf dem Gerät (Shader einfach halten), 1 GB RAM.
