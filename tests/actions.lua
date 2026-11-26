-- Aktionen gegen den echten Server; tools/verify.js prüft danach den Spielstand.
local function join(t)
  t:wait(0.4)
  t:press("a") t:wait(0.2) t:type(os.getenv("DNDH_SERVER") or "127.0.0.1:7788") t:press("start")
  t:until_(function() return App.screen.mode == "seats" end, 8)
  t:press("a") t:wait(0.3) t:type("Len") t:press("start")
  t:until_(function() return App.screen.session and App.screen.session.state end, 10)
  t:wait(1.5)
end
local function tab(t, n) -- 1-basiert
  while App.screen.tab ~= n do t:press("r1") t:wait(0.15) end
  t:wait(0.4)
end
return function(t)
  join(t)
  -- Karte: eigene Figur nehmen, 2 rechts, 1 runter, absetzen
  t:press("x") t:wait(0.3)
  t:press("a") t:wait(0.2)
  t:press("right", 2, 0.15) t:press("down", 1)
  t:wait(0.4)
  t:shot("a01-figur-tragen")
  t:press("a") t:wait(0.5)
  -- Messen
  t:press("y") t:press("left", 3, 0.1) t:press("up", 2, 0.1) t:wait(0.2)
  t:shot("a02-messen")
  t:press("b")
  -- Schablone: Kreis 20 ft, 2 nach rechts, legen
  t:press("select") t:wait(0.3)
  t:shot("a03-schablone-menue")
  t:press("a") t:wait(0.3) t:press("a") t:wait(0.3)
  t:press("right", 2, 0.12) t:press("r1") t:wait(0.2)
  t:shot("a04-schablone-vorschau")
  t:press("a") t:wait(0.8)
  t:press("r2", 2, 0.1) t:wait(0.3)
  t:shot("a05-karte-zoom")
  -- Bogen: HP -2, Zustand Blind
  tab(t, 2)
  t:press("left", 2, 0.15) t:wait(0.3)
  t:press("down", 4, 0.1) t:press("a") t:wait(0.3)
  t:shot("a06-zustand-menue")
  t:press("a") t:wait(0.6)
  t:shot("a07-bogen")
  -- Werte: Initiative würfeln, dann mit Vorteil Akrobatik
  tab(t, 3)
  t:press("a") t:wait(0.8)
  t:press("down", 8, 0.08)
  t:hold("r2") t:wait(0.2)
  t:shot("a08-werte-vorteil")
  t:press("a") t:wait(0.2) t:release("r2")
  t:wait(0.8)
  t:shot("a09-wurf-toast")
  -- Inventar: Platin +1, Kurzbogen Angriff
  tab(t, 4)
  t:press("right") t:wait(0.2)
  t:press("down", 4, 0.1) t:press("a") t:wait(0.8)
  t:shot("a10-inventar")
  -- Würfel
  tab(t, 5)
  t:press("a") t:wait(1.0)
  t:shot("a11-wuerfel")
  -- Chat: Schnellnachricht und getippte Nachricht an DM
  tab(t, 6)
  t:press("y") t:wait(0.3) t:press("a") t:wait(0.6)
  t:press("x") t:wait(0.3) t:press("down") t:press("a") t:wait(0.2)
  t:press("a") t:wait(0.2) t:type("Kann ich den Wagen durchsuchen?") t:press("start") t:wait(0.8)
  t:shot("a12-chat")
  -- Runde: eigener Effekt (Name, 10 Runden, nur Timer)
  tab(t, 7)
  t:press("up") t:press("a") t:wait(0.2) t:type("Schild des Glaubens") t:press("start") t:wait(0.3)
  t:press("a") t:wait(0.3) t:press("a") t:wait(0.8)
  t:shot("a13-runde")
  -- Tagebuch: erste Quest abhaken, neue anlegen
  tab(t, 8)
  t:press("x") t:wait(0.3)
  t:press("up") t:press("up") t:press("up") t:press("up") t:press("up") t:press("up") t:press("up")
  t:wait(0.3)
  t:shot("a14-tagebuch")
  -- Welt: Pin setzen
  tab(t, 9)
  t:press("right", 3, 0.1) t:press("a") t:wait(0.2) t:type("Lager") t:press("start") t:wait(0.8)
  t:shot("a15-welt")
  t:wait(0.5)
end
