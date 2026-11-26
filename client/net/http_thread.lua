-- Hintergrund-Thread für einfache HTTP-Abrufe (Server-Infos, Bilder).
-- Aufträge kommen über "http_req" als Tabelle { id, url, file? , decode? }.
-- Mit file wird in den Speicherordner geschrieben; mit decode="image" wird das
-- Bild gleich hier dekodiert und als ImageData zurückgegeben.
require("love.filesystem")
require("love.image")
require("love.timer")
local http = require("socket.http")
local ltn12 = require("ltn12")

local req = love.thread.getChannel("http_req")
local res = love.thread.getChannel("http_res")
http.TIMEOUT = 8

while true do
  local job = req:demand()
  if job == "quit" then return end
  local out = { id = job.id }
  local data
  if job.file and love.filesystem.getInfo(job.file) then
    data = love.filesystem.read(job.file)
    out.cached = true
  else
    local body = {}
    local ok, code = http.request({ url = job.url, sink = ltn12.sink.table(body) })
    if ok and code == 200 then
      data = table.concat(body)
      if job.file then love.filesystem.write(job.file, data) end
    else
      out.error = ok and ("HTTP " .. tostring(code)) or tostring(code)
    end
  end
  if data then
    if job.decode == "image" then
      local okDec, img = pcall(function()
        return love.image.newImageData(love.filesystem.newFileData(data, job.file or "bild"))
      end)
      if okDec then out.image = img else out.error = "Bildformat nicht unterstützt" end
    else
      out.body = data
    end
  end
  res:push(out)
end
