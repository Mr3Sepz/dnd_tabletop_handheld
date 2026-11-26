-- Gemeinsame Oberfläche: Farben, Schriften, Listen, Auswahlmenüs, Hinweise.
local Input = require("input")

local UI = { W = 640, H = 480 }

UI.c = {
  bg = { 0.09, 0.08, 0.10 }, panel = { 0.15, 0.13, 0.15 }, panel2 = { 0.20, 0.17, 0.18 },
  line = { 0.32, 0.27, 0.25 }, text = { 0.93, 0.89, 0.82 }, dim = { 0.62, 0.58, 0.53 },
  accent = { 0.86, 0.62, 0.30 }, accent2 = { 0.55, 0.18, 0.12 }, sel = { 0.45, 0.24, 0.13 },
  good = { 0.36, 0.70, 0.40 }, bad = { 0.86, 0.33, 0.27 }, warn = { 0.92, 0.72, 0.25 }, blue = { 0.35, 0.55, 0.90 },
}

function UI.init()
  -- DejaVu Sans Condensed: schmal, gut lesbar, mit Pfeilen und Symbolen (●○✓▶)
  local R, B = "fonts/DejaVuSansCondensed.ttf", "fonts/DejaVuSansCondensed-Bold.ttf"
  UI.f = {
    small = love.graphics.newFont(R, 12),
    norm = love.graphics.newFont(R, 15),
    big = love.graphics.newFont(B, 18),
    huge = love.graphics.newFont(B, 28),
  }
  love.graphics.setFont(UI.f.norm)
end

function UI.hex(h, a)
  if type(h) ~= "string" then return { 0.5, 0.5, 0.5, a or 1 } end
  local r, g, b = h:match("#?(%x%x)(%x%x)(%x%x)")
  if not r then return { 0.5, 0.5, 0.5, a or 1 } end
  return { tonumber(r, 16) / 255, tonumber(g, 16) / 255, tonumber(b, 16) / 255, a or 1 }
end

function UI.color(c, a)
  love.graphics.setColor(c[1], c[2], c[3], a or c[4] or 1)
end

function UI.rect(c, x, y, w, h, r, a)
  UI.color(c, a)
  love.graphics.rectangle("fill", x, y, w, h, r or 0, r or 0)
end

--- Text auf Breite kürzen (mit …)
function UI.fit(font, text, w)
  text = tostring(text or "")
  if font:getWidth(text) <= w then return text end
  local ell = "…"
  local s = text
  while #s > 0 and font:getWidth(s .. ell) > w do
    -- ein UTF-8-Zeichen entfernen
    local off = utf8.offset(s, -1)
    s = s:sub(1, (off or #s) - 1)
  end
  return s .. ell
end

function UI.text(text, x, y, font, c, a)
  love.graphics.setFont(font or UI.f.norm)
  UI.color(c or UI.c.text, a)
  love.graphics.print(text, math.floor(x), math.floor(y))
end

function UI.textR(text, xRight, y, font, c)
  font = font or UI.f.norm
  UI.text(text, xRight - font:getWidth(text), y, font, c)
end

function UI.textC(text, cx, y, font, c)
  font = font or UI.f.norm
  UI.text(text, cx - font:getWidth(text) / 2, y, font, c)
end

--- Hilfezeile unten: Liste von { "A", "Würfeln" }
function UI.helpBar(items)
  local y = UI.H - 22
  UI.rect({ 0.05, 0.045, 0.06 }, 0, y, UI.W, 22)
  local x = 8
  love.graphics.setFont(UI.f.small)
  for _, it in ipairs(items or {}) do
    local key, label = it[1], it[2]
    local kw = UI.f.small:getWidth(key) + 10
    UI.rect(UI.c.line, x, y + 4, kw, 15, 4)
    UI.text(key, x + 5, y + 5, UI.f.small, UI.c.text)
    x = x + kw + 4
    UI.text(label, x, y + 5, UI.f.small, UI.c.dim)
    x = x + UI.f.small:getWidth(label) + 12
    if x > UI.W - 40 then break end
  end
end

--- Zeilenumbruch: gibt Liste von Zeilen zurück
function UI.wrap(font, text, w)
  local _, lines = font:getWrap(tostring(text or ""), w)
  return lines
end

-- ===================================================================== Liste

local List = {}
List.__index = List
UI.List = List

--- items: { label, value?, sub?, header?, color?, on = { a=, x=, y=, left=, right= }, help = { {"A","…"} } }
function List.new(opts)
  local self = setmetatable({}, List)
  self.items = {}
  self.sel = 1
  self.scroll = 0
  self.rowH = (opts and opts.rowH) or 28
  self.emptyText = (opts and opts.empty) or "Nichts vorhanden"
  return self
end

function List:selectable(i)
  local it = self.items[i]
  return it and not it.header and not it.disabled
end

function List:setItems(items, keepKey)
  local oldKey = self.items[self.sel] and self.items[self.sel].key
  self.items = items
  if keepKey ~= false and oldKey then
    for i, it in ipairs(items) do
      if it.key == oldKey then self.sel = i break end
    end
  end
  if self.sel > #items then self.sel = #items end
  if self.sel < 1 then self.sel = 1 end
  if not self:selectable(self.sel) then self:move(1, true) end
end

function List:current() return self.items[self.sel] end

function List:move(dir, quiet)
  local n = #self.items
  if n == 0 then return end
  if quiet then
    -- erste wählbare Zeile ab der aktuellen suchen (erst in Richtung dir, dann zurück)
    for _, d in ipairs({ dir, -dir }) do
      local i = self.sel
      while i >= 1 and i <= n do
        if self:selectable(i) then self.sel = i return end
        i = i + d
      end
    end
    return
  end
  local i = self.sel
  for _ = 1, n do
    i = i + dir
    if i < 1 then i = n elseif i > n then i = 1 end
    if self:selectable(i) then self.sel = i return end
  end
end

function List:handle(btn)
  if btn == "up" then self:move(-1) return true end
  if btn == "down" then self:move(1) return true end
  local it = self:current()
  if it and it.on and it.on[btn] then
    it.on[btn](it)
    return true
  end
  return false
end

function List:help()
  local it = self:current()
  return it and it.help or nil
end

function List:draw(x, y, w, h)
  local rh = self.rowH
  local visible = math.max(1, math.floor(h / rh))
  if self.sel - 1 < self.scroll then self.scroll = self.sel - 1 end
  if self.sel > self.scroll + visible then self.scroll = self.sel - visible end
  -- Überschrift über der Auswahl mit anzeigen
  if self.scroll > 0 and self.items[self.scroll] and self.items[self.scroll].header and self.sel == self.scroll + 1 then self.scroll = self.scroll - 1 end
  self.scroll = math.max(0, math.min(self.scroll, math.max(0, #self.items - visible)))
  if #self.items == 0 then
    UI.textC(self.emptyText, x + w / 2, y + 20, UI.f.norm, UI.c.dim)
    return
  end
  love.graphics.setScissor(x, y, w, h)
  for row = 0, visible do
    local i = self.scroll + row + 1
    local it = self.items[i]
    if not it then break end
    local ry = y + row * rh
    if it.header then
      UI.text(it.label, x + 6, ry + rh - 19, UI.f.small, UI.c.accent)
      UI.color(UI.c.line)
      love.graphics.line(x + 6, ry + rh - 3, x + w - 6, ry + rh - 3)
    else
      local selected = i == self.sel
      if selected then UI.rect(UI.c.sel, x + 2, ry + 1, w - 4, rh - 2, 5) end
      local lx = x + 10
      if it.color then
        UI.color(it.color)
        love.graphics.circle("fill", lx + 5, ry + rh / 2, 5)
        lx = lx + 16
      end
      if it.draw then
        it.draw(it, lx, ry, w - (lx - x) - 8, rh, selected)
      else
        local value = it.value
        if type(value) == "function" then value = value(it) end
        value = value and tostring(value) or nil
        local vw = value and UI.f.norm:getWidth(value) or 0
        local labelW = w - (lx - x) - vw - 24
        UI.text(UI.fit(UI.f.norm, it.label, labelW), lx, ry + (it.sub and 1 or (rh - 17) / 2), UI.f.norm, it.dim and UI.c.dim or UI.c.text)
        if it.sub then UI.text(UI.fit(UI.f.small, it.sub, labelW), lx, ry + 19, UI.f.small, UI.c.dim) end
        if value then
          if selected and it.on and (it.on.left or it.on.right) then
            UI.text("‹", x + w - vw - 26, ry + (rh - 17) / 2, UI.f.norm, UI.c.accent)
            UI.text("›", x + w - 14, ry + (rh - 17) / 2, UI.f.norm, UI.c.accent)
          end
          UI.textR(value, x + w - 18, ry + (rh - 17) / 2, UI.f.norm, it.valueColor or UI.c.accent)
        end
      end
    end
  end
  love.graphics.setScissor()
  -- Bildlaufleiste
  if #self.items > visible then
    local frac = visible / #self.items
    local bh = math.max(16, h * frac)
    local by = y + (h - bh) * (self.scroll / math.max(1, #self.items - visible))
    UI.rect(UI.c.line, x + w - 4, by, 3, bh, 1)
  end
end

-- ===================================================================== Auswahlmenü (modal)

local Menu = {}
Menu.__index = Menu
UI.Menu = Menu

--- options: { { label, sub?, value?, color? } }, cb(option|nil, index)
function Menu.new(title, options, cb, opts)
  local self = setmetatable({ title = title, cb = cb, opts = opts or {} }, Menu)
  self.list = List.new({ rowH = 30 })
  local items = {}
  for i, o in ipairs(options) do
    items[i] = { label = o.label, sub = o.sub, value = o.value, color = o.color, header = o.header, key = i, option = o }
  end
  self.list:setItems(items)
  if self.opts.selected then self.list.sel = self.opts.selected end
  return self
end

function Menu:handle(btn, app)
  if btn == "b" or btn == "select" then
    app:pop(self)
    if self.cb then self.cb(nil) end
  elseif btn == "a" then
    local it = self.list:current()
    if it then
      if not self.opts.keepOpen then app:pop(self) end
      if self.cb then self.cb(it.option, it.key) end
    end
  else
    self.list:handle(btn)
  end
end

function Menu:draw()
  local n = math.min(#self.list.items, 11)
  local w = self.opts.width or 400
  local h = n * 30 + 50
  local x, y = (UI.W - w) / 2, math.max(20, (UI.H - h) / 2 - 10)
  UI.rect({ 0, 0, 0 }, 0, 0, UI.W, UI.H, 0, 0.55)
  UI.rect(UI.c.panel, x, y, w, h, 8)
  UI.color(UI.c.accent)
  love.graphics.rectangle("line", x + 0.5, y + 0.5, w - 1, h - 1, 8, 8)
  UI.text(UI.fit(UI.f.big, self.title, w - 20), x + 12, y + 8, UI.f.big, UI.c.accent)
  self.list:draw(x + 6, y + 40, w - 12, h - 46)
  UI.helpBar({ { "A", "Wählen" }, { "B", "Zurück" } })
end

-- ===================================================================== Meldung (modal)

local Message = {}
Message.__index = Message
UI.Message = Message

function Message.new(title, text, cb, buttons)
  return setmetatable({ title = title, text = text, cb = cb, buttons = buttons }, Message)
end

function Message:handle(btn, app)
  if btn == "a" or btn == "b" or btn == "start" then
    app:pop(self)
    if self.cb then self.cb(btn == "a" or btn == "start") end
  end
end

function Message:draw()
  if self.text == nil then self.text = "" end
  local w = 460
  local lines = UI.wrap(UI.f.norm, self.text, w - 30)
  local h = 70 + #lines * 19 + 10
  local x, y = (UI.W - w) / 2, (UI.H - h) / 2
  UI.rect({ 0, 0, 0 }, 0, 0, UI.W, UI.H, 0, 0.6)
  UI.rect(UI.c.panel, x, y, w, h, 8)
  UI.color(UI.c.accent)
  love.graphics.rectangle("line", x + 0.5, y + 0.5, w - 1, h - 1, 8, 8)
  UI.text(self.title, x + 15, y + 10, UI.f.big, UI.c.accent)
  for i, l in ipairs(lines) do UI.text(l, x + 15, y + 40 + (i - 1) * 19, UI.f.norm, UI.c.text) end
  UI.helpBar(self.buttons or { { "A", "OK" } })
end

-- ===================================================================== Hinweise (Toasts)

UI.toasts = {}

function UI.toast(text, kind, dur)
  table.insert(UI.toasts, { text = text, kind = kind or "info", t = dur or 3.2 })
  while #UI.toasts > 4 do table.remove(UI.toasts, 1) end
end

function UI.updateToasts(dt)
  for i = #UI.toasts, 1, -1 do
    local t = UI.toasts[i]
    t.t = t.t - dt
    if t.t <= 0 then table.remove(UI.toasts, i) end
  end
end

function UI.drawToasts()
  local y = 56
  for _, t in ipairs(UI.toasts) do
    local font = t.kind == "dice" and UI.f.big or UI.f.norm
    local lines = UI.wrap(font, t.text, 520)
    local h = #lines * font:getHeight() + 12
    local w = 0
    for _, l in ipairs(lines) do w = math.max(w, font:getWidth(l)) end
    w = w + 24
    local x = (UI.W - w) / 2
    local a = math.min(1, t.t * 3)
    local bg = t.kind == "error" and { 0.45, 0.12, 0.10 } or t.kind == "dice" and { 0.22, 0.14, 0.08 } or t.kind == "chat" and { 0.12, 0.18, 0.28 } or UI.c.panel2
    UI.rect(bg, x, y, w, h, 7, 0.95 * a)
    UI.color(t.kind == "dice" and UI.c.accent or UI.c.line, a)
    love.graphics.rectangle("line", x + 0.5, y + 0.5, w - 1, h - 1, 7, 7)
    for i, l in ipairs(lines) do UI.text(l, x + 12, y + 6 + (i - 1) * font:getHeight(), font, UI.c.text, a) end
    y = y + h + 6
  end
end

return UI
