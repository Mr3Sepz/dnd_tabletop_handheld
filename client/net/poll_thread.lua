-- Hintergrund-Thread: Engine.IO-v4-Handshake und Long-Polling (Empfang).
-- Argumente: baseUrl ("http://host:port"), gen (Verbindungsnummer).
-- Schreibt Pakete in Kanal "in_<gen>", Steuermeldungen beginnen mit "!".
local baseUrl, gen = ...
require("love.timer")
local http = require("socket.http")
local ltn12 = require("ltn12")

local inCh = love.thread.getChannel("in_" .. gen)
local outCh = love.thread.getChannel("out_" .. gen)
local sidCh = love.thread.getChannel("sid_" .. gen)
local ctl = love.thread.getChannel("ctl_" .. gen)

local function get(url, timeout)
  http.TIMEOUT = timeout
  local body = {}
  local ok, code = http.request({ url = url, sink = ltn12.sink.table(body), headers = { ["Accept"] = "*/*" } })
  if not ok then return nil, tostring(code) end
  if code ~= 200 then return nil, "HTTP " .. tostring(code) .. " " .. table.concat(body):sub(1, 80) end
  return table.concat(body)
end

local base = baseUrl .. "/socket.io/?EIO=4&transport=polling"
local open, err = get(base .. "&t=" .. tostring(os.time()), 6)
if not open or open:sub(1, 1) ~= "0" then
  inCh:push("!error:" .. tostring(err or "Unerwartete Antwort"))
  return
end
local sid = open:match('"sid":"([^"]+)"')
local pingInterval = tonumber(open:match('"pingInterval":(%d+)')) or 25000
inCh:push("!open:" .. open:sub(2))
-- Erst mit dem Namensraum "/" verbinden, dann dem Sende-Thread die Sitzung geben.
outCh:push("40")
sidCh:push(sid)

local url = base .. "&sid=" .. sid
local n = 0
while true do
  if ctl:pop() == "stop" then return end
  n = n + 1
  local body, e = get(url .. "&t=" .. n, pingInterval / 1000 + 20)
  if ctl:pop() == "stop" then return end
  if not body then
    inCh:push("!error:" .. tostring(e))
    return
  end
  -- Mehrere Pakete sind durch das Zeichen 0x1E getrennt.
  for pkt in (body .. "\30"):gmatch("([^\30]*)\30") do
    if pkt == "2" then
      outCh:push("3") -- Ping beantworten
    elseif pkt == "1" then
      inCh:push("!error:Verbindung vom Server geschlossen")
      return
    elseif pkt ~= "" and pkt ~= "6" then
      inCh:push(pkt)
    end
  end
end
