-- Reiter „Runde“: Porträtleiste als Liste (wer ist dran) und Effekt-Timer.
-- Eigene Effekte lassen sich anlegen, verlängern und löschen (wie im Browser).
local UI = require("ui")
local D = require("dnd")
local Base = require("tabs.base")

local Round = Base.extend("Runde")

function Round:init() self.list.rowH = 36 end

function Round:build()
  local st = self:state()
  local ini = st.initiative or {}
  local round = ini.round or 1
  local items = {}
  local function add(it) items[#items + 1] = it end
  add({ header = true, label = "Reihenfolge · Runde " .. round })
  for _, e in ipairs(ini.entries or {}) do
    local cur = e.id == ini.currentId
    local sub = {}
    if e.kind == "group" then sub[#sub + 1] = "Gruppe ×" .. tostring(e.count or "?") end
    if e.condition then sub[#sub + 1] = e.condition end
    for _, c in ipairs(e.conditions or {}) do sub[#sub + 1] = c.label end
    add({ key = "i" .. e.id, label = (cur and "▶ " or "") .. (e.name or "?"), sub = table.concat(sub, " · "),
      value = e.value and tostring(e.value) or "–", valueColor = cur and UI.c.warn or nil,
      color = e.badgeColor and UI.hex(e.badgeColor) or (e.kind == "character" and UI.c.blue or UI.c.dim),
      on = {}, help = {} })
  end
  if #(ini.entries or {}) == 0 then add({ key = "noini", label = "Noch keine Reihenfolge", dim = true, disabled = true }) end

  add({ header = true, label = "Effekte" })
  local me = self:me()
  for _, ef in ipairs(st.effects or {}) do
    local remaining = (ef.endRound or round) - round + 1
    local own = ef.ownerSeat == self.session.seat
    local owner = ef.ownerSeat and self.session:seatName(ef.ownerSeat) or "DM"
    local sub = "von " .. owner
    if ef.target then sub = sub .. " · " .. D.signed(ef.target.delta or 0) .. " " .. (D.ABILITY_BY_KEY[ef.target.ability] or { label = "?" }).label end
    local it = { key = "e" .. ef.id, label = ef.name, sub = sub, color = UI.hex(ef.color or "#3c7dd9"),
      value = remaining > 0 and (remaining .. (remaining == 1 and " Runde" or " Runden")) or "abgelaufen",
      valueColor = remaining <= 0 and UI.c.bad or nil, on = {}, help = {} }
    if own then
      local function setRem(v)
        self.session:act({ type = "effect.update", id = ef.id, patch = { remaining = math.max(0, v) } })
        ef.endRound = round + math.max(0, v) - 1
        self:refresh()
      end
      it.on.left = function() setRem(remaining - 1) end
      it.on.right = function() setRem(remaining + 1) end
      it.on.x = function()
        self:app():menu("Effekt „" .. ef.name .. "“ löschen?", { { label = "Löschen" }, { label = "Behalten" } }, function(_, i)
          if i == 1 then self.session:act({ type = "effect.delete", id = ef.id }) end
        end)
      end
      it.help = { { "←/→", "Runden" }, { "X", "Löschen" } }
    end
    add(it)
  end
  add({ key = "eadd", label = "+ Eigenen Effekt anlegen", sub = "z. B. Segen, Trank, Konzentration", on = { a = function() self:addEffect() end }, help = { { "A", "Anlegen" } } })
  return items
end

function Round:addEffect()
  local app = self:app()
  app:keyboard({ title = "Name des Effekts", maxLen = 60, placeholder = "z. B. Segen" }, function(name)
    if not name or name == "" then return end
    local rounds = {}
    for _, n in ipairs({ 1, 2, 3, 5, 10, 20, 60, 100 }) do rounds[#rounds + 1] = { label = n .. (n == 1 and " Runde" or " Runden"), n = n } end
    rounds[5].sub = "1 Minute"
    rounds[7].sub = "10 Minuten"
    app:menu("Dauer", rounds, function(r)
      if not r then return end
      local kinds = { { label = "Nur Timer" } }
      for _, a in ipairs(D.ABILITIES) do kinds[#kinds + 1] = { label = a.label .. " ändern", ab = a.key } end
      app:menu("Wirkt auf ein Attribut?", kinds, function(k)
        if not k then return end
        if not k.ab then
          self.session:act({ type = "effect.add", name = name, rounds = r.n })
          return
        end
        local deltas = {}
        for _, d in ipairs({ -4, -2, -1, 1, 2, 4, 6, 8 }) do deltas[#deltas + 1] = { label = D.signed(d), d = d } end
        app:menu("Um wie viel?", deltas, function(dd)
          if not dd then return end
          self.session:act({ type = "effect.add", name = name, rounds = r.n, target = { kind = "character", id = self:me().id }, ability = k.ab, delta = dd.d })
        end, { selected = 5 })
      end)
    end, { selected = 5 })
  end)
end

return Round
