-- Gespeicherte Einstellungen: Server, Platz-Schlüssel, Spielername, Tastenbelegung.
local json = require("lib.json")

local Store = { data = nil }
local FILE = "settings.json"

local defaults = {
  servers = {},       -- { host, port, pin, playerName, lastSeat }
  claims = {},        -- ["host:port#seat"] = claimToken
  playerName = "",
  swapAB = false,
  quickChat = { "Bin gleich da", "Mein Zug!", "Ich warte", "Kurze Pause?", "Danke!", "Ja", "Nein", "Hilfe!" },
}

function Store.load()
  local d = {}
  if love.filesystem.getInfo(FILE) then
    local ok, v = pcall(json.decode, love.filesystem.read(FILE))
    if ok and type(v) == "table" then d = v end
  end
  for k, v in pairs(defaults) do if d[k] == nil then d[k] = v end end
  if type(d.claims) ~= "table" or #d.claims > 0 then d.claims = {} end
  Store.data = d
end

function Store.save()
  local d = Store.data
  if next(d.claims) == nil then d.claims = json.object({}) end
  love.filesystem.write(FILE, json.encode(d))
end

local function key(server, seat) return server.host .. ":" .. tostring(server.port) .. "#" .. tostring(seat) end

function Store.getClaim(server, seat) return Store.data.claims[key(server, seat)] end
function Store.setClaim(server, seat, token)
  Store.data.claims[key(server, seat)] = token
  Store.save()
end

--- Server merken (neuester zuerst).
function Store.rememberServer(server)
  local list = Store.data.servers
  for i = #list, 1, -1 do
    if list[i].host == server.host and tonumber(list[i].port) == tonumber(server.port) then table.remove(list, i) end
  end
  table.insert(list, 1, { host = server.host, port = server.port, pin = server.pin or "", lastSeat = server.lastSeat })
  while #list > 8 do table.remove(list) end
  Store.save()
end

function Store.forgetServer(i)
  table.remove(Store.data.servers, i)
  Store.save()
end

return Store
