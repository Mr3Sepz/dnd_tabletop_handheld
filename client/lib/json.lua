-- Kleiner JSON-Encoder/-Decoder (UTF-8, ohne Abhängigkeiten).
-- json.null steht für JSON-null; Arrays werden als Lua-Tabellen 1..n gelesen.
-- Leere Tabellen werden als [] geschrieben, außer sie tragen json.object().

local json = {}

json.null = setmetatable({}, { __tostring = function() return "null" end })
local OBJ = {}
function json.object(t) return setmetatable(t or {}, OBJ) end

-- ---------------------------------------------------------------- Encoder

local escapes = { ['"'] = '\\"', ['\\'] = '\\\\', ['\b'] = '\\b', ['\f'] = '\\f', ['\n'] = '\\n', ['\r'] = '\\r', ['\t'] = '\\t' }
local function escapeStr(s)
  return '"' .. s:gsub('[%c"\\]', function(c)
    return escapes[c] or string.format("\\u%04x", c:byte())
  end) .. '"'
end

local function isArray(t)
  if getmetatable(t) == OBJ then return false end
  local n = 0
  for k in pairs(t) do
    if type(k) ~= "number" or k <= 0 or k % 1 ~= 0 then return false end
    n = n + 1
  end
  for i = 1, n do if t[i] == nil then return false end end
  return true, n
end

local encode
local function encodeTable(t, out)
  local arr, n = isArray(t)
  if arr then
    out[#out + 1] = "["
    for i = 1, n do
      if i > 1 then out[#out + 1] = "," end
      encode(t[i], out)
    end
    out[#out + 1] = "]"
  else
    out[#out + 1] = "{"
    local first = true
    for k, v in pairs(t) do
      if type(k) == "string" or type(k) == "number" then
        if not first then out[#out + 1] = "," end
        first = false
        out[#out + 1] = escapeStr(tostring(k))
        out[#out + 1] = ":"
        encode(v, out)
      end
    end
    out[#out + 1] = "}"
  end
end

encode = function(v, out)
  local tv = type(v)
  if v == nil or v == json.null then out[#out + 1] = "null"
  elseif tv == "boolean" then out[#out + 1] = v and "true" or "false"
  elseif tv == "number" then
    if v ~= v or v == math.huge or v == -math.huge then out[#out + 1] = "null"
    elseif v % 1 == 0 and v > -1e15 and v < 1e15 then out[#out + 1] = string.format("%d", v)
    else out[#out + 1] = string.format("%.14g", v) end
  elseif tv == "string" then out[#out + 1] = escapeStr(v)
  elseif tv == "table" then encodeTable(v, out)
  else error("JSON: Typ nicht kodierbar: " .. tv) end
end

function json.encode(v)
  local out = {}
  encode(v, out)
  return table.concat(out)
end

-- ---------------------------------------------------------------- Decoder

local byte, sub, find, char = string.byte, string.sub, string.find, string.char

local function utf8char(cp)
  if cp < 0x80 then return char(cp)
  elseif cp < 0x800 then return char(0xC0 + math.floor(cp / 0x40), 0x80 + cp % 0x40)
  elseif cp < 0x10000 then return char(0xE0 + math.floor(cp / 0x1000), 0x80 + math.floor(cp / 0x40) % 0x40, 0x80 + cp % 0x40)
  else return char(0xF0 + math.floor(cp / 0x40000), 0x80 + math.floor(cp / 0x1000) % 0x40, 0x80 + math.floor(cp / 0x40) % 0x40, 0x80 + cp % 0x40) end
end

local decodeValue

local function skipWs(s, i)
  local _, e = find(s, "^[ \t\r\n]*", i)
  return e + 1
end

local simpleEsc = { [34] = '"', [92] = '\\', [47] = '/', [98] = '\b', [102] = '\f', [110] = '\n', [114] = '\r', [116] = '\t' }

local function decodeString(s, i)
  -- i zeigt auf das öffnende "
  local j = i + 1
  local parts = nil
  while true do
    local a = find(s, '["\\]', j)
    if not a then error("JSON: String nicht beendet") end
    if byte(s, a) == 34 then
      if not parts then return sub(s, i + 1, a - 1), a + 1 end
      parts[#parts + 1] = sub(s, j, a - 1)
      return table.concat(parts), a + 1
    end
    parts = parts or {}
    parts[#parts + 1] = sub(s, j, a - 1)
    local c = byte(s, a + 1)
    if c == 117 then -- \uXXXX
      local cp = tonumber(sub(s, a + 2, a + 5), 16)
      local nxt = a + 6
      if cp >= 0xD800 and cp <= 0xDBFF and sub(s, nxt, nxt + 1) == "\\u" then
        local lo = tonumber(sub(s, nxt + 2, nxt + 5), 16)
        if lo and lo >= 0xDC00 and lo <= 0xDFFF then
          cp = 0x10000 + (cp - 0xD800) * 0x400 + (lo - 0xDC00)
          nxt = nxt + 6
        end
      end
      parts[#parts + 1] = utf8char(cp)
      j = nxt
    else
      parts[#parts + 1] = simpleEsc[c] or ""
      j = a + 2
    end
  end
end

local function decodeArray(s, i)
  local res = {}
  local n = 0
  i = skipWs(s, i + 1)
  if byte(s, i) == 93 then return res, i + 1 end
  while true do
    local v
    v, i = decodeValue(s, i)
    n = n + 1
    res[n] = v
    i = skipWs(s, i)
    local c = byte(s, i)
    if c == 93 then return res, i + 1 end
    if c ~= 44 then error("JSON: , oder ] erwartet bei " .. i) end
    i = skipWs(s, i + 1)
  end
end

local function decodeObject(s, i)
  local res = {}
  i = skipWs(s, i + 1)
  if byte(s, i) == 125 then return res, i + 1 end
  while true do
    if byte(s, i) ~= 34 then error("JSON: Schlüssel erwartet bei " .. i) end
    local k
    k, i = decodeString(s, i)
    i = skipWs(s, i)
    if byte(s, i) ~= 58 then error("JSON: : erwartet bei " .. i) end
    local v
    v, i = decodeValue(s, skipWs(s, i + 1))
    res[k] = v
    i = skipWs(s, i)
    local c = byte(s, i)
    if c == 125 then return res, i + 1 end
    if c ~= 44 then error("JSON: , oder } erwartet bei " .. i) end
    i = skipWs(s, i + 1)
  end
end

decodeValue = function(s, i)
  i = skipWs(s, i)
  local c = byte(s, i)
  if c == 123 then return decodeObject(s, i)
  elseif c == 91 then return decodeArray(s, i)
  elseif c == 34 then return decodeString(s, i)
  elseif c == 116 then return true, i + 4
  elseif c == 102 then return false, i + 5
  elseif c == 110 then return nil, i + 4 -- null -> nil (Felder fehlen dann einfach)
  else
    local _, e = find(s, "^-?%d+%.?%d*[eE]?[-+]?%d*", i)
    if not e then error("JSON: unerwartetes Zeichen bei " .. i) end
    return tonumber(sub(s, i, e)), e + 1
  end
end

function json.decode(s)
  local v = decodeValue(s, 1)
  return v
end

--- Liest einen JSON-Wert ab Position i und gibt (wert, nächste Position) zurück.
json.decodeAt = decodeValue

return json
