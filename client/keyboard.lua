-- Bildschirmtastatur (modal): Steuerkreuz wählt, A tippt, B löscht, Y = Leerzeichen,
-- X = Groß/Klein, Start = Fertig, Select = Abbrechen. Am PC kann man direkt tippen.
local UI = require("ui")
local Input = require("input")

local Keyboard = {}
Keyboard.__index = Keyboard

local PAGES = {
  {
    { "1", "2", "3", "4", "5", "6", "7", "8", "9", "0", "ß" },
    { "q", "w", "e", "r", "t", "z", "u", "i", "o", "p", "ü" },
    { "a", "s", "d", "f", "g", "h", "j", "k", "l", "ö", "ä" },
    { "y", "x", "c", "v", "b", "n", "m", ",", ".", "-", "?" },
  },
  {
    { "!", "\"", "§", "$", "%", "&", "/", "(", ")", "=", "'" },
    { "+", "*", "#", "@", "<", ">", "[", "]", "{", "}", "\\" },
    { ":", ";", "_", "~", "^", "|", "°", "€", "½", "→", "…" },
    { "1", "2", "3", "4", "5", "6", "7", "8", "9", "0", "." },
  },
}
local SPECIAL = { "Groß", "Sym", "Leer", "Löschen", "Zeile", "Fertig" }

--- opts: { title, text, maxLen, multiline, numeric, hint }
function Keyboard.new(opts, cb)
  local self = setmetatable({}, Keyboard)
  self.opts = opts or {}
  self.text = opts.text or ""
  self.cb = cb
  self.page = 1
  self.shift = false
  self.row, self.col = 2, 1
  if opts.numeric then self.page = 2 self.row = 4 end
  return self
end

function Keyboard:enter(app)
  Input.textMode = true
  love.keyboard.setTextInput(true)
end

function Keyboard:leave()
  Input.textMode = false
  love.keyboard.setTextInput(false)
end

function Keyboard:rows() return PAGES[self.page] end

function Keyboard:insert(s)
  local max = self.opts.maxLen or 2000
  if utf8.len(self.text) + utf8.len(s) > max then return end
  self.text = self.text .. s
end

function Keyboard:backspace()
  local off = utf8.offset(self.text, -1)
  if off then self.text = self.text:sub(1, off - 1) end
end

function Keyboard:finish(app, ok)
  app:pop(self)
  if self.cb then self.cb(ok and self.text or nil) end
end

function Keyboard:press(app)
  if self.row == 5 then
    local k = SPECIAL[self.col]
    if k == "Groß" then self.shift = not self.shift
    elseif k == "Sym" then self.page = self.page == 1 and 2 or 1
    elseif k == "Leer" then self:insert(" ")
    elseif k == "Löschen" then self:backspace()
    elseif k == "Zeile" then if self.opts.multiline then self:insert("\n") end
    elseif k == "Fertig" then self:finish(app, true) end
    return
  end
  local ch = self:rows()[self.row][self.col]
  if self.shift then
    local up = { ["ü"] = "Ü", ["ö"] = "Ö", ["ä"] = "Ä", ["ß"] = "ß" }
    ch = up[ch] or ch:upper()
    self.shift = false
  end
  self:insert(ch)
end

function Keyboard:handle(btn, app)
  local cols = self.row == 5 and #SPECIAL or 11
  if btn == "up" then
    self.row = self.row == 1 and 5 or self.row - 1
    if self.row == 5 then self.col = math.min(#SPECIAL, math.ceil(self.col / 2)) end
  elseif btn == "down" then
    local was = self.row
    self.row = self.row == 5 and 1 or self.row + 1
    if was == 5 then self.col = math.min(11, self.col * 2 - 1) end
    if self.row == 5 then self.col = math.min(#SPECIAL, math.ceil(self.col / 2)) end
  elseif btn == "left" then self.col = self.col == 1 and cols or self.col - 1
  elseif btn == "right" then self.col = self.col == cols and 1 or self.col + 1
  elseif btn == "a" then self:press(app)
  elseif btn == "b" or btn == "backspace" then self:backspace()
  elseif btn == "y" then self:insert(" ")
  elseif btn == "x" then self.shift = not self.shift
  elseif btn == "l1" or btn == "r1" then self.page = self.page == 1 and 2 or 1
  elseif btn == "start" then self:finish(app, true)
  elseif btn == "select" then self:finish(app, false)
  end
end

function Keyboard:textinput(t, app)
  if t == "\n" then return end
  self:insert(t)
end

function Keyboard:draw()
  UI.rect(UI.c.bg, 0, 0, UI.W, UI.H, 0, 0.97)
  local x0, y0 = 20, 18
  UI.text(self.opts.title or "Eingabe", x0, y0, UI.f.big, UI.c.accent)
  if self.opts.hint then UI.textR(self.opts.hint, UI.W - 20, y0 + 4, UI.f.small, UI.c.dim) end
  -- Textfeld
  local fh = self.opts.multiline and 150 or 40
  UI.rect(UI.c.panel2, x0, y0 + 30, UI.W - 40, fh, 6)
  local font = UI.f.norm
  local shown = self.text
  local lines = UI.wrap(font, shown == "" and " " or shown, UI.W - 64)
  if shown:sub(-1) == "\n" then lines[#lines + 1] = "" end
  local maxLines = math.floor((fh - 12) / 19)
  local first = math.max(1, #lines - maxLines + 1)
  for i = first, #lines do
    UI.text(lines[i], x0 + 12, y0 + 38 + (i - first) * 19, font, UI.c.text)
  end
  -- Cursor
  if love.timer.getTime() % 1 < 0.6 then
    local last = lines[#lines] or ""
    local cx = x0 + 12 + font:getWidth(self.text == "" and "" or last)
    UI.rect(UI.c.accent, cx + 1, y0 + 38 + (#lines - first) * 19, 2, 17)
  end
  if self.text == "" and self.opts.placeholder then UI.text(self.opts.placeholder, x0 + 14, y0 + 38, font, UI.c.dim) end

  -- Tasten
  local ky = y0 + 30 + fh + 14
  local kw, kh, gap = 50, 38, 4
  local rows = self:rows()
  local font2 = UI.f.big
  for r = 1, 4 do
    for c = 1, 11 do
      local x = x0 + (c - 1) * (kw + gap) + 3
      local y = ky + (r - 1) * (kh + gap)
      local sel = self.row == r and self.col == c
      UI.rect(sel and UI.c.accent or UI.c.panel2, x, y, kw, kh, 6)
      local ch = rows[r][c]
      if self.shift and self.page == 1 then ch = ch:upper() if ch == "ü" then ch = "Ü" elseif ch == "ö" then ch = "Ö" elseif ch == "ä" then ch = "Ä" end end
      UI.textC(ch, x + kw / 2, y + 8, font2, sel and UI.c.bg or UI.c.text)
    end
  end
  local sy = ky + 4 * (kh + gap)
  local sw = (11 * (kw + gap) - gap) / #SPECIAL
  for c, k in ipairs(SPECIAL) do
    local x = x0 + 3 + (c - 1) * sw
    local sel = self.row == 5 and self.col == c
    local active = (k == "Groß" and self.shift) or (k == "Sym" and self.page == 2)
    local disabled = k == "Zeile" and not self.opts.multiline
    UI.rect(sel and UI.c.accent or active and UI.c.sel or UI.c.panel2, x, sy, sw - gap, kh, 6, disabled and 0.4 or 1)
    UI.textC(k, x + (sw - gap) / 2, sy + 10, UI.f.norm, sel and UI.c.bg or (disabled and UI.c.dim or UI.c.text))
  end
  UI.helpBar({ { "A", "Tippen" }, { "B", "Löschen" }, { "Y", "Leer" }, { "X", "Groß" }, { "L1/R1", "Symbole" }, { "Start", "Fertig" }, { "Select", "Abbruch" } })
end

return Keyboard
