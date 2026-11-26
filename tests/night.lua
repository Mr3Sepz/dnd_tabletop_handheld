local function dm(cmd) os.execute("cd \"" .. os.getenv("HANDHELD_ROOT") .. "\" && node tools/dmdo.js " .. cmd) end
return function(t)
  t:wait(0.4)
  t:press("a") t:wait(0.2) t:type(os.getenv("DNDH_SERVER") or "127.0.0.1:7788") t:press("start")
  t:until_(function() return App.screen.mode == "seats" end, 8)
  t:press("a") t:wait(0.3) t:type("Len") t:press("start")
  t:until_(function() return App.screen.session and App.screen.session.state end, 10)
  dm("night") t:wait(1.5)
  t:press("x") t:wait(0.5)
  t:shot("n01-nacht")
end
