# Gerätetest auf dem Anbernic RG35XX SP (muOS)

Ablauf für einen Test auf echter Hardware per SSH. Geschrieben für einen Coding-Agenten (z. B. OpenCode), funktioniert aber genauso von Hand. Bisher ist der Client nur am PC unter Xvfb getestet (`tests/run.sh`), **noch nie auf dem Gerät**.

## Was geprüft werden soll

| # | Frage | Wie |
| --- | --- | --- |
| 1 | Startet der Port überhaupt (LÖVE-11.5-Laufzeit von PortMaster, Vollbild, Schrift)? | `log.txt`, Zeile `[start] …`, Screenshot `d00-start` |
| 2 | Verbindung über WLAN zum Server, Beitreten, Spielstand kommt an? | automatischer Testlauf, `tools/verify-device.js` |
| 3 | Kommen die Aktionen vom Handheld beim Server an? | `tools/verify-device.js` muss `ALLES OK` melden |
| 4 | Wie flüssig läuft es (Karte, Zoom, Listen)? | `[autotest] FPS …`- und `[perf]`-Zeilen in `log.txt` |
| 5 | Stimmt die Tastenbelegung (A/B, X/Y, L2/R2, Select, Start)? | Mit dem Menschen am Gerät: `debug.txt` + `[input]`-Zeilen |
| 6 | Sieht alles richtig aus? | Screenshots `d00`–`d12` ansehen und mit `port/screenshot.png` vergleichen |

## 0. Voraussetzungen am PC (wo der Agent läuft)

- Beide Repos nebeneinander: `…/dnd_tabletop` (Server) und `…/dnd_tabletop_handheld` (dieses Repo). Anderer Ort: `DND_REPO=/pfad/zum/dnd_tabletop` setzen.
- Node.js ≥ 18, `zip`, `curl`. Im Server-Repo einmal `npm install` (macht `tools/restart.sh` auch selbst).
- PC und Handheld im selben WLAN. Port **7788** in der Firewall des PCs freigeben (der Testserver läuft absichtlich nicht auf 7777, damit ein echtes Spiel nicht gestört wird).
- SSH zum Gerät. muOS: Benutzer `root`, Passwort meist `root`; SSH muss in muOS unter *Konfiguration → Web-Dienste* eingeschaltet sein. IP des Geräts kennt der Mensch oder der Router.

## 1. Testserver starten

```bash
tools/restart.sh                 # Wegwerf-Spielstand in /tmp/dndtest-data, Testszene, lauscht auf 0.0.0.0:7788
hostname -I                      # LAN-IP des PCs merken, z. B. 192.168.1.20
curl -s http://<PC-IP>:7788/api/public-info   # muss JSON mit seats liefern
```

Die Testszene: Waldweg mit Nebel, Aria (Platz 1) und Borin (Platz 2), drei Goblins, ein Wolf, ein versteckter Ork (darf beim Spieler **nie** zu sehen sein), Initiative, Effekte, Quests, Weltkarte mit Pins.

## 2. Paket bauen und aufs Gerät kopieren

```bash
tools/build-port.sh              # -> dist/DnD-Tabletop-<version>-PortMaster.zip, dist/pkg/ (entpackt)
```

Auf dem Gerät erst die Ordner herausfinden (muOS-Versionen unterscheiden sich):

```bash
ssh root@<GERÄT> 'ls -d /mnt/mmc/ports /mnt/sdcard/ports /mnt/mmc/ROMS/Ports /mnt/sdcard/ROMS/Ports 2>/dev/null;
  ls -d /mnt/mmc/MUOS/PortMaster /opt/muos/PortMaster 2>/dev/null; find / -path /proc -prune -o -name "love.txt" -print 2>/dev/null | head'
```

- `ports/` mit vorhandenen Ports ist das Ziel für den Ordner `dndtabletop/`.
- `ROMS/Ports/` ist das Ziel für `DnD Tabletop.sh`.
- `…/runtimes/love_11.5/love.txt` muss existieren (sonst PortMaster aktualisieren bzw. im PortMaster-Runtime-Manager LÖVE 11.5 laden – dafür braucht das Gerät Internet; im Zweifel den Menschen fragen).

Kopieren (Pfade anpassen; der Dateiname enthält ein Leerzeichen):

```bash
scp -r dist/pkg/dndtabletop root@<GERÄT>:/mnt/mmc/ports/
scp "dist/pkg/DnD Tabletop.sh" "root@<GERÄT>:/mnt/mmc/ROMS/Ports/"
ssh root@<GERÄT> 'chmod +x "/mnt/mmc/ROMS/Ports/DnD Tabletop.sh"'
```

## 3. Automatischer Testlauf auf dem Gerät

Das Startskript schaut in seinen Ordner `ports/dndtabletop/`:

| Datei | Wirkung |
| --- | --- |
| `autotest.lua` | startet einen automatischen Testlauf (schaltet auch die Protokollierung ein) und beendet den Port danach |
| `server.txt` | Server-Adresse für den Testlauf, eine Zeile, z. B. `192.168.1.20:7788` |
| `debug.txt` | Inhalt egal: Controller, Tasten und Bildrate ins `log.txt` schreiben |

```bash
tools/restart.sh                                   # frischer Spielstand vor jedem Lauf (Platz 1 muss frei sein)
scp tests/device_smoke.lua root@<GERÄT>:/mnt/mmc/ports/dndtabletop/autotest.lua
ssh root@<GERÄT> 'echo "<PC-IP>:7788" > /mnt/mmc/ports/dndtabletop/server.txt'
```

Dann den Port starten. Sicherster Weg: **der Mensch startet „DnD Tabletop“ im muOS-Menü unter Ports** (das Frontend gibt dabei Bildschirm und Eingabe sauber ab). Ein Start per SSH (`"/mnt/mmc/ROMS/Ports/DnD Tabletop.sh"`) kann mit dem laufenden Frontend um den Bildschirm konkurrieren – nur versuchen, wenn der Mensch zustimmt, und danach prüfen, ob das Gerät normal weiterläuft.

Der Lauf dauert etwa eine Minute und beendet sich selbst. Danach:

```bash
node tools/verify-device.js                        # am PC: prüft den Spielstand als DM, erwartet "ALLES OK"
ssh root@<GERÄT> 'cat /mnt/mmc/ports/dndtabletop/log.txt' > tests/out-device/log.txt
scp -r root@<GERÄT>:/mnt/mmc/ports/dndtabletop/conf/love/dndtabletop/shots tests/out-device/
```

Wichtige Zeilen im Protokoll:

- `[start] DnD-Tabletop …, Renderer: …, Fenster 640x480` – Vollbild und Auflösung
- `[input] Controller: "…", Gamepad-Zuordnung: true` – **false** heißt: SDL kennt den Controller nicht, Tasten gehen dann nicht (Meldung samt GUID in den Bericht)
- `[autotest] FPS Karte ganz: …` usw. – unter ~25 FPS auf der Karte ist ein Befund
- `[autotest] ERGEBNIS: …` – Abbruchgrund, falls der Lauf nicht durchkommt
- Lua-Fehler erscheinen als `Error: …` mit Stacktrace

**Wichtig danach:** `autotest.lua` wieder löschen, sonst startet der Port beim nächsten Mal wieder den Testlauf:

```bash
ssh root@<GERÄT> 'rm -f /mnt/mmc/ports/dndtabletop/autotest.lua /mnt/mmc/ports/dndtabletop/server.txt'
```

## 4. Tastentest mit dem Menschen

Der automatische Lauf drückt die Tasten nur „virtuell“. Ob die echten Tasten stimmen, kann nur der Mensch prüfen:

1. `ssh root@<GERÄT> 'touch /mnt/mmc/ports/dndtabletop/debug.txt'`
2. Mensch startet den Port und drückt nacheinander: **A, B, X, Y, L1, R1, L2, R2, Select, Start, Steuerkreuz**, dann beendet er den Port (Menü → Beenden oder der PortMaster-Hotkey).
3. `ssh root@<GERÄT> 'grep "\[input\]" /mnt/mmc/ports/dndtabletop/log.txt'` – jede Zeile zeigt `Gamepad "…": <SDL-Name> -> <logische Taste>`. Erwartet: Taste mit Aufdruck A → `a`, B → `b` usw.
4. Sind A/B (und X/Y) vertauscht: Im Spiel gibt es den Schalter „Tasten A/B tauschen“. Für den Bericht trotzdem notieren – dann sollte die Voreinstellung für muOS geändert werden (`client/input.lua`, Tabelle `padMap`).
5. `debug.txt` wieder löschen.

Zusätzlich fragen: Lässt sich der Port mit dem üblichen Hotkey beenden? Ist die Schrift auf dem kleinen Bildschirm gut lesbar?

## 5. Bericht

Ergebnis als `docs/testberichte/<datum>-rg35xxsp-muos.md` anlegen:

- Gerät, muOS-Version (`cat /opt/muos/config/version.txt` o. ä.), PortMaster-Version, Client-Version
- Ergebnis von `tools/verify-device.js` (alle Zeilen)
- FPS-Werte und `[perf]`-Zeilen
- Tastenbelegung (Tabelle Aufdruck → gemeldete Taste)
- Auffälligkeiten in den Screenshots (Screenshots nach `docs/testberichte/<datum>/` legen, nur die aussagekräftigen)
- Fehler aus `log.txt` wörtlich

## Regeln für den Agenten

- Das Server-Repo `dnd_tabletop` **nicht ändern** – der Client soll ohne Änderungen am Server auskommen.
- Auf dem Gerät nur in `ports/dndtabletop/` und an `ROMS/Ports/DnD Tabletop.sh` schreiben. Nichts an muOS, PortMaster oder anderen Ports ändern, nichts neu starten, ohne den Menschen zu fragen.
- Fehlerbehebungen im Client auf einem eigenen Branch (z. B. `fix/geraetetest-<thema>`), danach am PC `tests/run.sh tests/actions.lua && node tools/verify.js` laufen lassen und den Gerätetest wiederholen. Nicht direkt auf `main` pushen.
- Testserver am Ende beenden: `tools/server-stop.sh`.
