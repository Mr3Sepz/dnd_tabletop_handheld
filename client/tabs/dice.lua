-- Reiter „Würfel“: Würfel zusammenstellen und werfen, Schnellwürfe, eigener Ausdruck, Verlauf.
local UI = require("ui")
local D = require("dnd")
local Base = require("tabs.base")

local Dice = Base.extend("Würfel")
Dice.usesRollMode = true

local SIDES = { 4, 6, 8, 10, 12, 20, 100 }

function Dice:init()
  self.sideIdx = 6
  self.count = 1
  self.bonus = 0
  self.list.rowH = 32
end

function Dice:expr()
  local sides = SIDES[self.sideIdx]
  local mode = self:rollMode()
  local base
  if sides == 20 and self.count == 1 and mode then base = mode == "adv" and "2d20kh1" or "2d20kl1"
  else base = self.count .. "d" .. sides end
  if self.bonus ~= 0 then base = base .. (self.bonus > 0 and "+" or "") .. self.bonus end
  return base
end

function Dice:rollNow() self.session:roll(self:expr(), "") end

function Dice:build()
  local items = {}
  local function add(it) items[#items + 1] = it end
  local rollHelp = { { "A", "Würfeln" }, { "←/→", "Ändern" }, { "R2/L2", "Vorteil/Nachteil" } }
  add({ header = true, label = "Wurf zusammenstellen" })
  add({ key = "sides", label = "Würfel", value = function() return "W" .. SIDES[self.sideIdx] end,
    on = { left = function() self.sideIdx = (self.sideIdx - 2) % #SIDES + 1 end, right = function() self.sideIdx = self.sideIdx % #SIDES + 1 end, a = function() self:rollNow() end },
    help = rollHelp })
  add({ key = "count", label = "Anzahl", value = function() return tostring(self.count) end,
    on = { left = function() self.count = math.max(1, self.count - 1) end, right = function() self.count = math.min(20, self.count + 1) end, a = function() self:rollNow() end },
    help = rollHelp })
  add({ key = "bonus", label = "Bonus", value = function() return D.signed(self.bonus) end,
    on = { left = function() self.bonus = math.max(-20, self.bonus - 1) end, right = function() self.bonus = math.min(30, self.bonus + 1) end, a = function() self:rollNow() end,
      x = function() self.bonus = 0 end },
    help = { { "A", "Würfeln" }, { "←/→", "Ändern" }, { "X", "Auf 0" } } })
  add({ key = "go", label = "Würfeln", value = function() return D.describe(self:expr()) end, on = { a = function() self:rollNow() end }, help = rollHelp })
  add({ header = true, label = "Schnellwürfe" })
  for _, q in ipairs({ { "1d20", "W20" }, { "2d20kh1", "W20 mit Vorteil" }, { "2d20kl1", "W20 mit Nachteil" }, { "1d4", "W4" }, { "1d6", "W6" },
    { "2d6", "2W6" }, { "1d8", "W8" }, { "1d10", "W10" }, { "1d12", "W12" }, { "1d100", "W100" }, { "4d6kh3", "Attribut auswürfeln (4W6, 3 beste)" } }) do
    add({ key = "q" .. q[1], label = q[2], on = { a = function() self.session:roll(q[1], "") end }, help = { { "A", "Würfeln" } } })
  end
  add({ key = "custom", label = "Eigener Ausdruck …", sub = "z. B. 2d6+1d4+3 oder 1W20+5", on = { a = function()
    self:app():keyboard({ title = "Würfelausdruck", text = self.lastCustom or "", maxLen = 60, numeric = true, hint = "d oder W, kh/kl für Vorteil" }, function(t)
      if t and t ~= "" then self.lastCustom = t self.session:roll(t, "") end
    end)
  end }, help = { { "A", "Eingeben" } } })
  return items
end

function Dice:draw(x, y, w, h)
  local lw = 330
  self.list:draw(x + 6, y + 4, lw - 12, h - 6)
  -- Verlauf rechts
  local rx = x + lw
  UI.rect(UI.c.panel, rx, y, w - lw, h)
  UI.text("Verlauf", rx + 10, y + 6, UI.f.small, UI.c.accent)
  local log = (self:state() and self:state().diceLog) or {}
  local yy = y + 26
  for i = #log, 1, -1 do
    local r = log[i]
    if yy > y + h - 40 then break end
    local mine = r.seat == self.session.seat
    UI.text(UI.fit(UI.f.small, (r.by or "?") .. ((r.label and r.label ~= "") and (" · " .. r.label) or ""), w - lw - 70), rx + 10, yy, UI.f.small, mine and UI.c.text or UI.c.dim)
    UI.textR(tostring(r.total), x + w - 10, yy + 2, UI.f.big, mine and UI.c.accent or UI.c.text)
    UI.text(UI.fit(UI.f.small, D.describe(r.expr) .. "  " .. D.cleanDetail(r.detail), w - lw - 70), rx + 10, yy + 15, UI.f.small, UI.c.dim)
    yy = yy + 36
  end
  local mode = self:rollMode()
  if mode then
    local txt = mode == "adv" and "Vorteil" or "Nachteil"
    local tw = UI.f.norm:getWidth(txt) + 16
    UI.rect(mode == "adv" and UI.c.good or UI.c.bad, x + lw - tw - 14, y + 4, tw, 22, 6)
    UI.text(txt, x + lw - tw - 6, y + 6, UI.f.norm, UI.c.bg)
  end
end

return Dice
