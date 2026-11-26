-- Reiter „Tagebuch“: Questlog (alle dürfen alles) und gemeinsame Notizen.
local UI = require("ui")
local Base = require("tabs.base")

local Journal = Base.extend("Tagebuch")

function Journal:init() self.list.rowH = 36 end

local function firstLine(s)
  return (tostring(s or ""):match("^([^\n]*)")) or ""
end

function Journal:who(by)
  if by == "dm" then return "DM" end
  if by == self.session.seat then return "dir" end
  return self.session:seatName(by)
end

function Journal:build()
  local st = self:state()
  local items = {}
  local function add(it) items[#items + 1] = it end
  add({ header = true, label = "Questlog" })
  local open, done = {}, {}
  for _, q in ipairs(st.quests or {}) do table.insert(q.done and done or open, q) end
  for _, list in ipairs({ open, done }) do
    for _, q in ipairs(list) do
      add({ key = "q" .. q.id, label = (q.done and "✓ " or "○ ") .. (q.title ~= "" and q.title or "(ohne Titel)"), dim = q.done,
        sub = (firstLine(q.text) ~= "" and firstLine(q.text) .. " · " or "") .. "von " .. self:who(q.by),
        on = { a = function() self:questMenu(q) end, x = function()
          q.done = not q.done
          self.session:act({ type = "quest.update", id = q.id, patch = { done = q.done } })
          self:refresh()
        end },
        help = { { "A", "Öffnen" }, { "X", q.done and "Wieder offen" or "Abhaken" } } })
    end
  end
  add({ key = "qadd", label = "+ Neuer Eintrag", on = { a = function()
    self:app():keyboard({ title = "Neue Quest / neuer Eintrag", maxLen = 120 }, function(t)
      if t and t ~= "" then self.session:act({ type = "quest.add", title = t }) end
    end)
  end }, help = { { "A", "Anlegen" } } })

  add({ header = true, label = "Gemeinsame Notizen (alle lesen und schreiben)" })
  local notes = (st.party and st.party.notes) or ""
  add({ key = "pnotes", label = "Notizen bearbeiten", on = { a = function()
    self:app():keyboard({ title = "Gemeinsame Notizen", text = notes, multiline = true, maxLen = 20000 }, function(t)
      if t then
        st.party.notes = t
        self.session:act({ type = "party.update", patch = { notes = t } })
        self:refresh()
      end
    end)
  end }, help = { { "A", "Bearbeiten" } } })
  local n = 0
  for l in (notes .. "\n"):gmatch("([^\n]*)\n") do
    for _, wl in ipairs(UI.wrap(UI.f.norm, l == "" and " " or l, UI.W - 60)) do
      n = n + 1
      add({ key = "pn" .. n, label = wl, disabled = true })
    end
  end
  return items
end

function Journal:questMenu(q)
  local app = self:app()
  app:menu(q.title ~= "" and q.title or "Eintrag", {
    { label = "Text lesen" }, { label = q.done and "Wieder öffnen" or "Abhaken" }, { label = "Text bearbeiten" },
    { label = "Titel ändern" }, { label = "Löschen" },
  }, function(_, i)
    if i == 1 then
      app:message(q.title, q.text ~= "" and q.text or "(kein Text)")
    elseif i == 2 then
      q.done = not q.done
      self.session:act({ type = "quest.update", id = q.id, patch = { done = q.done } })
      self:refresh()
    elseif i == 3 then
      app:keyboard({ title = q.title, text = q.text or "", multiline = true, maxLen = 20000 }, function(t)
        if t then q.text = t self.session:act({ type = "quest.update", id = q.id, patch = { text = t } }) self:refresh() end
      end)
    elseif i == 4 then
      app:keyboard({ title = "Titel", text = q.title or "", maxLen = 120 }, function(t)
        if t and t ~= "" then q.title = t self.session:act({ type = "quest.update", id = q.id, patch = { title = t } }) self:refresh() end
      end)
    elseif i == 5 then
      app:menu("Wirklich löschen?", { { label = "Löschen" }, { label = "Abbrechen" } }, function(_, j)
        if j == 1 then self.session:act({ type = "quest.delete", id = q.id }) end
      end)
    end
  end)
end

return Journal
