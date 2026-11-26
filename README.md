# DnD-Tabletop – Handheld-Client

Spieler-Client für das selbst gehostete [DnD-Tabletop](https://github.com/Mr3Sepz/dnd_tabletop), gebaut für Retro-Handhelds mit 640×480 (getestet als Ziel: Anbernic RG35XX SP mit muOS). Läuft mit LÖVE 11.5 als PortMaster-Port – und genauso am PC.

Der Client verbindet sich wie ein Browser-Spieler mit dem Server des DM (Socket.IO über HTTP-Long-Polling). **Am Tabletop selbst muss nichts geändert werden.** Der Server filtert wie gewohnt: Was ein Spieler nicht sehen darf, kommt auf dem Handheld gar nicht erst an.

![Karte](port/screenshot.png)

## Was geht

| Reiter | Inhalt |
| --- | --- |
| **Karte** | Hintergrund (auch gedreht), Raster, Zeichnungen, Nebel, Nacht mit Lichtern, Figuren mit Porträts, Farbmarkern, Zuständen und Tot-Kreuz. Cursor, Zoom, eigene Figur aufnehmen und feldweise bewegen (Entfernung in ft), Messen, Zauberschablonen legen/drehen/verschieben/löschen. Oben die Porträtleiste mit Runde und aktuellem Zug. |
| **Bogen** | HP, max. HP, temporäre HP, Todesrettungswürfe, Zustände, Werte (RK …), Zauberplätze abhaken, lange Rast, Zähler, privates Notizbuch |
| **Werte** | Initiative, Attribute, Rettungswürfe, 18 Fertigkeiten, Angaben. A würfelt sofort; **R2 halten = Vorteil, L2 halten = Nachteil**. Attribut-Effekte (z. B. Trank +4 Stärke) zählen mit. |
| **Inventar** | Münzen (eigene Münznamen des DM), Waffen (Angriff/Schaden würfeln, Munition zählt beim Angriff mit), Zauber, Gegenstände |
| **Würfel** | W4–W100, Anzahl, Bonus, Schnellwürfe, eigener Ausdruck (`2d6+1d4+3`, `1W20+5`, `4d6kh3`), Verlauf |
| **Chat** | Verlauf, Empfänger (alle, DM, einzelne Spieler), Schnellnachrichten, Bildschirmtastatur |
| **Runde** | Reihenfolge mit Zustand der Gegner, Effekt-Timer; eigene Effekte anlegen (auch auf Attribute), verlängern, löschen |
| **Tagebuch** | Questlog (abhaken, anlegen, Text lesen/bearbeiten, löschen), gemeinsame Notizen |
| **Welt** | Weltkarte mit Pins, eigene Orte setzen, umbenennen, verschieben, löschen |

Außerdem: gemerkte Server, automatisches Wiederverbinden (auch nach Neustart des Servers), Raum-PIN, Würfelergebnisse aller Spieler als Einblendung, Hinweis bei neuen Chatnachrichten, Rückkehr zum Startbildschirm, wenn der DM den Platz freigibt oder das Spiel beendet.

## Installation auf muOS

Voraussetzung: PortMaster ist installiert (muOS: *Apps → PortMaster*) und das Handheld ist im selben WLAN wie der DM-Rechner. Die LÖVE-11.5-Laufzeit lädt PortMaster beim ersten Start selbst nach (oder vorher über *PortMaster → Optionen → Runtime Manager*).

1. `DnD-Tabletop-<version>-PortMaster.zip` entpacken.
2. Den Ordner `dndtabletop/` auf die SD-Karte nach `ports/` kopieren (bei muOS meist `/mnt/mmc/ports/` bzw. auf der zweiten Karte `/mnt/sdcard/ports/`).
3. `DnD Tabletop.sh` nach `ROMS/Ports/` kopieren.
4. In muOS unter *Ports* (bzw. *Explore Content → Ports*) **DnD Tabletop** starten.

Einstellungen, gemerkte Server und der Bild-Zwischenspeicher liegen in `ports/dndtabletop/conf/`. Ein Protokoll des letzten Starts steht in `ports/dndtabletop/log.txt`.

## Bedienung

| Taste | Allgemein | Karte |
| --- | --- | --- |
| Steuerkreuz | Auswahl | Cursor / Figur feldweise bewegen |
| A | Bestätigen, würfeln | Eigene Figur aufnehmen/absetzen, Info zu anderen Figuren |
| B | Zurück | Abbrechen, ganze Karte zeigen |
| X / Y | je nach Zeile (Hilfezeile unten) | X: zur eigenen Figur · Y: Messen |
| L1 / R1 | Reiter wechseln | beim Schablonen-Legen: drehen |
| L2 / R2 | gedrückt halten: Nachteil / Vorteil | Zoom |
| Select | – | Zauberschablone legen |
| Start | Menü (A/B tauschen, Name, trennen, beenden) | |

Unten steht immer, was die Tasten gerade tun. Sind A und B vertauscht, im Startbildschirm oder im Menü **„Tasten A/B tauschen“** einschalten.

**Bildschirmtastatur:** Steuerkreuz + A tippt, B löscht, Y = Leerzeichen, X = Großbuchstabe, L1/R1 = Symbole, Start = fertig, Select = abbrechen.

## Beitreten

1. Der DM startet das Tabletop. Die Adresse für Spieler steht in seinem Startfenster (z. B. `http://192.168.1.20:7777`).
2. Auf dem Handheld *„+ Neuer Server …“* wählen und `192.168.1.20:7777` eingeben (ohne Port wird 7777 genommen).
3. Platz wählen. Ist eine Raum-PIN gesetzt, wird sie abgefragt. Der Platz bleibt mit einem Schlüssel reserviert – beim nächsten Start einfach den gemerkten Server und *„Dein Platz – wieder verbinden“* wählen.

Über Tailscale geht es genauso, wenn das Handheld im Tailnet ist (dann die Tailscale-IP des DM-Rechners eingeben).

## Grenzen

- **WebP- und GIF-Bilder** kann LÖVE nicht laden; sie erscheinen als Platzhalter. Karten und Porträts als PNG oder JPG hochladen.
- Große Karten werden auf 2048 px verkleinert (Speicher des Handhelds).
- Wie im Browser wird das Kartenbild komplett übertragen; Figuren im Nebel kommen nicht an.
- Lange Texte (Notizen) lassen sich tippen, aber nur am Ende ergänzen oder löschen.

## Entwicklung

```bash
love client                      # Client am PC starten (Tastatur: Pfeile, Enter=A, Esc=B, X, Y, Q/E=L1/R1, 1/3=L2/R2, Tab=Select, F1=Start)
tools/build-port.sh              # dist/dndtabletop.love und das PortMaster-ZIP bauen
```

Automatische Tests gegen einen echten Server (braucht das Tabletop-Repo daneben – sonst `DND_REPO` setzen –, Node.js, LÖVE und Xvfb). Der Testserver läuft auf Port 7788 mit Wegwerf-Spielstand, ein echtes Spiel auf 7777 bleibt unberührt:

```bash
tools/restart.sh                 # Testserver mit Szenario (Waldweg, Nebel, Goblins, Initiative, Quests, Weltkarte)
tests/run.sh tests/tour.lua      # alle Reiter fotografieren → tests/out/
tests/run.sh tests/actions.lua && node tools/verify.js   # Aktionen ausführen und den Spielstand als DM prüfen
TIMEOUT=120 tests/run.sh tests/resilience.lua             # Nacht, Drehen, Privatchat, Server-Neustart, Platz freigeben
```

Test auf dem echten Gerät per SSH (auch für Coding-Agenten): siehe [`docs/GERAETETEST.md`](docs/GERAETETEST.md).

### Aufbau

```
client/
  main.lua, conf.lua     App-Rahmen, 640×480-Leinwand (skaliert), Modals
  net/                   Socket.IO-Client: poll_thread (Long-Poll + Handshake), send_thread (POST), http_thread (Bilder, Infos)
  session.lua            Beitreten, gefilterter Spielstand, Aktionen, Chat, Würfe (wie public/js/net.js)
  assets.lua             Bilder laden, zwischenspeichern, verkleinern, runde Porträts
  input.lua              Gamepad/Tastatur → logische Tasten, Wiederholung, A/B-Tausch
  ui.lua, keyboard.lua   Listen, Menüs, Meldungen, Hinweise, Bildschirmtastatur
  dnd.lua                Regeln 2014: Modifikatoren, Übungsbonus, Fertigkeiten, Würfelausdrücke
  screens/               Startbildschirm, Spielbildschirm
  tabs/                  Karte, Bogen, Werte, Inventar, Würfel, Chat, Runde, Tagebuch, Welt
  fonts/                 DejaVu Sans Condensed (freie Lizenz, siehe DejaVu-LICENSE.txt)
port/                    PortMaster-Startskript, port.json, gameinfo.xml, Bilder
tools/, tests/           Testserver, DM-Helfer, automatische Testläufe
```

Neue Aktionen des Tabletops lassen sich wie im Browser anbinden: `session:act({ type = "…", … })`. Die Rechte prüft weiterhin der Server.

## Lizenz

MIT (siehe `LICENSE`). Schrift: DejaVu Sans (Bitstream-Vera-/DejaVu-Lizenz).
