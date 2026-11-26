-- DnD-Tabletop: Spieler-Client für Retro-Handhelds (LÖVE 11.5, 640×480).
-- Verbindet sich wie ein Browser-Spieler mit dem Tabletop-Server (Socket.IO über HTTP-Polling).
utf8 = require("utf8")
local UI = require("ui")
local Input = require("input")
local Store = require("store")
local Http = require("net.http")
local Assets = require("assets")

VERSION = "1.0.0"

local App = { screen = nil, modals = {} }
_G.App = App

function App:setScreen(s)
  if self.screen and self.screen.leave then self.screen:leave() end
  self.screen = s
  if s.enter then s:enter(self) end
end

function App:push(m)
  table.insert(self.modals, m)
  if m.enter then m:enter(self) end
end

function App:pop(m)
  for i = #self.modals, 1, -1 do
    if self.modals[i] == m or m == nil then
      local x = table.remove(self.modals, i)
      if x.leave then x:leave() end
      return
    end
  end
end

function App:top() return self.modals[#self.modals] end

function App:message(title, text, cb, buttons) self:push(UI.Message.new(title, text, cb, buttons)) end
function App:menu(title, options, cb, opts) self:push(UI.Menu.new(title, options, cb, opts)) end
function App:keyboard(opts, cb) self:push(require("keyboard").new(opts, cb)) end

local function onButton(btn, isRepeat)
  local m = App:top()
  if m then
    if not isRepeat or btn == "up" or btn == "down" or btn == "left" or btn == "right" then m:handle(btn, App) end
    return
  end
  if App.screen and App.screen.handle then App.screen:handle(btn, isRepeat) end
end

local canvas
local scale, ox, oy = 1, 0, 0

local function layout()
  local w, h = love.graphics.getDimensions()
  scale = math.min(w / UI.W, h / UI.H)
  if scale >= 1 then scale = math.floor(scale * 4) / 4 end
  ox = math.floor((w - UI.W * scale) / 2)
  oy = math.floor((h - UI.H * scale) / 2)
end

function love.load(args)
  love.keyboard.setKeyRepeat(false)
  love.keyboard.setTextInput(false)
  love.mouse.setVisible(false)
  -- Auf dem Handheld (Startskript setzt DNDH_FULLSCREEN=1) den ganzen Bildschirm nutzen
  if os.getenv("DNDH_FULLSCREEN") == "1" then love.window.setFullscreen(true, "desktop") end
  Store.load()
  UI.init()
  Http.init()
  canvas = love.graphics.newCanvas(UI.W, UI.H)
  canvas:setFilter("linear", "linear")
  layout()
  Input.setHandler(onButton)
  Input.releaseHandler = function(btn)
    if App.screen and App.screen.release and not App:top() then App.screen:release(btn) end
  end
  Assets.onLoaded = function() if App.screen and App.screen.assetLoaded then App.screen:assetLoaded() end end
  App:setScreen(require("screens.connect").new())
  local script = os.getenv("DNDH_SCRIPT")
  if script then App.autotest = require("autotest").start(script) end
end

function love.update(dt)
  Input.update(dt)
  Http.update()
  if App.screen and App.screen.update then App.screen:update(dt) end
  for _, m in ipairs(App.modals) do if m.update then m:update(dt) end end
  UI.updateToasts(dt)
  if App.autotest then App.autotest:update(dt) end
end

function love.draw()
  love.graphics.setCanvas(canvas)
  love.graphics.clear(UI.c.bg)
  love.graphics.setColor(1, 1, 1)
  if App.screen then App.screen:draw() end
  for _, m in ipairs(App.modals) do m:draw() end
  UI.drawToasts()
  love.graphics.setCanvas()
  love.graphics.clear(0, 0, 0)
  love.graphics.setColor(1, 1, 1)
  love.graphics.draw(canvas, ox, oy, 0, scale, scale)
  if App.autotest then App.autotest:afterDraw(canvas) end
end

function love.resize() layout() end

function love.gamepadpressed(j, b) Input.gamepadpressed(j, b) end
function love.gamepadreleased(j, b) Input.gamepadreleased(j, b) end
function love.gamepadaxis(j, a, v) Input.gamepadaxis(j, a, v) end
function love.keypressed(k)
  Input.keypressed(k)
end
function love.keyreleased(k) Input.keyreleased(k) end
function love.textinput(t)
  local m = App:top()
  if m and m.textinput then m:textinput(t, App) end
end

function love.quit()
  if App.screen and App.screen.leave then App.screen:leave() end
  Http.shutdown()
  return false
end
