-- Bilder vom Server: Download mit Zwischenspeicher, Verkleinerung großer Karten,
-- runde Porträts für Figuren und die Porträtleiste.
local Http = require("net.http")

local Assets = { images = {}, portraits = {}, state = {}, baseUrl = nil, onLoaded = nil }

local MAX_TEX = 2048 -- große Karten werden verkleinert (Speicher des Handhelds)
local SUPPORTED = { png = true, jpg = true, jpeg = true, bmp = true, tga = true }

function Assets.setServer(baseUrl, key)
  Assets.baseUrl = baseUrl
  Assets.cacheDir = "cache/" .. key:gsub("[^%w]", "_")
  love.filesystem.createDirectory(Assets.cacheDir)
end

function Assets.clear()
  Assets.images, Assets.portraits, Assets.state = {}, {}, {}
end

local function shrink(img)
  local w, h = img:getDimensions()
  local s = math.min(1, MAX_TEX / math.max(w, h))
  if s >= 1 then return img, 1 end
  local cw, ch = math.floor(w * s), math.floor(h * s)
  local canvas = love.graphics.newCanvas(cw, ch)
  love.graphics.push("all")
  love.graphics.origin()
  love.graphics.setScissor()
  love.graphics.setShader()
  love.graphics.setCanvas(canvas)
  love.graphics.clear(0, 0, 0, 0)
  love.graphics.setColor(1, 1, 1)
  love.graphics.draw(img, 0, 0, 0, s, s)
  love.graphics.pop()
  img:release()
  local out = love.graphics.newImage(canvas:newImageData())
  canvas:release()
  return out, s
end

--- Gibt das Bild zum Dateinamen zurück oder startet den Download (nil, Status).
--- Status: "loading" | "unsupported" | "error"
function Assets.get(file)
  if not file then return nil, "none" end
  local img = Assets.images[file]
  if img then return img end
  local st = Assets.state[file]
  if st then return nil, st end
  local ext = (file:match("%.(%w+)$") or ""):lower()
  if not SUPPORTED[ext] then
    Assets.state[file] = "unsupported"
    return nil, "unsupported"
  end
  Assets.state[file] = "loading"
  Http.request({ url = Assets.baseUrl .. "/assets/" .. file, file = Assets.cacheDir .. "/" .. file, decode = "image" }, function(r)
    if r.image then
      local ok, im = pcall(love.graphics.newImage, r.image)
      if ok then
        im:setFilter("linear", "linear")
        Assets.images[file] = shrink(im)
        Assets.state[file] = nil
        if Assets.onLoaded then Assets.onLoaded(file) end
        return
      end
    end
    Assets.state[file] = r.error and r.error:find("unterst") and "unsupported" or "error"
  end)
  return nil, "loading"
end

--- Datei zu einer Asset-ID (raw=false nimmt den runden Ausschnitt, falls vorhanden).
function Assets.fileFor(state, assetId, raw)
  if not state or not assetId then return nil end
  local list = state.assets or {}
  local a
  for _, x in ipairs(list) do if x.id == assetId then a = x break end end
  if a and not raw and a.cropAssetId then
    for _, x in ipairs(list) do if x.id == a.cropAssetId then a = x break end end
  end
  return a and a.file or nil, a
end

local stencilFn
--- Rundes Porträt (Durchmesser 128) aus einem Bild, zwischengespeichert.
function Assets.portrait(file)
  if not file then return nil end
  local p = Assets.portraits[file]
  if p then return p end
  local img = Assets.get(file)
  if not img then return nil end
  local size = 128
  local canvas = love.graphics.newCanvas(size, size)
  local iw, ih = img:getDimensions()
  local s = math.max(size / iw, size / ih)
  love.graphics.push("all")
  love.graphics.origin()
  love.graphics.setScissor()
  love.graphics.setShader()
  love.graphics.setBlendMode("alpha")
  love.graphics.setCanvas({ canvas, stencil = true })
  love.graphics.clear(0, 0, 0, 0)
  stencilFn = function() love.graphics.circle("fill", size / 2, size / 2, size / 2 - 1, 64) end
  love.graphics.stencil(stencilFn, "replace", 1)
  love.graphics.setStencilTest("greater", 0)
  love.graphics.setColor(1, 1, 1)
  love.graphics.draw(img, size / 2, size / 2, 0, s, s, iw / 2, ih / 2)
  love.graphics.setStencilTest()
  love.graphics.pop()
  canvas:setFilter("linear", "linear")
  Assets.portraits[file] = canvas
  return canvas
end

return Assets
