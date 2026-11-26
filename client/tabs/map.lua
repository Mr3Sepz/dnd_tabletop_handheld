-- Reiter „Karte“: Szene wie public/js/board.js (Hintergrund, Raster, Zeichnungen, Nebel,
-- Nacht mit Lichtern, Figuren) plus Steuerung per Cursor: eigene Figur bewegen, messen,
-- Zauberschablonen legen. Oben die Porträtleiste.
local UI = require("ui")
local Input = require("input")
local Assets = require("assets")
local D = require("dnd")

local MapTab = { title = "Karte" }
MapTab.__index = MapTab

local FOG_COLOR = { 0.043, 0.043, 0.063 }
local STRIP_H = 46

function MapTab.new(game)
  local self = setmetatable({}, MapTab)
  self.game = game
  self.session = game.session
  self.cam = { x = 0, y = 0, zoom = 0.5 }
  self.cursor = { x = 0, y = 0 }
  self.mode = "cursor"
  self.fogKey = nil
  self.nightKey = nil
  self.fitted = nil
  self.sendTimer = 0
  self.showStrip = true
  return self
end

-- ------------------------------------------------------------------ Geometrie

function MapTab:scene() return self.session:scene() end

function MapTab:grid()
  local sc = self:scene()
  return sc and sc.grid or { size = 70, feet = 5, enabled = false }
end

function MapTab:mapSize()
  local sc = self:scene()
  if not sc then return 1400, 1000 end
  local _, a = Assets.fileFor(self.session.state, sc.background and sc.background.assetId, true)
  local w, h
  if a then w, h = a.width * (sc.mapScale or 1), a.height * (sc.mapScale or 1)
  else local g = (sc.grid and sc.grid.size) or 70 w, h = g * 30, g * 20 end
  if (sc.rotation or 0) % 180 ~= 0 then return h, w end
  return w, h
end

--- Einrasten wie board.snap(): ungerade Größen in die Feldmitte, gerade auf Kreuzungen
function MapTab:snap(x, y, size)
  local g = self:grid()
  if not g.enabled or not g.snap then return x, y end
  size = size or 1
  local off = (math.floor(size + 0.5) % 2 == 1 or size < 1) and 0.5 or 0
  local gs = g.size
  local function r(v) return math.floor(v + 0.5) end
  return r((x - (g.offsetX or 0)) / gs - off) * gs + (g.offsetX or 0) + off * gs,
    r((y - (g.offsetY or 0)) / gs - off) * gs + (g.offsetY or 0) + off * gs
end

function MapTab:distance(dx, dy)
  local g = self:grid()
  local cells = math.max(math.abs(dx), math.abs(dy)) / (g.size or 70)
  return math.floor(cells * (g.feet or 5) + 0.5), math.floor(cells * 10 + 0.5) / 10
end

function MapTab:view()
  local x, y = 0, self.game.contentY
  return x, y, UI.W, self.game.contentH
end

function MapTab:toScreen(wx, wy)
  local vx, vy, vw, vh = self:view()
  return vx + vw / 2 + (wx - self.cam.x) * self.cam.zoom, vy + vh / 2 + (wy - self.cam.y) * self.cam.zoom
end

function MapTab:fit()
  local w, h = self:mapSize()
  local _, _, vw, vh = self:view()
  self.cam.zoom = math.min(vw / w, (vh - STRIP_H) / h) * 0.95
  self.cam.x, self.cam.y = w / 2, h / 2 - STRIP_H / 2 / self.cam.zoom
end

function MapTab:follow(wx, wy)
  local _, _, vw, vh = self:view()
  local z = self.cam.zoom
  local mx, my = vw * 0.32 / z, vh * 0.30 / z
  if wx < self.cam.x - mx then self.cam.x = wx + mx elseif wx > self.cam.x + mx then self.cam.x = wx - mx end
  if wy < self.cam.y - my then self.cam.y = wy + my elseif wy > self.cam.y + my then self.cam.y = wy - my end
end

-- ------------------------------------------------------------------ Daten

function MapTab:ownTokens()
  local out = {}
  local sc = self:scene()
  for _, t in ipairs(sc and sc.tokens or {}) do
    if t.ownerSeat == self.session.seat then out[#out + 1] = t end
  end
  return out
end

function MapTab:refresh()
  local sc = self:scene()
  if not sc then return end
  local key = sc.id .. ":" .. tostring(sc.rotation or 0)
  if self.fitted ~= key then
    self.fitted = key
    self:fit()
    local own = self:ownTokens()[1]
    if own then
      self.cursor.x, self.cursor.y = own.x, own.y
      self:follow(own.x, own.y)
    else
      local w, h = self:mapSize()
      self.cursor.x, self.cursor.y = self:snap(w / 2, h / 2)
    end
    if self.mode ~= "cursor" then self:cancelMode() end
  end
  -- Getragene Figur verschwunden (z. B. Szene gewechselt)?
  if self.mode == "move" and not self:findToken(self.moving.id) then self.mode = "cursor" self.session.dragId = nil end
end

function MapTab:findToken(id)
  local sc = self:scene()
  for _, t in ipairs(sc and sc.tokens or {}) do if t.id == id then return t end end
end

function MapTab:tokenAt(x, y)
  local sc = self:scene()
  if not sc then return end
  local g = sc.grid.size or 70
  local best, bestD
  for i = #sc.tokens, 1, -1 do
    local t = sc.tokens[i]
    local r = (t.size or 1) * g / 2
    local d = math.sqrt((t.x - x) ^ 2 + (t.y - y) ^ 2)
    if d <= math.max(r, g * 0.45) and (not bestD or d < bestD) then best, bestD = t, d end
  end
  return best
end

function MapTab:templateAt(x, y)
  local sc = self:scene()
  if not sc then return end
  local g = sc.grid.size or 70
  for i = #sc.drawings, 1, -1 do
    local d = sc.drawings[i]
    if d.type == "template" and math.sqrt((d.x - x) ^ 2 + (d.y - y) ^ 2) <= g * 0.6 then return d end
  end
end

-- ------------------------------------------------------------------ Nebel und Nacht (zwischengespeichert)

local function fogScale(w, h) return math.min(1, 1024 / math.max(w, h)) end

local function drawShapeInto(sh, s)
  if sh.type == "all" then
    love.graphics.rectangle("fill", -10, -10, 100000, 100000)
  elseif sh.type == "rect" then
    love.graphics.rectangle("fill", sh.x * s, sh.y * s, sh.w * s, sh.h * s)
  elseif sh.type == "circle" then
    love.graphics.circle("fill", sh.x * s, sh.y * s, sh.r * s, 48)
  elseif sh.type == "stroke" then
    local p = sh.points or {}
    local r = sh.r * s
    love.graphics.setLineWidth(r * 2)
    love.graphics.setLineJoin("none")
    for i = 1, #p - 1, 2 do
      love.graphics.circle("fill", p[i] * s, p[i + 1] * s, r, 32)
      if i + 3 <= #p then love.graphics.line(p[i] * s, p[i + 1] * s, p[i + 2] * s, p[i + 3] * s) end
    end
  end
end

function MapTab:updateFog()
  local sc = self:scene()
  local fog = sc and sc.fog
  if not fog or not fog.enabled then self.fogCanvas = nil self.fogKey = nil return end
  local w, h = self:mapSize()
  local shapes = fog.shapes or {}
  local last = shapes[#shapes]
  local key = sc.id .. "|" .. #shapes .. "|" .. tostring(last and last.id) .. "|" .. w .. "x" .. h
  if key == self.fogKey then return end
  self.fogKey = key
  local s = fogScale(w, h)
  local cw, ch = math.max(1, math.ceil(w * s)), math.max(1, math.ceil(h * s))
  if not self.fogCanvas or self.fogCanvas:getWidth() ~= cw or self.fogCanvas:getHeight() ~= ch then
    self.fogCanvas = love.graphics.newCanvas(cw, ch)
    self.fogCanvas:setFilter("linear", "linear")
  end
  love.graphics.push("all")
  love.graphics.origin()
  love.graphics.setScissor()
  love.graphics.setCanvas(self.fogCanvas)
  love.graphics.clear(FOG_COLOR[1], FOG_COLOR[2], FOG_COLOR[3], 1)
  love.graphics.setBlendMode("replace")
  for _, sh in ipairs(shapes) do
    if sh.op == "reveal" then love.graphics.setColor(0, 0, 0, 0) else love.graphics.setColor(FOG_COLOR[1], FOG_COLOR[2], FOG_COLOR[3], 1) end
    drawShapeInto(sh, s)
  end
  love.graphics.pop()
  self.fogS = s
end

local glowImg
local function glow()
  if glowImg then return glowImg end
  local n = 64
  local id = love.image.newImageData(n, n)
  id:mapPixel(function(x, y)
    local d = math.sqrt((x - n / 2 + 0.5) ^ 2 + (y - n / 2 + 0.5) ^ 2) / (n / 2)
    local a
    if d <= 0.55 then a = 1 - 0.15 * (d / 0.55) elseif d <= 1 then a = 0.85 * (1 - (d - 0.55) / 0.45) else a = 0 end
    return 1, 1, 1, a
  end)
  glowImg = love.graphics.newImage(id)
  glowImg:setFilter("linear", "linear")
  return glowImg
end

local nightShader
local function shader()
  if nightShader then return nightShader end
  nightShader = love.graphics.newShader([[
    vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
      float m = clamp(Texel(tex, tc).r, 0.0, 1.0); // Licht steckt im Rotkanal (additiv gemalt)
      vec3 dark = vec3(0.039, 0.078, 0.25);
      vec3 warm = vec3(1.0, 0.45, 0.08);
      float a = 0.62 * (1.0 - m) + 0.16 * m;
      return vec4(mix(dark, warm, m), a);
    }
  ]])
  return nightShader
end

function MapTab:updateNight()
  local sc = self:scene()
  if not sc or not sc.night then self.nightCanvas = nil self.nightKey = nil return end
  local w, h = self:mapSize()
  local lights = sc.lights or {}
  local last = lights[#lights]
  local key = sc.id .. "|" .. #lights .. "|" .. tostring(last and last.id) .. "|" .. w .. "x" .. h
  if key == self.nightKey then return end
  self.nightKey = key
  local s = fogScale(w, h)
  local cw, ch = math.max(1, math.ceil(w * s)), math.max(1, math.ceil(h * s))
  self.nightCanvas = love.graphics.newCanvas(cw, ch)
  self.nightCanvas:setFilter("linear", "linear")
  local img = glow()
  love.graphics.push("all")
  love.graphics.origin()
  love.graphics.setScissor()
  love.graphics.setCanvas(self.nightCanvas)
  love.graphics.clear(0, 0, 0, 0)
  for _, l in ipairs(lights) do
    local p = l.points or {}
    if l.erase then
      love.graphics.setBlendMode("replace")
      love.graphics.setColor(0, 0, 0, 0)
      drawShapeInto({ type = "stroke", points = p, r = l.r }, s)
    else
      love.graphics.setBlendMode("add")
      love.graphics.setColor(1, 1, 1, 1)
      local step = math.max(8, l.r * 0.45)
      local lx, ly
      for i = 1, #p - 1, 2 do
        local x, y = p[i], p[i + 1]
        if not lx or math.sqrt((x - lx) ^ 2 + (y - ly) ^ 2) >= step or i + 2 >= #p then
          local rr = l.r * 1.35 * s
          love.graphics.draw(img, x * s, y * s, 0, rr * 2 / 64, rr * 2 / 64, 32, 32)
          lx, ly = x, y
        end
      end
    end
  end
  love.graphics.pop()
  self.nightS = s
end

-- ------------------------------------------------------------------ Zeichnen

local function setHex(hex, a) local c = UI.hex(hex) love.graphics.setColor(c[1], c[2], c[3], a or 1) end

function MapTab:drawTemplateShape(d, alphaMul)
  local g = self:grid()
  local L = ((d.sizeFt or 20) / (g.feet or 5)) * (g.size or 70)
  local fill = d.fill or "#f26b1d"
  local stroke = d.stroke or "#b2410e"
  local function both(mode, ...)
    setHex(fill, 0.35 * (alphaMul or 1))
    love.graphics[mode]("fill", ...)
    setHex(stroke, alphaMul or 1)
    love.graphics.setLineWidth(2 / self.cam.zoom)
    love.graphics[mode]("line", ...)
  end
  if d.shape == "cone" then both("polygon", 0, 0, L, -L / 2, L, L / 2)
  elseif d.shape == "line" then both("rectangle", 0, -g.size / 2, L, g.size)
  elseif d.shape == "square" then both("rectangle", -L / 2, -L / 2, L, L)
  else both("circle", 0, 0, L, 64) end
  setHex("#b2410e", alphaMul or 1)
  love.graphics.circle("fill", 0, 0, 5 / self.cam.zoom * 1.5)
end

function MapTab:drawDrawing(d)
  local st = self.session.state
  love.graphics.push()
  love.graphics.translate(d.x or 0, d.y or 0)
  love.graphics.rotate(math.rad(d.rotation or 0))
  local op = d.opacity or 1
  local sw = d.strokeWidth or 3
  love.graphics.setLineWidth(sw)
  love.graphics.setLineJoin("bevel")
  if d.type == "rect" then
    if d.fill then setHex(d.fill, op) love.graphics.rectangle("fill", -d.w / 2, -d.h / 2, d.w, d.h) end
    if sw > 0 then setHex(d.stroke or "#2b2118", op) love.graphics.rectangle("line", -d.w / 2, -d.h / 2, d.w, d.h) end
  elseif d.type == "ellipse" then
    if d.fill then setHex(d.fill, op) love.graphics.ellipse("fill", 0, 0, d.w / 2, d.h / 2, 48) end
    if sw > 0 then setHex(d.stroke or "#2b2118", op) love.graphics.ellipse("line", 0, 0, d.w / 2, d.h / 2, 48) end
  elseif d.type == "line" then
    local p = d.points or {}
    if #p >= 4 then
      setHex(d.stroke or "#2b2118", op)
      love.graphics.line(p)
      for i = 1, #p - 1, 2 do love.graphics.circle("fill", p[i], p[i + 1], sw / 2, 12) end
    end
  elseif d.type == "image" then
    local file = Assets.fileFor(st, d.assetId, true)
    local img = file and Assets.get(file)
    if img then
      love.graphics.setColor(1, 1, 1, op)
      love.graphics.draw(img, -d.w / 2, -d.h / 2, 0, d.w / img:getWidth(), d.h / img:getHeight())
    else
      love.graphics.setColor(0.8, 0.8, 0.8, op * 0.7)
      love.graphics.rectangle("fill", -d.w / 2, -d.h / 2, d.w, d.h)
    end
  elseif d.type == "template" then
    self:drawTemplateShape(d)
  end
  love.graphics.pop()
end

function MapTab:currentRefId()
  local ini = self.session.state.initiative
  if not ini or not ini.currentId then return nil end
  for _, e in ipairs(ini.entries or {}) do
    if e.id == ini.currentId then return e.refId, e end
  end
end

function MapTab:drawToken(t, g, curRef, curEntry)
  local r = (t.size or 1) * g / 2
  local st = self.session.state
  local file = Assets.fileFor(st, t.assetId, false)
  local portrait = file and Assets.portrait(file)
  local dead = t.condition == "tot"
  love.graphics.push()
  love.graphics.translate(t.x, t.y)
  local lw = 2 / self.cam.zoom
  setHex(t.color or "#8a6d3b")
  love.graphics.circle("fill", 0, 0, r, 48)
  if portrait then
    love.graphics.setColor(1, 1, 1)
    love.graphics.draw(portrait, -r, -r, 0, 2 * r / portrait:getWidth(), 2 * r / portrait:getHeight())
  end
  love.graphics.setLineWidth(math.max(lw, 2))
  setHex("#2b2118")
  love.graphics.circle("line", 0, 0, r, 48)
  if dead then
    love.graphics.setColor(0.33, 0.33, 0.33, 0.55)
    love.graphics.circle("fill", 0, 0, r, 48)
    setHex("#222222")
    love.graphics.setLineWidth(3)
    love.graphics.line(-r * 0.6, -r * 0.6, r * 0.6, r * 0.6)
    love.graphics.line(r * 0.6, -r * 0.6, -r * 0.6, r * 0.6)
  end
  -- Eigene Figur: blauer Ring; wer gerade dran ist: goldener Ring
  local isCurrent = curRef and (t.refId == curRef or (curEntry and curEntry.kind == "group" and false))
  if t.ownerSeat == self.session.seat then
    love.graphics.setColor(0.24, 0.55, 1, 0.95)
    love.graphics.setLineWidth(3 / self.cam.zoom)
    love.graphics.circle("line", 0, 0, r + 4 / self.cam.zoom, 48)
  end
  if isCurrent then
    love.graphics.setColor(1, 0.8, 0.2, 0.95)
    love.graphics.setLineWidth(4 / self.cam.zoom)
    love.graphics.circle("line", 0, 0, r + 9 / self.cam.zoom, 48)
  end
  -- Marker oben rechts
  local br = math.max(9, r * 0.38)
  if t.badgeColor then
    setHex(t.badgeColor)
    love.graphics.circle("fill", r * 0.72, -r * 0.72, br, 24)
    love.graphics.setColor(1, 1, 1)
    love.graphics.setLineWidth(2.5)
    love.graphics.circle("line", r * 0.72, -r * 0.72, br, 24)
  elseif t.label and t.label ~= "" then
    love.graphics.setColor(1, 1, 1)
    love.graphics.circle("fill", r * 0.72, -r * 0.72, br, 24)
    setHex("#2b2118")
    love.graphics.setLineWidth(1.5)
    love.graphics.circle("line", r * 0.72, -r * 0.72, br, 24)
  end
  love.graphics.pop()
end

function MapTab:drawTokenOverlay(t, g, sx, sy)
  -- Texte in Bildschirmgröße, damit sie lesbar bleiben
  local r = (t.size or 1) * g / 2 * self.cam.zoom
  local file = Assets.fileFor(self.session.state, t.assetId, false)
  if not (file and Assets.portrait(file)) and (not t.label or t.label == "") and not t.badgeColor then
    local ini = (t.name or "?"):sub(1, 2)
    UI.textC(ini, sx, sy - 8, UI.f.norm, { 1, 1, 1 })
  end
  if t.label and t.label ~= "" and not t.badgeColor and r > 8 then
    local br = math.max(9, (t.size or 1) * g / 2 * 0.38) * self.cam.zoom
    UI.textC(t.label, sx + r * 0.72, sy - r * 0.72 - 6, UI.f.small, { 0.17, 0.13, 0.09 })
  end
  if r >= 11 and t.name and t.name ~= "" then
    local f = UI.f.small
    local name = UI.fit(f, t.name, 110)
    local w = f:getWidth(name) + 6
    UI.rect({ 1, 0.98, 0.94 }, sx - w / 2, sy + r + 3, w, 15, 3, 0.85)
    UI.text(name, sx - w / 2 + 3, sy + r + 3, f, { 0.17, 0.13, 0.09 })
  end
  -- Zustände als Punkte unter der Figur
  local conds = t.conditions or {}
  if #conds > 0 then
    local n = math.min(#conds, 6)
    local x0 = sx - (n - 1) * 5
    for i = 1, n do
      setHex(conds[i].color or "#888888")
      love.graphics.circle("fill", x0 + (i - 1) * 10, sy - r - 6, 4)
    end
  end
  if t.condition and D.HEALTH_COLORS[t.condition] and t.condition ~= "tot" and r >= 8 then
    setHex(D.HEALTH_COLORS[t.condition])
    love.graphics.setLineWidth(3)
    love.graphics.arc("line", "open", sx, sy, r + 2, math.pi * 0.15, math.pi * 0.85)
  end
end

function MapTab:drawWorld()
  local sc = self:scene()
  local st = self.session.state
  local w, h = self:mapSize()
  local g = sc.grid or {}
  love.graphics.setColor(0.914, 0.882, 0.812)
  love.graphics.rectangle("fill", 0, 0, w, h)
  -- Hintergrund (gedreht wie im Browser)
  local file = Assets.fileFor(st, sc.background and sc.background.assetId, true)
  local img, status = Assets.get(file)
  if img then
    local rot = sc.rotation or 0
    local iw, ih = (rot % 180 ~= 0) and h or w, (rot % 180 ~= 0) and w or h
    local pos = ({ [0] = { 0, 0 }, [90] = { w, 0 }, [180] = { w, h }, [270] = { 0, h } })[rot] or { 0, 0 }
    love.graphics.setColor(1, 1, 1)
    love.graphics.draw(img, pos[1], pos[2], math.rad(rot), iw / img:getWidth(), ih / img:getHeight())
  elseif file then
    self.bgStatus = status
  end
  -- Raster
  if g.enabled and (g.size or 0) >= 10 then
    local c = UI.hex(g.color or "#000000")
    love.graphics.setColor(c[1], c[2], c[3], g.opacity or 0.35)
    love.graphics.setLineWidth(1 / self.cam.zoom)
    local ox = ((g.offsetX or 0) % g.size + g.size) % g.size
    local oy = ((g.offsetY or 0) % g.size + g.size) % g.size
    for x = ox, w, g.size do love.graphics.line(x, 0, x, h) end
    for y = oy, h, g.size do love.graphics.line(0, y, w, y) end
  end
  -- Nacht
  if sc.night then
    self:updateNight()
    if self.nightCanvas then
      love.graphics.setShader(shader())
      love.graphics.setColor(1, 1, 1)
      love.graphics.draw(self.nightCanvas, 0, 0, 0, 1 / self.nightS, 1 / self.nightS)
      love.graphics.setShader()
    end
  end
  -- Zeichnungen und Schablonen
  for _, d in ipairs(sc.drawings or {}) do
    if not (self.mode == "template" and self.editing and self.editing.id == d.id) then self:drawDrawing(d) end
  end
  -- Nebel
  self:updateFog()
  if self.fogCanvas then
    love.graphics.setColor(1, 1, 1)
    love.graphics.draw(self.fogCanvas, 0, 0, 0, 1 / self.fogS, 1 / self.fogS)
  end
  -- Figuren
  local gs = g.size or 70
  local curRef, curEntry = self:currentRefId()
  for _, t in ipairs(sc.tokens or {}) do self:drawToken(t, gs, curRef, curEntry) end
  -- Schablone in Vorschau
  if self.mode == "template" and self.tpl then
    love.graphics.push()
    love.graphics.translate(self.cursor.x, self.cursor.y)
    love.graphics.rotate(math.rad(self.tpl.rotation or 0))
    self:drawTemplateShape(self.tpl, 0.9)
    love.graphics.pop()
  end
end

function MapTab:drawStrip(x, y, w)
  local st = self.session.state
  local ini = st.initiative or {}
  local entries = ini.entries or {}
  UI.rect({ 0.06, 0.05, 0.07 }, x, y, w, STRIP_H, 0, 0.82)
  UI.text("Runde " .. tostring(ini.round or 1), x + 8, y + 6, UI.f.norm, UI.c.accent)
  local curName = ""
  for _, e in ipairs(entries) do if e.id == ini.currentId then curName = e.name or "" end end
  UI.text(UI.fit(UI.f.small, curName ~= "" and ("dran: " .. curName) or "", 100), x + 8, y + 26, UI.f.small, UI.c.dim)
  local px = x + 118
  local size = 34
  -- Bei vielen Einträgen ab dem aktuellen zeigen
  local start = 1
  local maxN = math.floor((w - 124) / (size + 6))
  for i, e in ipairs(entries) do if e.id == ini.currentId and i > maxN then start = i - maxN + 1 end end
  for i = start, #entries do
    local e = entries[i]
    if px + size > x + w - 4 then break end
    local cx, cy = px + size / 2, y + STRIP_H / 2
    local cur = e.id == ini.currentId
    local file = Assets.fileFor(st, e.portraitAssetId, false)
    local p = file and Assets.portrait(file)
    setHex(e.color or "#5a4a3a")
    love.graphics.circle("fill", cx, cy, size / 2, 32)
    if p then
      love.graphics.setColor(1, 1, 1, e.condition == "tot" and 0.4 or 1)
      love.graphics.draw(p, cx - size / 2, cy - size / 2, 0, size / p:getWidth(), size / p:getHeight())
    else
      UI.textC((e.name or "?"):sub(1, 2), cx, cy - 8, UI.f.norm, { 1, 1, 1 })
    end
    if cur then
      love.graphics.setColor(1, 0.8, 0.2)
      love.graphics.setLineWidth(3)
      love.graphics.circle("line", cx, cy, size / 2 + 2, 32)
    elseif e.condition and D.HEALTH_COLORS[e.condition] then
      setHex(D.HEALTH_COLORS[e.condition])
      love.graphics.setLineWidth(2)
      love.graphics.circle("line", cx, cy, size / 2 + 1, 32)
    end
    if e.badgeColor then
      setHex(e.badgeColor)
      love.graphics.circle("fill", cx + 12, cy - 12, 6)
    end
    if e.kind == "group" and e.count then
      UI.rect({ 0, 0, 0 }, cx + 4, cy + 6, 16, 13, 3, 0.8)
      UI.textC("×" .. e.count, cx + 12, cy + 5, UI.f.small, UI.c.text)
    end
    if e.value then
      local vt = tostring(e.value)
      local vw = UI.f.small:getWidth(vt) + 4
      UI.rect({ 0, 0, 0 }, cx - size / 2 - 2, cy + size / 2 - 12, vw, 13, 3, 0.75)
      UI.text(vt, cx - size / 2, cy + size / 2 - 13, UI.f.small, UI.c.text)
    end
    px = px + size + 6
  end
end

function MapTab:draw(x, y, w, h)
  local sc = self:scene()
  if not sc then
    UI.textC("Warte auf den Spielstand …", UI.W / 2, y + h / 2, UI.f.big, UI.c.dim)
    return
  end
  love.graphics.setScissor(x, y, w, h)
  love.graphics.push()
  love.graphics.translate(x + w / 2, y + h / 2)
  love.graphics.scale(self.cam.zoom)
  love.graphics.translate(-self.cam.x, -self.cam.y)
  self:drawWorld()
  love.graphics.pop()
  -- Texte über den Figuren
  local g = (sc.grid and sc.grid.size) or 70
  for _, t in ipairs(sc.tokens or {}) do
    local sx, sy = self:toScreen(t.x, t.y)
    if sx > x - 60 and sx < x + w + 60 and sy > y - 60 and sy < y + h + 60 then self:drawTokenOverlay(t, g, sx, sy) end
  end
  -- Messlinie
  local cx, cy = self:toScreen(self.cursor.x, self.cursor.y)
  if self.mode == "measure" or self.mode == "move" then
    local ax, ay = self.mode == "move" and self.moving.ox or self.measure.x, self.mode == "move" and self.moving.oy or self.measure.y
    local sx, sy = self:toScreen(ax, ay)
    love.graphics.setColor(1, 0.85, 0.3, 0.95)
    love.graphics.setLineWidth(3)
    love.graphics.line(sx, sy, cx, cy)
    love.graphics.circle("fill", sx, sy, 4)
    local ft, cells = self:distance(self.cursor.x - ax, self.cursor.y - ay)
    local label = ft .. " ft (" .. tostring(cells):gsub("%.0$", "") .. " " .. (cells == 1 and "Feld" or "Felder") .. ")"
    local lw = UI.f.norm:getWidth(label) + 12
    UI.rect({ 0.1, 0.08, 0.06 }, cx + 14, cy - 30, lw, 22, 5, 0.9)
    UI.text(label, cx + 20, cy - 27, UI.f.norm, UI.c.accent)
  end
  -- Cursor
  local pulse = 0.65 + 0.35 * math.sin(love.timer.getTime() * 6)
  local gz = g * self.cam.zoom / 2
  love.graphics.setLineWidth(2)
  love.graphics.setColor(1, 1, 1, pulse)
  local cs = math.max(10, gz)
  for _, s in ipairs({ { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } }) do
    local px, py = cx + s[1] * cs, cy + s[2] * cs
    love.graphics.line(px, py, px - s[1] * cs * 0.4, py)
    love.graphics.line(px, py, px, py - s[2] * cs * 0.4)
  end
  love.graphics.setColor(0, 0, 0, 0.6)
  love.graphics.circle("line", cx, cy, 3)
  -- Hinweis zur Figur unter dem Cursor
  if self.mode == "cursor" then
    local t = self:tokenAt(self.cursor.x, self.cursor.y)
    if t then
      local info = t.name or "Figur"
      if t.condition and t.condition ~= "" and t.kind == "npc" then info = info .. " · " .. t.condition end
      local iw = UI.f.norm:getWidth(info) + 14
      UI.rect({ 0.08, 0.07, 0.09 }, x + 6, y + h - 30, iw, 24, 5, 0.9)
      UI.text(info, x + 13, y + h - 27, UI.f.norm, UI.c.text)
    end
  elseif self.mode == "template" then
    local txt = ({ circle = "Kreis", cone = "Kegel", line = "Linie", square = "Würfel" })[self.tpl.shape] .. " " .. self.tpl.sizeFt .. " ft · " .. math.floor(self.tpl.rotation or 0) .. "°"
    UI.rect({ 0.08, 0.07, 0.09 }, x + 6, y + h - 30, UI.f.norm:getWidth(txt) + 14, 24, 5, 0.9)
    UI.text(txt, x + 13, y + h - 27, UI.f.norm, UI.c.accent)
  end
  if self.bgStatus == "unsupported" then
    UI.text("Kartenbild im WebP/GIF-Format kann hier nicht angezeigt werden", x + 8, y + h - 52, UI.f.small, UI.c.warn)
  end
  if self.showStrip then self:drawStrip(x, y, w) end
  love.graphics.setScissor()
end

-- ------------------------------------------------------------------ Bedienung

function MapTab:help()
  if self.mode == "move" then return { { "Kreuz", "Bewegen" }, { "A", "Absetzen" }, { "B", "Abbrechen" }, { "L2/R2", "Zoom" } } end
  if self.mode == "measure" then return { { "Kreuz", "Messen" }, { "A", "Neuer Startpunkt" }, { "B", "Fertig" } } end
  if self.mode == "template" then return { { "Kreuz", "Verschieben" }, { "L1/R1", "Drehen" }, { "X/Y", "Größe" }, { "A", "Legen" }, { "B", "Abbrechen" } } end
  local t = self:tokenAt(self.cursor.x, self.cursor.y)
  local items = {}
  if t and t.ownerSeat == self.session.seat then items[#items + 1] = { "A", "Figur nehmen" }
  elseif t then items[#items + 1] = { "A", "Info" }
  else
    local d = self:templateAt(self.cursor.x, self.cursor.y)
    if d and d.ownerSeat == self.session.seat then items[#items + 1] = { "A", "Schablone" } end
  end
  items[#items + 1] = { "X", "Meine Figur" }
  items[#items + 1] = { "Y", "Messen" }
  items[#items + 1] = { "Sel", "Schablone" }
  items[#items + 1] = { "L2/R2", "Zoom" }
  items[#items + 1] = { "B", "Ganze Karte" }
  return items
end

function MapTab:wantsShoulders() return self.mode == "template" end

function MapTab:zoomBy(f)
  self.cam.zoom = math.max(0.08, math.min(4, self.cam.zoom * f))
  self:follow(self.cursor.x, self.cursor.y)
end

function MapTab:moveCursor(dx, dy)
  local g = self:grid().size or 70
  local w, h = self:mapSize()
  local nx = math.max(0, math.min(w, self.cursor.x + dx * g))
  local ny = math.max(0, math.min(h, self.cursor.y + dy * g))
  if self.mode == "move" then
    local t = self:findToken(self.moving.id)
    if t then
      t.x, t.y = nx, ny
      self.moving.dirty = true
    end
  end
  self.cursor.x, self.cursor.y = nx, ny
  self:follow(nx, ny)
end

function MapTab:cancelMode()
  if self.mode == "move" then
    local t = self:findToken(self.moving.id)
    if t then
      t.x, t.y = self.moving.ox, self.moving.oy
      self:sendMove(t, true)
    end
    self.session.dragId = nil
  end
  self.mode = "cursor"
  self.tpl, self.editing = nil, nil
end

function MapTab:sendMove(t, final)
  local sc = self:scene()
  self.session:act({ type = "token.move", sceneId = sc.id, id = t.id, x = t.x, y = t.y, final = final or false })
end

function MapTab:startTemplate(existing)
  if existing then
    self.editing = existing
    self.tpl = { shape = existing.shape, sizeFt = existing.sizeFt, rotation = existing.rotation or 0, fill = existing.fill, stroke = existing.stroke }
    self.cursor.x, self.cursor.y = existing.x, existing.y
    self.mode = "template"
    return
  end
  local shapes = { { label = "Kreis / Kugel", sub = "Radius", shape = "circle" }, { label = "Kegel", sub = "Länge", shape = "cone" },
    { label = "Linie", sub = "Länge, 5 ft breit", shape = "line" }, { label = "Würfel", sub = "Kantenlänge", shape = "square" } }
  self.game.app:menu("Zauberschablone", shapes, function(o)
    if not o then return end
    local sizes = {}
    for _, ft in ipairs({ 5, 10, 15, 20, 30, 40, 60, 90, 120 }) do sizes[#sizes + 1] = { label = ft .. " ft", ft = ft } end
    self.game.app:menu("Größe (" .. o.sub .. ")", sizes, function(s)
      if not s then return end
      self.editing = nil
      self.tpl = { shape = o.shape, sizeFt = s.ft, rotation = 0, fill = "#3c7dd9", stroke = "#1f4f99" }
      self.mode = "template"
    end, { selected = 4 })
  end)
end

function MapTab:placeTemplate()
  local sc = self:scene()
  local tpl = self.tpl
  if self.editing then
    self.editing.x, self.editing.y, self.editing.rotation = self.cursor.x, self.cursor.y, tpl.rotation
    self.editing.sizeFt = tpl.sizeFt
    self.session:act({ type = "drawing.update", sceneId = sc.id, id = self.editing.id,
      patch = { x = self.cursor.x, y = self.cursor.y, rotation = tpl.rotation, sizeFt = tpl.sizeFt } })
  else
    self.session:act({ type = "drawing.create", sceneId = sc.id, drawing = { type = "template", shape = tpl.shape, sizeFt = tpl.sizeFt,
      x = self.cursor.x, y = self.cursor.y, rotation = tpl.rotation, fill = tpl.fill, stroke = tpl.stroke } })
  end
  self.mode = "cursor"
  self.tpl, self.editing = nil, nil
end

function MapTab:tokenInfo(t)
  local lines = {}
  if t.kind == "npc" and t.condition then lines[#lines + 1] = "Zustand: " .. t.condition end
  if t.ownerSeat then lines[#lines + 1] = "Spielerfigur (Platz " .. t.ownerSeat .. ")" end
  local conds = {}
  for _, c in ipairs(t.conditions or {}) do conds[#conds + 1] = c.label end
  if #conds > 0 then lines[#lines + 1] = "Effekte: " .. table.concat(conds, ", ") end
  if #lines == 0 then lines[1] = "Keine weiteren Angaben." end
  self.game.app:message(t.name ~= "" and t.name or "Figur", table.concat(lines, "\n"))
end

function MapTab:handle(btn, isRepeat)
  local sc = self:scene()
  if not sc then return false end
  local dirs = { up = { 0, -1 }, down = { 0, 1 }, left = { -1, 0 }, right = { 1, 0 } }
  if dirs[btn] then
    self:moveCursor(dirs[btn][1], dirs[btn][2])
    return true
  end
  if btn == "l2" then self:zoomBy(1 / 1.25) return true end
  if btn == "r2" then self:zoomBy(1.25) return true end
  if isRepeat then return false end

  if self.mode == "move" then
    if btn == "a" then
      local t = self:findToken(self.moving.id)
      if t then
        t.x, t.y = self:snap(t.x, t.y, t.size)
        self.cursor.x, self.cursor.y = t.x, t.y
        self:sendMove(t, true)
      end
      self.session.dragId = nil
      self.mode = "cursor"
    elseif btn == "b" then
      self:cancelMode()
      local t = self:findToken(self.moving.id)
      if t then self.cursor.x, self.cursor.y = t.x, t.y end
    end
    return true
  end

  if self.mode == "measure" then
    if btn == "a" then self.measure = { x = self.cursor.x, y = self.cursor.y }
    elseif btn == "b" or btn == "y" then self.mode = "cursor" end
    return true
  end

  if self.mode == "template" then
    if btn == "l1" then self.tpl.rotation = ((self.tpl.rotation or 0) - 15) % 360
    elseif btn == "r1" then self.tpl.rotation = ((self.tpl.rotation or 0) + 15) % 360
    elseif btn == "y" then self.tpl.sizeFt = math.min(500, self.tpl.sizeFt + 5)
    elseif btn == "x" then self.tpl.sizeFt = math.max(5, self.tpl.sizeFt - 5)
    elseif btn == "a" then self:placeTemplate()
    elseif btn == "b" then self:cancelMode() end
    return true
  end

  -- Normaler Cursor
  if btn == "a" then
    local t = self:tokenAt(self.cursor.x, self.cursor.y)
    if t and t.ownerSeat == self.session.seat then
      self.moving = { id = t.id, ox = t.x, oy = t.y }
      self.session.dragId = t.id
      self.cursor.x, self.cursor.y = t.x, t.y
      self.mode = "move"
    elseif t then
      self:tokenInfo(t)
    else
      local d = self:templateAt(self.cursor.x, self.cursor.y)
      if d and d.ownerSeat == self.session.seat then
        self.game.app:menu("Zauberschablone", { { label = "Verschieben / drehen" }, { label = "Entfernen" } }, function(_, i)
          if i == 1 then self:startTemplate(d)
          elseif i == 2 then self.session:act({ type = "drawing.delete", sceneId = sc.id, id = d.id }) end
        end)
      end
    end
    return true
  elseif btn == "x" then
    local own = self:ownTokens()
    if #own == 0 then UI.toast("Du hast keine Figur in dieser Szene") return true end
    self.ownIdx = ((self.ownIdx or 0) % #own) + 1
    local t = own[self.ownIdx]
    self.cursor.x, self.cursor.y = t.x, t.y
    if self.cam.zoom < 0.5 then self.cam.zoom = 0.7 end
    self.cam.x, self.cam.y = t.x, t.y
    return true
  elseif btn == "y" then
    self.mode = "measure"
    self.measure = { x = self.cursor.x, y = self.cursor.y }
    return true
  elseif btn == "select" then
    self:startTemplate()
    return true
  elseif btn == "b" then
    self:fit()
    return true
  end
  return false
end

function MapTab:update(dt)
  if self.mode == "move" and self.moving.dirty then
    self.sendTimer = self.sendTimer - dt
    if self.sendTimer <= 0 then
      local t = self:findToken(self.moving.id)
      if t then self:sendMove(t, false) end
      self.moving.dirty = false
      self.sendTimer = 0.15
    end
  end
end

return MapTab
