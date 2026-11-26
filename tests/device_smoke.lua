-- Gerätetest (läuft auf dem Handheld): beitreten, alle Reiter fotografieren, Bildrate messen,
-- ein paar Aktionen auslösen. Danach am PC: node tools/verify-device.js
-- Server-Adresse kommt aus DNDH_SERVER (Startskript liest dafür ports/dndtabletop/server.txt).
local SERVER = os.getenv("DNDH_SERVER") or "192.168.1.20:7788"

local function tab(t, n)
  for _ = 1, 12 do
    if App.screen.tab == n then break end
    t:press("r1") t:wait(0.2)
  end
  t:wait(0.6)
end

return function(t)
  t:say("Server: " .. SERVER)
  t:wait(1.0)
  t:shot("d00-start")
  -- Neuer Server: die Zeile "+ Neuer Server …" auswählen (gespeicherte Server stehen davor)
  for i, it in ipairs(App.screen.list.items) do if it.key == "new" then App.screen.list.sel = i end end
  t:press("a") t:wait(0.3)
  t:type(SERVER)
  t:press("start")
  if not t:until_(function() return App.screen.mode == "seats" end, 15) then
    t:shot("d01-keine-verbindung")
    t:say("ERGEBNIS: keine Verbindung zum Server " .. SERVER)
    return
  end
  t:shot("d01-plaetze")
  t:press("a") t:wait(0.4)
  if App:top() then t:type("Geraetetest") t:press("start") end
  if not t:until_(function() return App.screen.session and App.screen.session.state end, 15) then
    t:shot("d02-beitritt-fehlgeschlagen")
    t:say("ERGEBNIS: Beitritt fehlgeschlagen")
    return
  end
  t:wait(4) -- Bilder laden
  t:shot("d02-karte")
  t:measureFps("Karte ganz", 4)
  t:press("x") t:press("r2", 2, 0.2) t:wait(1)
  t:shot("d03-karte-zoom")
  t:measureFps("Karte Zoom", 4)
  -- Figur 1 Feld nach rechts bewegen
  t:press("a") t:wait(0.2) t:press("right") t:wait(0.3)
  t:measureFps("Figur tragen", 2)
  t:press("a") t:wait(0.8)
  -- Schablone (Kreis 20 ft) neben die Figur
  t:press("select") t:wait(0.4) t:press("a") t:wait(0.4) t:press("a") t:wait(0.3)
  t:press("down", 2, 0.15) t:press("a") t:wait(0.8)
  t:shot("d04-karte-aktionen")
  -- Bogen: HP −1
  tab(t, 2)
  t:press("left") t:wait(0.6)
  t:shot("d05-bogen")
  t:measureFps("Bogen", 2)
  -- Werte: Initiative würfeln
  tab(t, 3)
  t:press("a") t:wait(1.2)
  t:shot("d06-werte-wurf")
  tab(t, 4) t:shot("d07-inventar")
  tab(t, 5) t:shot("d08-wuerfel")
  -- Chat: Schnellnachricht
  tab(t, 6)
  t:press("y") t:wait(0.4) t:press("a") t:wait(1)
  t:shot("d09-chat")
  tab(t, 7) t:shot("d10-runde")
  tab(t, 8) t:shot("d11-tagebuch")
  tab(t, 9) t:wait(2) t:shot("d12-welt")
  t:measureFps("Welt", 2)
  tab(t, 1)
  t:say("ERGEBNIS: Durchlauf beendet")
  t:wait(0.5)
end
