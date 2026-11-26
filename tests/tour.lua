-- Rundgang: Server eingeben, beitreten, alle Reiter fotografieren.
return function(t)
  t:wait(0.5)
  t:shot("01-start")
  -- "+ Neuer Server" ist der erste wählbare Eintrag ohne gespeicherte Server
  t:press("a")
  t:wait(0.2)
  t:type(os.getenv("DNDH_SERVER") or "127.0.0.1:7788")
  t:shot("02-tastatur")
  t:press("start")
  t:until_(function() return App.screen.mode == "seats" end, 8)
  t:wait(0.3)
  t:shot("03-plaetze")
  t:press("a") -- Platz 1
  t:wait(0.3)
  t:type("Len")
  t:press("start")
  t:until_(function() return App.screen.session and App.screen.session.state end, 10)
  t:wait(2.5)
  t:shot("04-karte")
  for i = 1, 8 do
    t:press("r1")
    t:wait(1.0)
    t:shot(string.format("%02d-reiter%d", 4 + i, i + 1))
  end
end
