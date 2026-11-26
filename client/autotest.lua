-- Automatischer Testlauf (nur Entwicklung): DNDH_SCRIPT=pfad/zum/skript.lua love .
-- Das Skript ist eine Funktion(t) mit t:press(btn), t:wait(sek), t:shot(name), t:type(text), t:until_(fn, sek).
local Input = require("input")

local Auto = {}
Auto.__index = Auto

function Auto.start(path)
  local self = setmetatable({ waitT = 0, shots = {}, log = {} }, Auto)
  love.filesystem.createDirectory("shots")
  local chunk = assert(loadfile(path))
  local fn = chunk()
  self.co = coroutine.create(function()
    local ok, err = xpcall(function() fn(self) end, debug.traceback)
    if not ok then print("[autotest] FEHLER: " .. tostring(err)) end
    print("[autotest] fertig")
    love.event.quit()
  end)
  return self
end

function Auto:wait(s)
  self.waitT = s
  coroutine.yield()
end

function Auto:press(btn, n, gap)
  for _ = 1, n or 1 do
    Input.inject(btn)
    self:wait(gap or 0.08)
  end
end

function Auto:hold(btn) Input.inject(btn, true) end
function Auto:release(btn) Input.injectRelease(btn) end

function Auto:type(text)
  local m = App:top()
  for _, cp in utf8.codes(text) do m:textinput(utf8.char(cp), App) end
  self:wait(0.05)
end

function Auto:shot(name)
  self.pendingShot = name
  self:wait(0.05)
  while self.pendingShot do coroutine.yield() end
end

function Auto:until_(fn, timeout)
  local t0 = love.timer.getTime()
  while not fn() do
    if love.timer.getTime() - t0 > (timeout or 10) then
      print("[autotest] Zeitüberschreitung beim Warten")
      return false
    end
    self:wait(0.1)
  end
  return true
end

function Auto:say(...) print("[autotest]", ...) end

--- Bildrate über einige Sekunden messen und ins Protokoll schreiben
function Auto:measureFps(label, secs)
  local frames, t0 = 0, love.timer.getTime()
  while love.timer.getTime() - t0 < (secs or 3) do
    frames = frames + 1
    coroutine.yield()
  end
  local fps = frames / (love.timer.getTime() - t0)
  print(("[autotest] FPS %s: %.1f"):format(label, fps))
  return fps
end

function Auto:update(dt)
  if self.waitT > 0 then
    self.waitT = self.waitT - dt
    return
  end
  if self.pendingShot then return end
  if coroutine.status(self.co) ~= "dead" then
    local ok, err = coroutine.resume(self.co)
    if not ok then print("[autotest] " .. tostring(err)) love.event.quit() end
  end
end

function Auto:afterDraw(canvas)
  if self.pendingShot then
    canvas:newImageData():encode("png", "shots/" .. self.pendingShot .. ".png")
    print("[autotest] Bild " .. self.pendingShot)
    self.pendingShot = nil
  end
end

return Auto
