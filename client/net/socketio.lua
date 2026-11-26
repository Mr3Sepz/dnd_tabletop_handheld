-- Socket.IO-Client (Protokoll 5 über Engine.IO 4, nur HTTP-Long-Polling).
-- Läuft im Hauptthread: verarbeitet eingehende Pakete in update(), verbindet sich
-- nach Abbrüchen selbst neu und ruft dann on("connect") erneut auf.
local json = require("lib.json")

local SocketIO = {}
SocketIO.__index = SocketIO

local generation = 0

function SocketIO.new(host, port)
  local self = setmetatable({}, SocketIO)
  self.baseUrl = "http://" .. host .. ":" .. tostring(port)
  self.handlers = {}
  self.acks = {}
  self.nextAck = 1
  self.status = "idle" -- idle | connecting | connected | waiting
  self.retryAt = 0
  self.retryDelay = 1
  self.lastError = nil
  self.closed = false
  return self
end

function SocketIO:on(ev, fn) self.handlers[ev] = fn end

function SocketIO:fire(ev, ...)
  local h = self.handlers[ev]
  if h then
    local ok, err = pcall(h, ...)
    if not ok then print("[socket] Fehler in Handler " .. ev .. ": " .. tostring(err)) end
  end
end

function SocketIO:open()
  generation = generation + 1
  self.gen = generation
  local g = tostring(self.gen)
  self.inCh = love.thread.getChannel("in_" .. g)
  self.outCh = love.thread.getChannel("out_" .. g)
  for _, name in ipairs({ "in_", "out_", "sid_", "ctl_", "ctlsend_" }) do love.thread.getChannel(name .. g):clear() end
  self.pollThread = love.thread.newThread("net/poll_thread.lua")
  self.sendThread = love.thread.newThread("net/send_thread.lua")
  self.pollThread:start(self.baseUrl, g)
  self.sendThread:start(self.baseUrl, g)
  self.status = "connecting"
  self.namespaceOpen = false
end

function SocketIO:stopThreads()
  if not self.gen then return end
  local g = tostring(self.gen)
  love.thread.getChannel("ctl_" .. g):push("stop")
  love.thread.getChannel("ctlsend_" .. g):push("stop")
  self.gen = nil
end

function SocketIO:connect()
  self.closed = false
  self:open()
end

function SocketIO:close()
  self.closed = true
  if self.status == "connected" and self.outCh then self.outCh:push("41") end
  -- Dem Sende-Thread kurz Zeit für das Abmelden lassen; die Threads beenden sich danach selbst.
  local g = self.gen and tostring(self.gen)
  if g then
    love.thread.getChannel("ctl_" .. g):push("stop")
    local t0 = love.timer.getTime()
    while self.outCh:getCount() > 0 and love.timer.getTime() - t0 < 0.3 do love.timer.sleep(0.02) end
    love.thread.getChannel("ctlsend_" .. g):push("stop")
  end
  self.gen = nil
  self.status = "idle"
end

function SocketIO:lost(reason)
  self:stopThreads()
  local was = self.status
  self.status = "waiting"
  self.lastError = reason
  self.namespaceOpen = false
  -- Offene Rückmeldungen verwerfen: der Server kennt die alte Sitzung nicht mehr.
  for id, cb in pairs(self.acks) do
    self.acks[id] = nil
    pcall(cb, { ok = false, error = "Verbindung unterbrochen" })
  end
  self.retryAt = love.timer.getTime() + self.retryDelay
  self.retryDelay = math.min(self.retryDelay * 1.6, 8)
  if was == "connected" then self:fire("disconnect", reason) end
  self:fire("error", reason)
end

--- Event senden. Der letzte Parameter darf eine Funktion für die Rückmeldung (Ack) sein.
function SocketIO:emit(ev, ...)
  local args = { ev, ... }
  local cb = nil
  if type(args[#args]) == "function" then cb = table.remove(args) end
  if self.status ~= "connected" then
    if cb then cb({ ok = false, error = "Keine Verbindung" }) end
    return false
  end
  local prefix = "42"
  if cb then
    local id = self.nextAck
    self.nextAck = id + 1
    self.acks[id] = cb
    prefix = prefix .. tostring(id)
  end
  self.outCh:push(prefix .. json.encode(args))
  return true
end

function SocketIO:handlePacket(pkt)
  local t = pkt:sub(1, 1)
  if t ~= "4" then return end
  local st = pkt:sub(2, 2)
  local rest = pkt:sub(3)
  if st == "0" then
    self.status = "connected"
    self.namespaceOpen = true
    self.retryDelay = 1
    self:fire("connect")
  elseif st == "1" then
    self:lost("Vom Server getrennt")
  elseif st == "4" then
    self:lost("Verbindung abgelehnt: " .. rest)
  elseif st == "2" or st == "3" then
    local idStr, payload = rest:match("^(%d*)(.*)$")
    local ok, args = pcall(json.decode, payload)
    if not ok or type(args) ~= "table" then
      print("[socket] Paket nicht lesbar: " .. tostring(args))
      return
    end
    if st == "2" then
      local name = table.remove(args, 1)
      self:fire(name, unpack(args))
    else
      local id = tonumber(idStr)
      local cb = id and self.acks[id]
      if cb then
        self.acks[id] = nil
        local okCb, err = pcall(cb, unpack(args))
        if not okCb then print("[socket] Fehler in Rückmeldung: " .. tostring(err)) end
      end
    end
  end
end

function SocketIO:update()
  if self.closed then return end
  if self.status == "waiting" then
    if love.timer.getTime() >= self.retryAt then self:open() end
    return
  end
  if not self.inCh then return end
  -- Begrenzt pro Bild, damit die Oberfläche flüssig bleibt
  for _ = 1, 30 do
    local pkt = self.inCh:pop()
    if not pkt then break end
    if pkt:sub(1, 1) == "!" then
      local kind, msg = pkt:match("^!(%a+):?(.*)$")
      if kind == "error" then
        self:lost(msg)
        return
      end
    else
      self:handlePacket(pkt)
    end
  end
  for _, th in ipairs({ self.pollThread, self.sendThread }) do
    local err = th and th:getError()
    if err then
      print("[socket] Thread-Fehler: " .. err)
      self:lost(err)
      return
    end
  end
end

return SocketIO
