-- Reiter „Inventar“: Münzen, Waffen (Angriff/Schaden würfeln, Munition), Zauber, Gegenstände.
local UI = require("ui")
local D = require("dnd")
local Base = require("tabs.base")
local json = require("lib.json")

local Inv = Base.extend("Inventar")
Inv.usesRollMode = true

local function copy(t) return json.decode(json.encode(t)) end
local COIN_DEFAULT = { pp = "PM", gp = "GM", sp = "SM", cp = "KM" }
local COIN_LABEL = { pp = "Platin", gp = "Gold", sp = "Silber", cp = "Kupfer" }
local COIN_COLOR = { pp = "#d8dde3", gp = "#e3b23c", sp = "#a9b0b8", cp = "#b8733a" }

function Inv:init() self.list.rowH = 36 end

function Inv:setCoin(k, v)
  v = math.max(0, math.min(99999999, v))
  self.session:patchMe({ coins = { [k] = v } }, function(m) m.coins = m.coins or {} m.coins[k] = v end)
end

function Inv:rollAttack(bonusText, name)
  local b = D.parseBonus(bonusText) or 0
  self.session:roll(D.d20(b, self:rollMode()), name .. " (Angriff)")
end

function Inv:rollDamage(dmgText, name)
  local expr = D.parseDamage(dmgText)
  if not expr then UI.toast("Kein Würfelausdruck im Schaden: " .. tostring(dmgText), "error") return end
  self.session:roll(expr, name .. " (Schaden)")
end

function Inv:build()
  local me = self:me()
  if not me then return {} end
  local st = self:state()
  local items = {}
  local function add(it) items[#items + 1] = it end

  add({ header = true, label = "Münzen" })
  for _, k in ipairs({ "pp", "gp", "sp", "cp" }) do
    local name = (st.coinNames and st.coinNames[k] ~= "" and st.coinNames[k]) or COIN_DEFAULT[k]
    add(Base.stepper(COIN_LABEL[k] .. " (" .. name .. ")", function() return (me.coins or {})[k] or 0 end, function(v) self:setCoin(k, v) end, {
      key = "coin" .. k, color = UI.hex(COIN_COLOR[k]),
      x = function() self:setCoin(k, ((me.coins or {})[k] or 0) - 10) end,
      y = function() self:setCoin(k, ((me.coins or {})[k] or 0) + 10) end,
      a = function()
        self:app():keyboard({ title = COIN_LABEL[k] .. " – Anzahl", text = tostring((me.coins or {})[k] or 0), numeric = true, maxLen = 9 }, function(t)
          local n = tonumber(t or "")
          if n then self:setCoin(k, math.floor(n)) self:refresh() end
        end)
      end,
      help = { { "←/→", "±1" }, { "X/Y", "±10" }, { "A", "Eingeben" } } }))
  end

  add({ header = true, label = "Waffen  (A: Angriff, X: Schaden)" })
  for i, wpn in ipairs(me.weapons or {}) do
    local sub = {}
    if wpn.attack ~= "" then sub[#sub + 1] = "Angriff " .. wpn.attack end
    if wpn.damage ~= "" then sub[#sub + 1] = wpn.damage end
    if wpn.ammo then sub[#sub + 1] = (wpn.ammo.name ~= "" and wpn.ammo.name or "Munition") .. " " .. wpn.ammo.cur .. "/" .. wpn.ammo.max end
    local function setAmmo(d)
      local list = copy(me.weapons)
      local a = list[i].ammo
      a.cur = math.max(0, math.min(a.max, a.cur + d))
      self.session:patchMe({ weapons = list }, function(m) m.weapons = list end)
      self:refresh()
    end
    local on = {
      a = function()
        self:rollAttack(wpn.attack, wpn.name)
        if wpn.ammo and wpn.ammo.cur > 0 then setAmmo(-1) end
      end,
      x = function() self:rollDamage(wpn.damage, wpn.name) end,
    }
    local help = { { "A", "Angriff" }, { "X", "Schaden" }, { "R2/L2", "Vorteil/Nachteil" } }
    if wpn.ammo then
      on.left = function() setAmmo(-1) end
      on.right = function() setAmmo(1) end
      help = { { "A", "Angriff (−1 Munition)" }, { "X", "Schaden" }, { "←/→", "Munition" } }
    end
    add({ key = "w" .. (wpn.id or i), label = wpn.name ~= "" and wpn.name or "Waffe", sub = table.concat(sub, " · "),
      value = wpn.ammo and tostring(wpn.ammo.cur) or nil, on = on, help = help })
  end
  if #(me.weapons or {}) == 0 then add({ key = "now", label = "Keine Waffen eingetragen", dim = true, disabled = true }) end

  add({ header = true, label = "Zauber" })
  for i, sp in ipairs(me.spells or {}) do
    local sub = {}
    if sp.attack ~= "" then sub[#sub + 1] = "Angriff " .. sp.attack end
    if sp.damage ~= "" then sub[#sub + 1] = sp.damage end
    if sp.range ~= "" then sub[#sub + 1] = sp.range end
    add({ key = "s" .. (sp.id or i), label = sp.name ~= "" and sp.name or "Zauber", sub = table.concat(sub, " · "),
      on = {
        a = function()
          if sp.attack ~= "" then self:rollAttack(sp.attack, sp.name) else self:rollDamage(sp.damage, sp.name) end
        end,
        x = function() self:rollDamage(sp.damage, sp.name) end,
      },
      help = { { "A", sp.attack ~= "" and "Angriff" or "Wirkung" }, { "X", "Schaden" } } })
  end
  if #(me.spells or {}) == 0 then add({ key = "nos", label = "Keine Zauber eingetragen", dim = true, disabled = true }) end

  add({ header = true, label = "Gegenstände" })
  local text = me.inventory or ""
  add({ key = "invedit", label = "Gegenstände bearbeiten", on = { a = function()
    self:app():keyboard({ title = "Inventar", text = text, multiline = true, maxLen = 5000 }, function(t)
      if t then self.session:patchMe({ inventory = t }, function(m) m.inventory = t end) self:refresh() end
    end)
  end }, help = { { "A", "Bearbeiten" } } })
  local n = 0
  for l in (text .. "\n"):gmatch("([^\n]*)\n") do
    if l ~= "" then
      n = n + 1
      add({ key = "il" .. n, label = "• " .. l, disabled = true })
    end
  end
  return items
end

return Inv
