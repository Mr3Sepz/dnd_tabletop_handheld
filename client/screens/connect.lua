-- Startbildschirm: Server wählen oder eingeben, Platz wählen, beitreten.
local UI = require("ui")
local Store = require("store")
local Http = require("net.http")
local Session = require("session")

local Connect = {}
Connect.__index = Connect

function Connect.new(msg)
  local self = setmetatable({}, Connect)
  self.list = UI.List.new({ rowH = 38 })
  self.mode = "servers"
  self.notice = msg
  return self
end

function Connect:enter(app)
  self.app = app
  self:showServers()
end

local function parseAddress(s)
  s = (s or ""):gsub("^%s+", ""):gsub("%s+$", ""):gsub("^https?://", ""):gsub("/.*$", "")
  if s == "" then return nil end
  local host, port = s:match("^(.-):(%d+)$")
  if not host then host, port = s, 7777 end
  return host, tonumber(port)
end

function Connect:showServers()
  self.mode = "servers"
  self.server = nil
  local items = { { header = true, label = "Server" } }
  for i, sv in ipairs(Store.data.servers) do
    table.insert(items, {
      key = "s" .. i, label = sv.host .. ":" .. sv.port,
      sub = sv.lastSeat and ("Zuletzt Platz " .. sv.lastSeat) or "Gespeichert",
      on = {
        a = function() self:openServer(sv) end,
        x = function()
          self.app:menu("Server entfernen?", { { label = "Ja, " .. sv.host .. " vergessen" }, { label = "Nein" } }, function(o, idx)
            if idx == 1 then Store.forgetServer(i) self:showServers() end
          end)
        end,
      },
      help = { { "A", "Verbinden" }, { "X", "Entfernen" }, { "Start", "Menü" } },
    })
  end
  table.insert(items, {
    key = "new", label = "+ Neuer Server …", sub = "IP-Adresse des DM-Rechners, z. B. 192.168.1.20:7777",
    on = { a = function() self:askServer() end },
    help = { { "A", "Adresse eingeben" }, { "Start", "Menü" } },
  })
  table.insert(items, { header = true, label = "Einstellungen" })
  table.insert(items, {
    key = "name", label = "Spielername", value = Store.data.playerName ~= "" and Store.data.playerName or "–",
    on = { a = function()
      self.app:keyboard({ title = "Dein Name", text = Store.data.playerName, maxLen = 40 }, function(t)
        if t then Store.data.playerName = t Store.save() self:showServers() end
      end)
    end },
    help = { { "A", "Ändern" } },
  })
  table.insert(items, {
    key = "swap", label = "Tasten A/B und X/Y tauschen", value = Store.data.swapAB and "an" or "aus",
    sub = "Falls Bestätigen und Zurück vertauscht sind",
    on = { a = function() Store.data.swapAB = not Store.data.swapAB Store.save() self:showServers() end },
    help = { { "A", "Umschalten" } },
  })
  table.insert(items, { key = "quit", label = "Beenden", on = { a = function() love.event.quit() end }, help = { { "A", "Beenden" } } })
  self.list:setItems(items)
end

function Connect:askServer()
  self.app:keyboard({ title = "Server-Adresse", hint = "IP oder Name, optional :Port (Standard 7777)", maxLen = 80,
    placeholder = "192.168.1.20:7777", numeric = true }, function(t)
    local host, port = parseAddress(t)
    if host then self:openServer({ host = host, port = port, pin = "" }) end
  end)
end

function Connect:openServer(sv)
  self.server = { host = sv.host, port = sv.port, pin = sv.pin or "", lastSeat = sv.lastSeat }
  self.mode = "loading"
  self.loadingText = "Verbinde mit " .. sv.host .. ":" .. sv.port .. " …"
  Http.getJSON("http://" .. sv.host .. ":" .. sv.port .. "/api/public-info", function(info, err)
    if self.mode ~= "loading" then return end
    if not info then
      self:showServers()
      self.app:message("Keine Verbindung", "Der Server " .. sv.host .. ":" .. sv.port .. " antwortet nicht (" .. tostring(err) ..
        "). Läuft das Tabletop beim DM, und seid ihr im selben WLAN?")
      return
    end
    Store.rememberServer(self.server)
    self.info = info
    self:showSeats()
  end)
end

function Connect:showSeats()
  self.mode = "seats"
  local info = self.info
  local names = {}
  for _, c in ipairs(info.characters or {}) do names[c.seat] = c.name end
  local items = { { header = true, label = "Platz wählen" } }
  for _, s in ipairs(info.seats or {}) do
    local mine = Store.getClaim(self.server, s.seat)
    local status
    if mine then status = "Dein Platz – wieder verbinden"
    elseif s.taken then status = "belegt" .. (s.playerName ~= "" and (" von " .. s.playerName) or "") .. (s.online and " · online" or "")
    else status = "frei" end
    table.insert(items, {
      key = s.seat, label = "Platz " .. s.seat .. ": " .. (names[s.seat] or "?"), sub = status,
      color = mine and UI.c.good or s.taken and UI.c.bad or UI.c.dim,
      on = { a = function() self:chooseSeat(s, mine) end },
      help = { { "A", "Beitreten" }, { "Y", "Aktualisieren" }, { "B", "Zurück" } },
    })
  end
  self.list:setItems(items)
  if self.server.lastSeat then
    for i, it in ipairs(items) do if it.key == self.server.lastSeat then self.list.sel = i end end
  end
end

function Connect:chooseSeat(s, mine)
  local function go()
    if not mine and s.taken then
      self.app:message("Platz belegt", "Dieser Platz ist schon belegt. Der DM kann ihn in der DM-Ansicht freigeben.")
      return
    end
    self:join(s.seat)
  end
  if not mine and self.info.pinRequired and (self.server.pin or "") == "" then
    self.app:keyboard({ title = "Raum-PIN", hint = "Steht beim DM unter „Spieler einladen“", numeric = true, maxLen = 20 }, function(t)
      if t then self.server.pin = t go() end
    end)
  elseif not mine and (Store.data.playerName or "") == "" then
    self.app:keyboard({ title = "Dein Name", maxLen = 40 }, function(t)
      if t then Store.data.playerName = t Store.save() go() end
    end)
  else
    go()
  end
end

function Connect:join(seat)
  self.mode = "loading"
  self.loadingText = "Trete bei …"
  self.server.playerName = Store.data.playerName
  local session = Session.new(self.server, seat)
  local done = false
  session:on("joined", function()
    if done then return end
    done = true
    self.server.lastSeat = seat
    Store.rememberServer(self.server)
    self.app:setScreen(require("screens.game").new(session))
  end)
  session:on("joinError", function(err)
    if done then return end
    done = true
    session:close()
    if err == "Falsche PIN" then self.server.pin = "" end
    self:showSeats()
    self.app:message("Beitritt nicht möglich", tostring(err))
  end)
  session:on("connection", function(ok, msg)
    if not ok and not done and msg then self.loadingText = "Verbinde … (" .. tostring(msg) .. ")" end
  end)
  self.pending = session
  session:start()
end

function Connect:update(dt)
  if self.mode == "loading" and self.pending then self.pending:update() end
end

function Connect:handle(btn)
  if self.mode == "loading" then
    if btn == "b" then
      if self.pending then self.pending:close() self.pending = nil end
      if self.info then self:showSeats() else self:showServers() end
    end
    return
  end
  if btn == "b" and self.mode == "seats" then self:showServers() return end
  if btn == "y" and self.mode == "seats" then self:openServer(self.server) return end
  if btn == "start" then
    self.app:menu("Menü", { { label = "Info" }, { label = "Beenden" } }, function(o, i)
      if i == 1 then self.app:message("DnD-Tabletop " .. VERSION, "Spieler-Client für das selbst gehostete DnD-Tabletop. Verbindet sich über das WLAN mit dem Server des DM.") end
      if i == 2 then love.event.quit() end
    end)
    return
  end
  self.list:handle(btn)
end

function Connect:draw()
  UI.rect(UI.c.panel, 0, 0, UI.W, 64)
  UI.text("DnD-Tabletop", 20, 10, UI.f.huge, UI.c.accent)
  UI.textR("Spieler-Client " .. VERSION, UI.W - 20, 24, UI.f.small, UI.c.dim)
  if self.mode == "loading" then
    local dots = string.rep(".", math.floor(love.timer.getTime() * 3) % 4)
    UI.textC(self.loadingText .. dots, UI.W / 2, 220, UI.f.big, UI.c.text)
    UI.helpBar({ { "B", "Abbrechen" } })
    return
  end
  if self.mode == "seats" then
    UI.text(self.server.host .. ":" .. self.server.port, 20, 72, UI.f.norm, UI.c.dim)
  end
  local y = self.mode == "seats" and 92 or 74
  if self.notice and self.mode == "servers" then
    UI.text(self.notice, 20, 72, UI.f.norm, UI.c.warn)
    y = 94
  end
  self.list:draw(10, y, UI.W - 20, UI.H - y - 28)
  UI.helpBar(self.list:help() or { { "A", "Wählen" } })
end

return Connect
