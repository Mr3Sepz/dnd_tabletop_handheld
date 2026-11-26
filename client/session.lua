-- Spielsitzung: Verbindung als Spieler, gefilterter Spielstand, Chat und Würfe.
-- Entspricht public/js/net.js aus dem Tabletop-Repo.
local SocketIO = require("net.socketio")
local Store = require("store")
local Assets = require("assets")

local Session = {}
Session.__index = Session

function Session.new(server, seat, opts)
  local self = setmetatable({}, Session)
  self.server = server -- { host, port, pin, playerName }
  self.seat = seat
  self.opts = opts or {}
  self.state = nil
  self.chat = {}
  self.pendingSelf = 0
  self.listeners = {}
  self.joined = false
  self.socket = SocketIO.new(server.host, server.port)
  Assets.setServer(self.socket.baseUrl, server.host .. "_" .. server.port)
  self:wire()
  return self
end

function Session:emitLocal(ev, ...)
  for _, fn in ipairs(self.listeners[ev] or {}) do
    local ok, err = pcall(fn, ...)
    if not ok then print("[session] " .. ev .. ": " .. tostring(err)) end
  end
end

function Session:on(ev, fn)
  self.listeners[ev] = self.listeners[ev] or {}
  table.insert(self.listeners[ev], fn)
end

function Session:wire()
  local s = self.socket
  s:on("connect", function() self:join() end)
  s:on("disconnect", function()
    self.joined = false
    self:emitLocal("connection", false)
  end)
  s:on("error", function(msg) self:emitLocal("connection", false, msg) end)
  s:on("state", function(st) self:setState(st) end)
  s:on("token:moved", function(m) self:tokenMoved(m) end)
  s:on("dice", function(r) self:emitLocal("dice", r) end)
  s:on("chat", function(m)
    table.insert(self.chat, m)
    while #self.chat > 300 do table.remove(self.chat, 1) end
    self:emitLocal("chat", m)
  end)
  s:on("chat:history", function(list)
    self.chat = list or {}
    self:emitLocal("chatHistory")
  end)
  s:on("server:stopping", function() self:emitLocal("gone", "Spiel beendet", "Der DM hat den Server beendet.") end)
  s:on("kicked", function(k)
    Store.setClaim(self.server, self.seat, nil)
    self:emitLocal("gone", "Platz freigegeben", (k and k.reason) or "Der DM hat deinen Platz freigegeben.")
  end)
end

function Session:start() self.socket:connect() end

function Session:join()
  local payload = { mode = "player", seat = self.seat, pin = self.server.pin or "", playerName = self.server.playerName or "" }
  local claim = Store.getClaim(self.server, self.seat)
  if claim then payload.claimToken = claim end
  self.socket:emit("join", payload, function(res)
    if not res or not res.ok then
      self:emitLocal("joinError", res and res.error or "Keine Antwort")
      return
    end
    self.joined = true
    Store.setClaim(self.server, self.seat, res.claimToken)
    self:emitLocal("joined", res)
    self:emitLocal("connection", true)
  end)
end

function Session:close()
  self.socket:close()
end

function Session:update() self.socket:update() end

function Session:status()
  if self.socket.status == "connected" and self.joined then return "online" end
  if self.socket.status == "connecting" or self.socket.status == "connected" then return "connecting" end
  return "offline"
end

--- Eigener Charakter (volle Werte) und eigener Platz.
function Session:me()
  if not self.state then return nil end
  for _, c in ipairs(self.state.characters or {}) do
    if c.seat == self.seat then return c end
  end
end

function Session:scene() return self.state and self.state.scenes and self.state.scenes[1] end

function Session:setState(st)
  -- Solange eigene Änderungen unterwegs sind, den lokal schon geänderten Bogen behalten
  -- (sonst springen Werte bei schnellem Drücken kurz zurück).
  if self.pendingSelf > 0 and self.state then
    local mine = self:me()
    if mine then
      for i, c in ipairs(st.characters or {}) do
        if c.seat == self.seat then st.characters[i] = mine end
      end
    end
  end
  self.state = st
  self:emitLocal("state", st)
end

function Session:tokenMoved(m)
  local sc = self:scene()
  if not sc or sc.id ~= m.sceneId then return end
  for _, t in ipairs(sc.tokens or {}) do
    if t.id == m.id then
      if not (self.dragId == t.id) then t.x, t.y = m.x, m.y end
      break
    end
  end
  self:emitLocal("tokenMoved", m)
end

--- Aktion an den Server; cb(result|nil, error)
function Session:act(action, cb)
  local selfEdit = action.type == "character.update" or action.type == "conditions.set"
  if selfEdit then self.pendingSelf = self.pendingSelf + 1 end
  self.socket:emit("action", action, function(res)
    if selfEdit then self.pendingSelf = math.max(0, self.pendingSelf - 1) end
    if not res or not res.ok then
      local err = res and res.error or "Keine Verbindung"
      self:emitLocal("actionError", err, action)
      if cb then cb(nil, err) end
      return
    end
    if cb then cb(res.result or {}) end
  end)
end

--- Eigenen Charakter lokal ändern und an den Server schicken.
function Session:patchMe(patch, apply)
  local me = self:me()
  if not me then return end
  if apply then apply(me) end
  self:act({ type = "character.update", id = me.id, patch = patch })
  self:emitLocal("state", self.state)
end

function Session:roll(expr, label)
  self:act({ type = "dice.roll", expr = expr, label = label or "" })
end

function Session:sendChat(to, text, cb)
  self.socket:emit("chat.send", { to = to, text = text }, function(res)
    if not res or not res.ok then
      self:emitLocal("actionError", res and res.error or "Keine Verbindung")
      if cb then cb(false) end
      return
    end
    if cb then cb(true) end
  end)
end

--- Name eines Platzes (Charaktername und Spieler).
function Session:seatName(n)
  if n == "dm" then return "DM" end
  local st = self.state
  if not st then return "Platz " .. tostring(n) end
  for _, c in ipairs(st.characters or {}) do
    if c.seat == n then return c.name end
  end
  return "Platz " .. tostring(n)
end

return Session
