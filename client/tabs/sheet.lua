-- Reiter „Bogen“: HP, Todesrettungswürfe, Zustände, Werte, Zauberplätze, Zähler, privates Notizbuch.
local UI = require("ui")
local Assets = require("assets")
local D = require("dnd")
local Base = require("tabs.base")
local json = require("lib.json")

local Sheet = Base.extend("Bogen")

local function copy(t) return json.decode(json.encode(t)) end
local function clamp(v, lo, hi) return math.max(lo, math.min(hi, v)) end

function Sheet:headerHeight() return 66 end

function Sheet:drawHeader(x, y, w, h)
  local me = self:me()
  if not me then return end
  UI.rect(UI.c.panel, x, y, w, h)
  local file = Assets.fileFor(self:state(), me.portraitAssetId, false)
  local p = file and Assets.portrait(file)
  UI.color(UI.c.panel2)
  love.graphics.circle("fill", x + 38, y + 33, 26)
  if p then
    love.graphics.setColor(1, 1, 1)
    love.graphics.draw(p, x + 12, y + 7, 0, 52 / p:getWidth(), 52 / p:getHeight())
  end
  UI.text(me.name or "?", x + 74, y + 6, UI.f.big, UI.c.text)
  local seatInfo = "Platz " .. self.session.seat .. " · Stufe " .. tostring(me.level or 1)
  UI.text(seatInfo, x + 74, y + 32, UI.f.small, UI.c.dim)
  -- HP-Balken
  local hp = me.hp or { cur = 0, max = 0, temp = 0 }
  local bx, bw = x + 300, w - 320
  UI.rect(UI.c.panel2, bx, y + 14, bw, 18, 5)
  local ratio = hp.max > 0 and clamp(hp.cur / hp.max, 0, 1) or 0
  UI.rect(ratio > 0.5 and UI.c.good or ratio > 0.25 and UI.c.warn or UI.c.bad, bx, y + 14, bw * ratio, 18, 5)
  if (hp.temp or 0) > 0 then UI.rect(UI.c.blue, bx + bw - math.min(bw, bw * hp.temp / math.max(1, hp.max)), y + 14, math.min(bw, bw * hp.temp / math.max(1, hp.max)), 18, 5, 0.75) end
  UI.textC(hp.cur .. " / " .. hp.max .. ((hp.temp or 0) > 0 and ("  (+" .. hp.temp .. " temp.)") or ""), bx + bw / 2, y + 15, UI.f.small, { 1, 1, 1 })
  local conds = {}
  for _, c in ipairs(me.conditions or {}) do conds[#conds + 1] = c.label end
  if #conds > 0 then UI.text(UI.fit(UI.f.small, table.concat(conds, " · "), bw), bx, y + 40, UI.f.small, UI.c.accent) end
end

function Sheet:setHp(field, v)
  self.session:patchMe({ hp = { [field] = v } }, function(me)
    local hp = me.hp
    hp[field] = v
    if field == "max" and hp.cur > v then hp.cur = v end
    if hp.cur > hp.max then hp.cur = hp.max end
    if field == "cur" and v > 0 then me.deathSaves = { success = 0, fail = 0 } end
  end)
end

function Sheet:build()
  local me = self:me()
  if not me or not me.hp then return { { header = true, label = "Kein Charakter auf diesem Platz" } } end
  local items = {}
  local function add(it) items[#items + 1] = it end
  local hp = me.hp

  add({ header = true, label = "Trefferpunkte" })
  add(Base.stepper("Aktuelle HP", function() return me.hp.cur end, function(v) self:setHp("cur", clamp(v, 0, me.hp.max)) end, {
    key = "hpcur", format = function(v) return v .. " / " .. me.hp.max end,
    x = function() -- 5 Schaden: zuerst temporäre HP
      local h0 = me.hp
      local fromTemp = math.min(h0.temp or 0, 5)
      local nt, nc = (h0.temp or 0) - fromTemp, clamp(h0.cur - (5 - fromTemp), 0, h0.max)
      self.session:patchMe({ hp = { temp = nt, cur = nc } }, function(m) m.hp.temp, m.hp.cur = nt, nc end)
    end,
    y = function() self:setHp("cur", clamp(me.hp.cur + 5, 0, me.hp.max)) end,
    help = { { "←/→", "−1/+1" }, { "X", "−5" }, { "Y", "+5" } },
  }))
  add(Base.stepper("Maximale HP", function() return me.hp.max end, function(v) self:setHp("max", clamp(v, 0, 9999)) end, { key = "hpmax" }))
  add(Base.stepper("Temporäre HP", function() return me.hp.temp or 0 end, function(v) self:setHp("temp", clamp(v, 0, 9999)) end, {
    key = "hptemp", x = function() self:setHp("temp", 0) end, help = { { "←/→", "Ändern" }, { "X", "Auf 0" } } }))
  if hp.cur <= 0 then
    local ds = me.deathSaves or { success = 0, fail = 0 }
    local function setDs(k, v)
      self.session:patchMe({ deathSaves = { success = k == "success" and v or ds.success, fail = k == "fail" and v or ds.fail } },
        function(m) m.deathSaves = m.deathSaves or { success = 0, fail = 0 } m.deathSaves[k] = v end)
    end
    local dots = function(n, c) return string.rep("●", n) .. string.rep("○", 3 - n) end
    add({ header = true, label = "Todesrettungswürfe" })
    add(Base.stepper("Erfolge", function() return (me.deathSaves or ds).success end, function(v) setDs("success", clamp(v, 0, 3)) end,
      { key = "dss", format = dots, color = UI.c.good, a = function() self.session:roll("1d20", "Todesrettungswurf") end,
        help = { { "←/→", "Ändern" }, { "A", "Würfeln" } } }))
    add(Base.stepper("Fehlschläge", function() return (me.deathSaves or ds).fail end, function(v) setDs("fail", clamp(v, 0, 3)) end,
      { key = "dsf", format = dots, color = UI.c.bad, a = function() self.session:roll("1d20", "Todesrettungswurf") end,
        help = { { "←/→", "Ändern" }, { "A", "Würfeln" } } }))
  end

  add({ header = true, label = "Zustände" })
  for i, c in ipairs(me.conditions or {}) do
    add({ key = "cond" .. (c.id or i), label = c.label, color = UI.hex(c.color), value = "",
      on = { a = function() self:removeCondition(i) end }, help = { { "A", "Entfernen" } } })
  end
  add({ key = "condadd", label = "+ Zustand hinzufügen", on = { a = function() self:addCondition() end }, help = { { "A", "Auswählen" } } })

  add({ header = true, label = "Werte" })
  for i, st in ipairs(me.stats or {}) do
    add({ key = "stat" .. (st.id or i), label = st.label ~= "" and st.label or "Wert", value = st.value ~= "" and st.value or "–",
      on = { a = function() self:editStat(i) end }, help = { { "A", "Ändern" } } })
  end

  local slots = me.slots or {}
  local anySlots = false
  for _, sl in ipairs(slots) do if (sl.max or 0) > 0 then anySlots = true end end
  if anySlots then
    add({ header = true, label = "Zauberplätze (● = verbraucht)" })
    for li, sl in ipairs(slots) do
      if (sl.max or 0) > 0 then
        add({ key = "slot" .. li, label = "Grad " .. sl.level,
          value = function()
            local s = ""
            for k = 1, sl.max do s = s .. ((sl.marks and sl.marks[k]) and "●" or "○") end
            return s .. "  " .. (sl.max - (sl.used or 0)) .. " frei"
          end,
          on = { right = function() self:useSlot(li, 1) end, left = function() self:useSlot(li, -1) end, a = function() self:useSlot(li, 1) end },
          help = { { "A/→", "Platz verbrauchen" }, { "←", "Zurückgeben" } } })
      end
    end
    add({ key = "rest", label = "Lange Rast: alle Plätze zurücksetzen", dim = false, on = { a = function()
      self:app():menu("Alle Zauberplätze zurücksetzen?", { { label = "Ja" }, { label = "Nein" } }, function(_, i)
        if i == 1 then
          local s = copy(me.slots)
          for _, sl in ipairs(s) do sl.used = 0 sl.marks = {} for k = 1, sl.max do sl.marks[k] = false end end
          self.session:patchMe({ slots = s }, function(m) m.slots = s end)
          self:refresh()
        end
      end)
    end }, help = { { "A", "Zurücksetzen" } } })
  end

  if #(me.counters or {}) > 0 then
    add({ header = true, label = "Zähler" })
    for i, c in ipairs(me.counters) do
      add(Base.stepper(c.name ~= "" and c.name or "Zähler", function() return me.counters[i].cur end, function(v)
        local list = copy(me.counters)
        list[i].cur = clamp(v, 0, list[i].max)
        self.session:patchMe({ counters = list }, function(m) m.counters = list end)
        self:refresh()
      end, { key = "ctr" .. (c.id or i), format = function(v) return v .. " / " .. me.counters[i].max end }))
    end
  end

  add({ header = true, label = "Notizbuch (nur für dich)" })
  local notes = me.privateNotes or ""
  local lines = {}
  for l in (notes .. "\n"):gmatch("([^\n]*)\n") do if l ~= "" then lines[#lines + 1] = l end end
  add({ key = "notes", label = #lines > 0 and "Notizen bearbeiten" or "+ Notiz schreiben", sub = lines[1],
    on = { a = function()
      self:app():keyboard({ title = "Notizbuch", text = notes, multiline = true, maxLen = 5000 }, function(t)
        if t then self.session:patchMe({ privateNotes = t }, function(m) m.privateNotes = t end) self:refresh() end
      end)
    end }, help = { { "A", "Bearbeiten" } } })
  for i, l in ipairs(lines) do
    add({ key = "nl" .. i, label = l, dim = true, disabled = true })
  end
  return items
end

function Sheet:useSlot(li, dir)
  local me = self:me()
  local s = copy(me.slots)
  local sl = s[li]
  sl.marks = sl.marks or {}
  for k = 1, sl.max do if sl.marks[k] == nil then sl.marks[k] = false end end
  if dir > 0 then
    for k = 1, sl.max do if not sl.marks[k] then sl.marks[k] = true break end end
  else
    for k = sl.max, 1, -1 do if sl.marks[k] then sl.marks[k] = false break end end
  end
  local used = 0
  for k = 1, sl.max do if sl.marks[k] then used = used + 1 end end
  sl.used = used
  self.session:patchMe({ slots = s }, function(m) m.slots = s end)
  self:refresh()
end

function Sheet:setConditions(list)
  local me = self:me()
  me.conditions = list
  self.session:act({ type = "conditions.set", target = { kind = "character", id = me.id }, conditions = list })
  self:refresh()
end

function Sheet:removeCondition(i)
  local list = copy(self:me().conditions or {})
  table.remove(list, i)
  self:setConditions(list)
end

function Sheet:addCondition()
  local have = {}
  for _, c in ipairs(self:me().conditions or {}) do have[c.key] = true end
  local opts = {}
  for _, c in ipairs(D.CONDITIONS) do
    if not have[c.key] then opts[#opts + 1] = { label = c.label, color = UI.hex(c.color), cond = c } end
  end
  opts[#opts + 1] = { label = "Eigener Zustand …", custom = true }
  self:app():menu("Zustand hinzufügen", opts, function(o)
    if not o then return end
    local list = copy(self:me().conditions or {})
    if o.custom then
      self:app():keyboard({ title = "Eigener Zustand", maxLen = 30 }, function(t)
        if t and t ~= "" then
          list[#list + 1] = { key = "custom", label = t, color = "#888888" }
          self:setConditions(list)
        end
      end)
    else
      list[#list + 1] = { key = o.cond.key, label = o.cond.label, color = o.cond.color }
      self:setConditions(list)
    end
  end)
end

function Sheet:editStat(i)
  local me = self:me()
  local st = me.stats[i]
  self:app():keyboard({ title = st.label, text = st.value, maxLen = 40, numeric = true }, function(t)
    if not t then return end
    local list = copy(me.stats)
    list[i].value = t
    self.session:patchMe({ stats = list }, function(m) m.stats = list end)
    self:refresh()
  end)
end

function Sheet:handle(btn, isRepeat)
  if isRepeat and (btn == "left" or btn == "right") then
    -- Schnelles Hoch-/Runterzählen nur bei HP und Zählern
    local it = self.list:current()
    if it and it.key and tostring(it.key):match("^slot") then return end
  end
  Base.handle(self, btn, isRepeat)
end

return Sheet
