-- Reiter „Welt“: Weltkarte mit Pins. Eigene Pins setzen, umbenennen, verschieben, löschen.
local UI = require("ui")
local Assets = require("assets")

local World = { title = "Welt" }
World.__index = World

function World.new(game)
  return setmetatable({ game = game, session = game.session, cx = 0.5, cy = 0.5, zoom = 1, panX = 0.5, panY = 0.5 }, World)
end

function World:refresh() end

function World:pins() return (self.session.state and self.session.state.world and self.session.state.world.pins) or {} end

function World:layout(x, y, w, h)
  local st = self.session.state
  local file, a = Assets.fileFor(st, st and st.world and st.world.assetId, true)
  local iw, ih = (a and a.width or 1600), (a and a.height or 1100)
  local s = math.min(w / iw, h / ih) * self.zoom
  local dw, dh = iw * s, ih * s
  -- Ausschnitt so verschieben, dass der Cursor sichtbar bleibt
  local ox = x + w / 2 - self.panX * dw
  local oy = y + h / 2 - self.panY * dh
  return file, ox, oy, dw, dh
end

function World:pinAt()
  local best, bestD
  for _, p in ipairs(self:pins()) do
    local d = math.sqrt((p.x - self.cx) ^ 2 + (p.y - self.cy) ^ 2)
    if d < 0.03 / self.zoom and (not bestD or d < bestD) then best, bestD = p, d end
  end
  return best
end

function World:handle(btn, isRepeat)
  local step = 0.02 / self.zoom
  if self.moving then step = 0.01 / self.zoom end
  local dirs = { up = { 0, -1 }, down = { 0, 1 }, left = { -1, 0 }, right = { 1, 0 } }
  if dirs[btn] then
    self.cx = math.max(0, math.min(1, self.cx + dirs[btn][1] * step))
    self.cy = math.max(0, math.min(1, self.cy + dirs[btn][2] * step))
    if self.moving then self.moving.x, self.moving.y = self.cx, self.cy end
    return
  end
  if btn == "r2" then self.zoom = math.min(6, self.zoom * 1.3) return end
  if btn == "l2" then self.zoom = math.max(1, self.zoom / 1.3) return end
  if isRepeat then return end
  local app = self.game.app
  if self.moving then
    if btn == "a" then
      self.session:act({ type = "world.pin.update", id = self.moving.id, patch = { x = self.cx, y = self.cy } })
      self.moving = nil
    elseif btn == "b" then
      self.moving.x, self.moving.y = self.moving.ox, self.moving.oy
      self.moving = nil
    end
    return
  end
  if btn == "a" then
    local p = self:pinAt()
    if p and p.by == self.session.seat then
      app:menu(p.name, { { label = "Umbenennen" }, { label = "Verschieben" }, { label = "Löschen" } }, function(_, i)
        if i == 1 then
          app:keyboard({ title = "Name des Ortes", text = p.name, maxLen = 80 }, function(t)
            if t and t ~= "" then p.name = t self.session:act({ type = "world.pin.update", id = p.id, patch = { name = t } }) end
          end)
        elseif i == 2 then
          self.moving = p
          p.ox, p.oy = p.x, p.y
        elseif i == 3 then
          self.session:act({ type = "world.pin.delete", id = p.id })
        end
      end)
    elseif p then
      app:message(p.name, "Gesetzt von " .. (p.by == "dm" and "DM" or self.session:seatName(p.by)) .. ".")
    else
      app:keyboard({ title = "Neuer Ort auf der Weltkarte", maxLen = 80, placeholder = "Name des Ortes" }, function(t)
        if t and t ~= "" then self.session:act({ type = "world.pin.add", x = self.cx, y = self.cy, name = t }) end
      end)
    end
  elseif btn == "x" then
    local pins = self:pins()
    if #pins > 0 then
      self.pinIdx = ((self.pinIdx or 0) % #pins) + 1
      self.cx, self.cy = pins[self.pinIdx].x, pins[self.pinIdx].y
    end
  elseif btn == "b" then
    self.zoom = 1
  end
end

function World:help()
  if self.moving then return { { "Kreuz", "Verschieben" }, { "A", "Ablegen" }, { "B", "Abbrechen" } } end
  local p = self:pinAt()
  return { { "A", p and (p.by == self.session.seat and "Pin bearbeiten" or "Info") or "Pin setzen" }, { "X", "Nächster Ort" }, { "L2/R2", "Zoom" }, { "B", "Ganze Karte" } }
end

function World:draw(x, y, w, h)
  local st = self.session.state
  if not st or not st.world or not st.world.assetId then
    UI.textC("Der DM hat noch keine Weltkarte festgelegt.", x + w / 2, y + h / 2 - 10, UI.f.norm, UI.c.dim)
    return
  end
  -- Ausschnitt folgt dem Cursor
  if self.zoom <= 1 then self.panX, self.panY = 0.5, 0.5
  else
    local half = 0.5 / self.zoom
    self.panX = math.max(half, math.min(1 - half, self.cx))
    self.panY = math.max(half, math.min(1 - half, self.cy))
  end
  local file, ox, oy, dw, dh = self:layout(x, y, w, h)
  love.graphics.setScissor(x, y, w, h)
  local img, status = Assets.get(file)
  if img then
    love.graphics.setColor(1, 1, 1)
    love.graphics.draw(img, ox, oy, 0, dw / img:getWidth(), dh / img:getHeight())
  else
    UI.rect(UI.c.panel2, ox, oy, dw, dh)
    UI.textC(status == "unsupported" and "Bildformat (WebP/GIF) hier nicht darstellbar" or "Lade Weltkarte …", x + w / 2, y + h / 2, UI.f.norm, UI.c.dim)
  end
  for _, p in ipairs(self:pins()) do
    local px, py = ox + p.x * dw, oy + p.y * dh
    local own = p.by == self.session.seat
    local col = p.by == "dm" and UI.c.bad or own and UI.c.blue or UI.c.warn
    UI.color({ 0, 0, 0 }, 0.5)
    love.graphics.circle("fill", px + 1, py + 1, 7)
    UI.color(col)
    love.graphics.circle("fill", px, py, 7)
    love.graphics.setColor(1, 1, 1)
    love.graphics.setLineWidth(2)
    love.graphics.circle("line", px, py, 7)
    local tw = UI.f.small:getWidth(p.name) + 8
    UI.rect({ 0, 0, 0 }, px - tw / 2, py + 9, tw, 15, 3, 0.65)
    UI.textC(p.name, px, py + 9, UI.f.small, { 1, 1, 1 })
  end
  -- Cursor
  local cx, cy = ox + self.cx * dw, oy + self.cy * dh
  love.graphics.setColor(1, 1, 1, 0.6 + 0.4 * math.sin(love.timer.getTime() * 6))
  love.graphics.setLineWidth(2)
  love.graphics.circle("line", cx, cy, 12)
  love.graphics.line(cx - 18, cy, cx - 8, cy)
  love.graphics.line(cx + 8, cy, cx + 18, cy)
  love.graphics.line(cx, cy - 18, cx, cy - 8)
  love.graphics.line(cx, cy + 8, cx, cy + 18)
  love.graphics.setScissor()
  local p = self:pinAt()
  if p then
    local txt = p.name .. " · von " .. (p.by == "dm" and "DM" or self.session:seatName(p.by))
    UI.rect({ 0.08, 0.07, 0.09 }, x + 6, y + h - 30, UI.f.norm:getWidth(txt) + 14, 24, 5, 0.9)
    UI.text(txt, x + 13, y + h - 27, UI.f.norm, UI.c.text)
  end
end

return World
