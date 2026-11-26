-- Grundlage für listenartige Reiter: build() liefert die Zeilen, draw() zeigt sie.
local UI = require("ui")
local Input = require("input")

local Base = {}
Base.__index = Base

function Base.extend(title)
  local cls = setmetatable({ title = title }, { __index = Base })
  cls.__index = cls
  cls.new = function(game)
    local self = setmetatable({}, cls)
    self.game = game
    self.session = game.session
    self.list = UI.List.new({ rowH = 30 })
    if self.init then self:init() end
    return self
  end
  return cls
end

function Base:app() return self.game.app end
function Base:me() return self.session:me() end
function Base:state() return self.session.state end

--- Würfelmodus aus gehaltenen Schultertasten: R2 = Vorteil, L2 = Nachteil
function Base:rollMode()
  local adv, dis = Input.isDown("r2"), Input.isDown("l2")
  if adv and not dis then return "adv" end
  if dis and not adv then return "dis" end
  return nil
end

function Base:refresh()
  if not self.session.state then return end
  self.list:setItems(self:build() or {})
end

function Base:headerHeight() return 0 end

function Base:draw(x, y, w, h)
  if not self.session.state then
    UI.textC("Warte auf den Spielstand …", x + w / 2, y + h / 2, UI.f.big, UI.c.dim)
    return
  end
  local hh = self:headerHeight()
  if hh > 0 then self:drawHeader(x, y, w, hh) end
  self.list:draw(x + 6, y + hh + 4, w - 12, h - hh - 6)
  local mode = self.usesRollMode and self:rollMode()
  if mode then
    local txt = mode == "adv" and "Vorteil" or "Nachteil"
    local tw = UI.f.norm:getWidth(txt) + 16
    UI.rect(mode == "adv" and UI.c.good or UI.c.bad, x + w - tw - 8, y + 4, tw, 22, 6)
    UI.text(txt, x + w - tw, y + 6, UI.f.norm, UI.c.bg)
  end
end

function Base:handle(btn, isRepeat)
  if isRepeat and not (btn == "up" or btn == "down" or btn == "left" or btn == "right") then return end
  self.list:handle(btn)
end

function Base:help()
  local h = self.list:help()
  if h then return h end
  return {}
end

--- Hilfsfunktion: Zeile mit ±-Werten
function Base.stepper(label, get, set, opts)
  opts = opts or {}
  return {
    key = opts.key or label, label = label, sub = opts.sub, color = opts.color,
    value = function() return opts.format and opts.format(get()) or tostring(get()) end,
    on = {
      left = function() set(get() - (opts.step or 1)) end,
      right = function() set(get() + (opts.step or 1)) end,
      x = opts.x, y = opts.y, a = opts.a,
    },
    help = opts.help or { { "←/→", "Ändern" } },
  }
end

return Base
