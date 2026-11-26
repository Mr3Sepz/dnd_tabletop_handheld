-- Hintergrund-Thread: schickt Engine.IO-Pakete per HTTP-POST.
-- Wartet auf die Sitzungs-ID, bündelt dann alle anstehenden Pakete in einem POST
-- (Engine.IO erlaubt immer nur einen POST gleichzeitig).
local baseUrl, gen = ...
require("love.timer")
local http = require("socket.http")
local ltn12 = require("ltn12")

local inCh = love.thread.getChannel("in_" .. gen)
local outCh = love.thread.getChannel("out_" .. gen)
local sidCh = love.thread.getChannel("sid_" .. gen)
local ctl = love.thread.getChannel("ctlsend_" .. gen)

local sid
while not sid do
  sid = sidCh:demand(0.5)
  if ctl:pop() == "stop" then return end
end
local url = baseUrl .. "/socket.io/?EIO=4&transport=polling&sid=" .. sid
http.TIMEOUT = 15

local n = 0
while true do
  local first = outCh:demand(0.5)
  if ctl:pop() == "stop" then return end
  if first then
    local list = { first }
    while true do
      local more = outCh:pop()
      if not more then break end
      list[#list + 1] = more
    end
    local body = table.concat(list, "\30")
    n = n + 1
    local resp = {}
    local ok, code = http.request({
      url = url .. "&t=s" .. n, method = "POST",
      headers = { ["Content-Type"] = "text/plain;charset=UTF-8", ["Content-Length"] = tostring(#body) },
      source = ltn12.source.string(body), sink = ltn12.sink.table(resp),
    })
    if not ok or code ~= 200 then
      inCh:push("!error:Senden fehlgeschlagen (" .. tostring(code) .. ")")
      return
    end
  end
end
