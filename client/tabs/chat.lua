-- Reiter „Chat“: Verlauf, Empfänger wählen, Nachricht tippen oder Schnellnachricht senden.
-- Nachrichten an einzelne Spieler sieht der DM nicht (wie im Browser).
local UI = require("ui")
local Store = require("store")

local Chat = { title = "Chat" }
Chat.__index = Chat

function Chat.new(game)
  local self = setmetatable({ game = game, session = game.session, to = "all", scroll = 0 }, Chat)
  return self
end

function Chat:refresh() end

function Chat:recipientLabel()
  if self.to == "all" then return "Alle" end
  local names = {}
  for _, r in ipairs(self.to) do names[#names + 1] = self.session:seatName(r) end
  return table.concat(names, ", ")
end

function Chat:chooseRecipient()
  local st = self.session.state
  local opts = { { label = "Alle", to = "all" }, { label = "Nur DM", to = { "dm" } } }
  for _, s in ipairs(st and st.seats or {}) do
    if s.seat ~= self.session.seat and s.taken then
      opts[#opts + 1] = { label = "Nur " .. self.session:seatName(s.seat), sub = (s.playerName ~= "" and s.playerName or nil), to = { s.seat } }
      opts[#opts + 1] = { label = "DM + " .. self.session:seatName(s.seat), to = { "dm", s.seat } }
    end
  end
  self.game.app:menu("Empfänger", opts, function(o) if o then self.to = o.to end end)
end

function Chat:send(text)
  if not text or text:gsub("%s", "") == "" then return end
  self.session:sendChat(self.to, text)
  self.scroll = 0
end

function Chat:handle(btn, isRepeat)
  if btn == "up" then self.scroll = self.scroll + 1 return end
  if btn == "down" then self.scroll = math.max(0, self.scroll - 1) return end
  if isRepeat then return end
  if btn == "a" then
    self.game.app:keyboard({ title = "Nachricht an " .. self:recipientLabel(), maxLen = 2000, multiline = false }, function(t) self:send(t) end)
  elseif btn == "x" then
    self:chooseRecipient()
  elseif btn == "y" then
    local opts = {}
    for _, q in ipairs(Store.data.quickChat or {}) do opts[#opts + 1] = { label = q } end
    self.game.app:menu("Schnellnachricht an " .. self:recipientLabel(), opts, function(o) if o then self:send(o.label) end end)
  end
end

function Chat:help()
  return { { "A", "Schreiben" }, { "Y", "Schnellnachricht" }, { "X", "Empfänger" }, { "↑/↓", "Blättern" } }
end

function Chat:draw(x, y, w, h)
  UI.rect(UI.c.panel, x, y, w, 30)
  UI.text("An: ", x + 10, y + 6, UI.f.norm, UI.c.dim)
  UI.text(UI.fit(UI.f.norm, self:recipientLabel(), w - 60), x + 40, y + 6, UI.f.norm, UI.c.accent)
  -- Nachrichten von unten nach oben
  local msgs = self.session.chat or {}
  local font = UI.f.norm
  local areaTop, bottom = y + 36, y + h - 6
  local yy = bottom
  local skip = self.scroll
  love.graphics.setScissor(x, areaTop, w, bottom - areaTop)
  for i = #msgs, 1, -1 do
    if skip > 0 then skip = skip - 1
    else
      local m = msgs[i]
      local mine = m.from == self.session.seat
      local toTxt = ""
      if m.to ~= "all" and type(m.to) == "table" then
        local names = {}
        for _, r in ipairs(m.to) do names[#names + 1] = self.session:seatName(r) end
        toTxt = " → " .. table.concat(names, ", ") .. " (privat)"
      end
      local lines = UI.wrap(font, m.text or "", w - 60)
      local bh = #lines * 19 + 24
      yy = yy - bh - 6
      local bx = mine and x + 40 or x + 10
      UI.rect(mine and { 0.22, 0.16, 0.10 } or (m.from == "dm" and { 0.20, 0.10, 0.10 } or UI.c.panel2), bx, yy, w - 50, bh, 6)
      local t = os.date("%H:%M", math.floor((m.ts or 0) / 1000))
      UI.text((m.name or "?") .. toTxt, bx + 8, yy + 3, UI.f.small, m.from == "dm" and UI.c.bad or UI.c.accent)
      UI.textR(t, bx + w - 58, yy + 3, UI.f.small, UI.c.dim)
      for li, l in ipairs(lines) do UI.text(l, bx + 8, yy + 20 + (li - 1) * 19, font, UI.c.text) end
      if yy < areaTop then break end
    end
  end
  love.graphics.setScissor()
  if #msgs == 0 then UI.textC("Noch keine Nachrichten", x + w / 2, y + h / 2, UI.f.norm, UI.c.dim) end
  if self.scroll > 0 then UI.textR("↓ " .. self.scroll .. " neuere", x + w - 10, y + h - 20, UI.f.small, UI.c.warn) end
end

return Chat
