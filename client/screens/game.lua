-- Spielbildschirm: Reiterleiste oben, Inhalt, Hilfezeile unten.
-- L1/R1 wechseln die Reiter, Start öffnet das Menü.
local UI = require("ui")
local Store = require("store")
local Http = require("net.http")
local Assets = require("assets")
local D = require("dnd")

local Game = {}
Game.__index = Game

local TAB_MODULES = { "map", "sheet", "stats", "inventory", "dice", "chat", "round", "journal", "world" }

function Game.new(session)
  local self = setmetatable({}, Game)
  self.session = session
  self.contentY = 30
  self.contentH = UI.H - 30 - 22
  self.tabs = {}
  for i, name in ipairs(TAB_MODULES) do self.tabs[i] = require("tabs." .. name).new(self) end
  self.tab = 1
  self.unreadChat = 0
  return self
end

function Game:enter(app)
  self.app = app
  local s = self.session
  s:on("state", function() self:refresh() end)
  s:on("dice", function(r)
    local label = (r.label and r.label ~= "") and (r.label .. ": ") or ""
    UI.toast(("%s – %s%s = %s   %s"):format(r.by or "?", label, D.describe(r.expr), tostring(r.total), D.cleanDetail(r.detail)), "dice", 4.5)
  end)
  s:on("chat", function(m)
    if self.tabs[self.tab].title ~= "Chat" then
      self.unreadChat = self.unreadChat + 1
      if m.from ~= s.seat then UI.toast((m.name or "?") .. ": " .. (m.text or ""), "chat", 4) end
    end
    if self.tabs[6].refresh then self.tabs[6]:refresh() end
  end)
  s:on("chatHistory", function() if self.tabs[6].refresh then self.tabs[6]:refresh() end end)
  s:on("actionError", function(err) UI.toast(tostring(err), "error") end)
  s:on("gone", function(title, msg)
    self.gone = true
    UI.toasts = {}
    s:close()
    app:message(title, msg, function() app:setScreen(require("screens.connect").new()) end)
  end)
  s:on("connection", function(ok)
    if ok == false and not self.lostShown and not self.gone then self.lostShown = true UI.toast("Verbindung unterbrochen – verbinde neu …", "error") end
    if ok then self.lostShown = false end
  end)
  -- Zustände vom Server (falls der DM eigene Farben/Namen hat)
  Http.getJSON(s.socket.baseUrl .. "/shared/conditions.json", function(cat)
    if cat and cat.conditions then D.CONDITIONS = cat.conditions end
    if cat and cat.health then
      D.HEALTH_COLORS = {}
      for k, v in pairs(cat.health) do if type(v) == "string" then D.HEALTH_COLORS[k] = v end end
    end
  end)
  if s.state then self:refresh() end
end

function Game:leave()
  if self.session then self.session:close() end
end

function Game:refresh()
  for _, t in ipairs(self.tabs) do if t.refresh then t:refresh() end end
end

function Game:assetLoaded() end

function Game:update(dt)
  self.session:update()
  local t = self.tabs[self.tab]
  if t.update then t:update(dt) end
end

function Game:switchTab(dir)
  local cur = self.tabs[self.tab]
  if cur.leaveTab then cur:leaveTab() end
  self.tab = (self.tab - 1 + dir) % #self.tabs + 1
  local t = self.tabs[self.tab]
  if t.title == "Chat" then self.unreadChat = 0 end
  if t.enterTab then t:enterTab() end
end

function Game:openMenu()
  local app = self.app
  app:menu("Menü", {
    { label = "Zurück zum Spiel" },
    { label = "Tasten A/B tauschen", value = Store.data.swapAB and "an" or "aus" },
    { label = "Spielername ändern", value = Store.data.playerName },
    { label = "Verbindung trennen", sub = "Dein Platz bleibt reserviert" },
    { label = "Beenden" },
  }, function(_, i)
    if i == 2 then
      Store.data.swapAB = not Store.data.swapAB
      Store.save()
      UI.toast("A/B getauscht: " .. (Store.data.swapAB and "an" or "aus"))
    elseif i == 3 then
      app:keyboard({ title = "Spielername", text = Store.data.playerName, maxLen = 40 }, function(t)
        if t then
          Store.data.playerName = t
          Store.save()
          self.session:act({ type = "seat.rename", seat = self.session.seat, playerName = t })
        end
      end)
    elseif i == 4 then
      self.session:close()
      app:setScreen(require("screens.connect").new())
    elseif i == 5 then
      love.event.quit()
    end
  end)
end

function Game:handle(btn, isRepeat)
  local t = self.tabs[self.tab]
  local claims = t.wantsShoulders and t:wantsShoulders()
  if not claims and (btn == "l1" or btn == "r1") then
    if not isRepeat then self:switchTab(btn == "l1" and -1 or 1) end
    return
  end
  if btn == "start" and not isRepeat then self:openMenu() return end
  if t.handle then t:handle(btn, isRepeat) end
end

function Game:release(btn)
  local t = self.tabs[self.tab]
  if t.release then t:release(btn) end
end

function Game:drawTopBar()
  UI.rect({ 0.05, 0.045, 0.06 }, 0, 0, UI.W, 30)
  local f = UI.f.small
  -- Verbindung und eigene HP rechts
  local status = self.session:status()
  local col = status == "online" and UI.c.good or status == "connecting" and UI.c.warn or UI.c.bad
  local me = self.session:me()
  local right = UI.W - 8
  UI.color(col)
  love.graphics.circle("fill", right - 5, 15, 5)
  right = right - 16
  if me and me.hp then
    local hpTxt = me.hp.cur .. "/" .. me.hp.max .. (me.hp.temp and me.hp.temp > 0 and ("+" .. me.hp.temp) or "")
    local hcol = me.hp.cur <= 0 and UI.c.bad or (me.hp.cur <= me.hp.max / 2 and UI.c.warn or UI.c.good)
    UI.textR(hpTxt, right, 8, f, hcol)
    right = right - f:getWidth(hpTxt) - 6
    UI.textR("HP", right, 8, f, UI.c.dim)
    right = right - 22
  end
  -- Reiter
  local n = #self.tabs
  local x = 4
  local avail = right - 4
  local widths, total = {}, 0
  for i, t in ipairs(self.tabs) do
    local label = t.title
    if t.title == "Chat" and self.unreadChat > 0 then label = label .. " " .. self.unreadChat end
    widths[i] = { label, f:getWidth(label) + 12 }
    total = total + widths[i][2]
  end
  local gap = math.max(0, (avail - total) / n)
  for i = 1, n do
    local label, w = widths[i][1], widths[i][2] + gap
    if i == self.tab then
      UI.rect(UI.c.sel, x, 3, w - 2, 24, 5)
      UI.textC(label, x + (w - 2) / 2, 9, f, UI.c.text)
    else
      UI.textC(label, x + (w - 2) / 2, 9, f, (self.tabs[i].title == "Chat" and self.unreadChat > 0) and UI.c.accent or UI.c.dim)
    end
    x = x + w
  end
end

function Game:draw()
  local t = self.tabs[self.tab]
  t:draw(0, self.contentY, UI.W, self.contentH)
  self:drawTopBar()
  local help = (t.help and t:help()) or {}
  local items = {}
  for _, h in ipairs(help) do items[#items + 1] = h end
  if not (t.wantsShoulders and t:wantsShoulders()) then items[#items + 1] = { "L1/R1", "Reiter" } end
  UI.helpBar(items)
end

return Game
