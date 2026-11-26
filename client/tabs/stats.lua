-- Reiter „Werte“: Attribute, Rettungswürfe, Fertigkeiten, Angaben. A würfelt direkt.
-- R2 gedrückt halten = Vorteil, L2 = Nachteil. Aktive Attribut-Effekte zählen mit.
local UI = require("ui")
local D = require("dnd")
local Base = require("tabs.base")

local Stats = Base.extend("Werte")
Stats.usesRollMode = true

function Stats:headerHeight() return 34 end

function Stats:scores()
  local me = self:me()
  local st = self:state()
  return D.effectiveAbilities(me, st.effects, (st.initiative or {}).round or 1)
end

function Stats:drawHeader(x, y, w, h)
  local me = self:me()
  if not me then return end
  local scores = self:scores()
  local pb = D.prof(me.level)
  local passive = 10 + D.skillBonus(me, "perception", scores)
  UI.rect(UI.c.panel, x, y, w, h)
  UI.text(("Stufe %d   ·   Übungsbonus %s   ·   Passive Wahrnehmung %d"):format(me.level or 1, D.signed(pb), passive), x + 12, y + 8, UI.f.norm, UI.c.text)
end

function Stats:roll(bonus, label)
  self.session:roll(D.d20(bonus, self:rollMode()), label)
end

function Stats:build()
  local me = self:me()
  if not me or not me.abilities then return { { header = true, label = "Kein Charakterbogen" } } end
  local scores, delta = self:scores()
  local items = {}
  local function add(it) items[#items + 1] = it end
  local rollHelp = { { "A", "Würfeln" }, { "R2", "Vorteil" }, { "L2", "Nachteil" } }

  local dexMod = D.modifier(scores.dex)
  add({ key = "ini", label = "Initiative", value = D.signed(dexMod), on = { a = function() self:roll(dexMod, "Initiative") end }, help = rollHelp })

  add({ header = true, label = "Attribute  (A: Probe, X: Rettungswurf)" })
  for _, a in ipairs(D.ABILITIES) do
    local score = scores[a.key]
    local mod = D.modifier(score)
    local save = D.saveBonus(me, a.key, scores)
    local prof = me.saveProf and me.saveProf[a.key]
    local d = delta[a.key] or 0
    add({ key = "ab_" .. a.key, label = a.label .. "  " .. score .. (d ~= 0 and (" (" .. D.signed(d) .. " Effekt)") or ""),
      sub = "Rettungswurf " .. D.signed(save) .. (prof and " · geübt" or ""),
      value = D.signed(mod), valueColor = d ~= 0 and UI.c.blue or nil, rowH = 40,
      on = {
        a = function() self:roll(mod, a.label) end,
        x = function() self:roll(save, "Rettung " .. a.label) end,
      },
      help = { { "A", "Probe" }, { "X", "Rettungswurf" }, { "R2", "Vorteil" }, { "L2", "Nachteil" } } })
  end

  add({ header = true, label = "Fertigkeiten" })
  for _, s in ipairs(D.SKILLS) do
    local b = D.skillBonus(me, s.key, scores)
    local lvl = (me.skills or {})[s.key] or 0
    add({ key = "sk_" .. s.key, label = s.label, sub = D.ABILITY_BY_KEY[s.ab].short .. (lvl == 2 and " · Expertise" or lvl == 1 and " · geübt" or ""),
      color = lvl == 2 and UI.c.accent or lvl == 1 and UI.c.good or nil, value = D.signed(b),
      on = { a = function() self:roll(b, s.label) end }, help = rollHelp })
  end

  add({ header = true, label = "Angaben" })
  for _, p in ipairs(D.PERSONAL) do
    local v = (me.personal or {})[p.key] or ""
    add({ key = "p_" .. p.key, label = p.label, value = v ~= "" and v or "–",
      on = { a = function()
        self:app():keyboard({ title = p.label, text = v, maxLen = 60 }, function(t)
          if t then self.session:patchMe({ personal = { [p.key] = t } }, function(m) m.personal = m.personal or {} m.personal[p.key] = t end) self:refresh() end
        end)
      end }, help = { { "A", "Ändern" } } })
  end
  return items
end

-- Zweizeilige Einträge brauchen etwas mehr Platz
function Stats:init() self.list.rowH = 36 end

return Stats
