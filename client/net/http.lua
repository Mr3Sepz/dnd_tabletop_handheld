-- Einfache HTTP-Abrufe über zwei Hintergrund-Threads (Rückruf im Hauptthread).
local json = require("lib.json")

local Http = { pending = {}, nextId = 1, threads = {} }

function Http.init()
  for i = 1, 2 do
    local th = love.thread.newThread("net/http_thread.lua")
    th:start()
    Http.threads[i] = th
  end
  Http.res = love.thread.getChannel("http_res")
  Http.req = love.thread.getChannel("http_req")
end

--- opts: { url, file?, decode? }; cb(result) mit result.body / result.image / result.error
function Http.request(opts, cb)
  local id = Http.nextId
  Http.nextId = id + 1
  Http.pending[id] = cb
  Http.req:push({ id = id, url = opts.url, file = opts.file, decode = opts.decode })
  return id
end

function Http.getJSON(url, cb)
  Http.request({ url = url }, function(r)
    if r.error then return cb(nil, r.error) end
    local ok, v = pcall(json.decode, r.body)
    if not ok then return cb(nil, "Antwort nicht lesbar") end
    cb(v)
  end)
end

function Http.update()
  for _ = 1, 8 do
    local r = Http.res:pop()
    if not r then break end
    local cb = Http.pending[r.id]
    Http.pending[r.id] = nil
    if cb then
      local ok, err = pcall(cb, r)
      if not ok then print("[http] Fehler im Rückruf: " .. tostring(err)) end
    end
  end
  for _, th in ipairs(Http.threads) do
    local err = th:getError()
    if err then print("[http] Thread-Fehler: " .. err) end
  end
end

function Http.shutdown()
  for _ = 1, #Http.threads do Http.req:push("quit") end
end

return Http
