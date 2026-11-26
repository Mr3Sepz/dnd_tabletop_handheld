-- Tasten des Handhelds als logische Knöpfe: up/down/left/right, a, b, x, y, l1, r1, l2, r2, start, select.
-- Gamepad (SDL) und Tastatur (zum Testen am PC) werden gleich behandelt.
-- Steuerkreuz und Schultertasten wiederholen sich beim Gedrückthalten.
local Store = require("store")

local Input = { down = {}, held = {}, listeners = nil, textMode = false }

local REPEAT_DELAY, REPEAT_RATE = 0.32, 0.075
local REPEATS = { up = true, down = true, left = true, right = true, l1 = false, r1 = false, l2 = false, r2 = false }

local padMap = {
  dpup = "up", dpdown = "down", dpleft = "left", dpright = "right",
  a = "a", b = "b", x = "x", y = "y",
  leftshoulder = "l1", rightshoulder = "r1",
  start = "start", back = "select", guide = "select",
}

-- Tastatur am PC: Pfeile, Enter = A, Esc = B, X, Y, Q/E = L1/R1, 1/3 = L2/R2, Tab = Select, F1 = Start
local keyMap = {
  up = "up", down = "down", left = "left", right = "right",
  ["return"] = "a", kpenter = "a", escape = "b", x = "x", y = "y", z = "y",
  q = "l1", e = "r1", ["1"] = "l2", ["3"] = "r2", tab = "select", f1 = "start",
}
-- Diese Tasten gelten auch, wenn die Bildschirmtastatur Text direkt annimmt
local keyMapText = { up = "up", down = "down", left = "left", right = "right", ["return"] = "a", kpenter = "a", escape = "b", backspace = "backspace", tab = "select", f1 = "start" }

local function logical(btn)
  if Store.data and Store.data.swapAB then
    if btn == "a" then return "b" elseif btn == "b" then return "a"
    elseif btn == "x" then return "y" elseif btn == "y" then return "x" end
  end
  return btn
end

function Input.setHandler(fn) Input.handler = fn end

local function press(btn, source)
  if not btn then return end
  -- Doppelte Meldungen (z. B. Gamepad und gptokeyb gleichzeitig) zusammenfassen
  local now = love.timer.getTime()
  local last = Input.lastPress
  if last and last.btn == btn and last.source ~= source and now - last.t < 0.04 then return end
  Input.lastPress = { btn = btn, source = source, t = now }
  Input.down[btn] = (Input.down[btn] or 0) + 1
  if REPEATS[btn] then Input.held[btn] = { t = now + REPEAT_DELAY } end
  if Input.handler then Input.handler(btn, false) end
end

local function release(btn)
  if not btn then return end
  Input.down[btn] = math.max(0, (Input.down[btn] or 1) - 1)
  if Input.down[btn] == 0 then Input.held[btn] = nil end
  if Input.releaseHandler then Input.releaseHandler(btn) end
end

function Input.isDown(btn) return (Input.down[btn] or 0) > 0 end

function Input.update(dt)
  local now = love.timer.getTime()
  for btn, h in pairs(Input.held) do
    if now >= h.t then
      h.t = now + REPEAT_RATE
      if Input.handler then Input.handler(btn, true) end
    end
  end
end

Input.debug = os.getenv("DNDH_DEBUG") == "1"

function Input.gamepadpressed(j, button)
  if Input.debug then print(("[input] Gamepad %q: %s -> %s"):format(j:getName(), button, tostring(logical(padMap[button])))) end
  press(logical(padMap[button]), "pad")
end
function Input.gamepadreleased(_, button) release(logical(padMap[button])) end

local trig = { triggerleft = false, triggerright = false }
function Input.joystickpressed(j, b)
  if Input.debug then print(("[input] Joystick %q Knopf %d (Gamepad-Zuordnung: %s)"):format(j:getName(), b, tostring(j:isGamepad()))) end
end

function Input.gamepadaxis(_, axis, value)
  if axis == "triggerleft" or axis == "triggerright" then
    local on = value > 0.5
    if on ~= trig[axis] then
      trig[axis] = on
      local btn = axis == "triggerleft" and "l2" or "r2"
      if on then press(btn, "pad") else release(btn) end
    end
  end
end

-- Manche Geräte melden L2/R2 als Joystick-Knöpfe ohne Gamepad-Zuordnung: nichts weiter tun.

function Input.keypressed(key)
  if Input.debug then print("[input] Taste " .. key) end
  local map = Input.textMode and keyMapText or keyMap
  local btn = map[key]
  if btn == "backspace" then
    if Input.handler then Input.handler("backspace", false) end
    return
  end
  if btn then press(btn, "key") end
end

function Input.keyreleased(key)
  local map = Input.textMode and keyMapText or keyMap
  local btn = map[key]
  if btn and btn ~= "backspace" then release(btn) end
end

--- Direkt einen Knopf auslösen (automatische Tests).
function Input.inject(btn, hold)
  press(btn, "test")
  if not hold then release(btn) end
end
function Input.injectRelease(btn) release(btn) end

-- Beschriftung der Knöpfe in Hilfezeilen
function Input.label(btn)
  local names = { a = "A", b = "B", x = "X", y = "Y", l1 = "L1", r1 = "R1", l2 = "L2", r2 = "R2", start = "Start", select = "Select",
    up = "↑", down = "↓", left = "←", right = "→" }
  return names[btn] or btn
end

return Input
