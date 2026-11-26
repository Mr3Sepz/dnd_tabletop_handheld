-- Regeln (2014, SRD 5.1) und Begriffe wie in public/js/charsheet.js.
local D = {}

D.ABILITIES = {
  { key = "str", label = "Stärke", short = "STÄ" },
  { key = "dex", label = "Geschicklichkeit", short = "GES" },
  { key = "con", label = "Konstitution", short = "KON" },
  { key = "int", label = "Intelligenz", short = "INT" },
  { key = "wis", label = "Weisheit", short = "WEI" },
  { key = "cha", label = "Charisma", short = "CHA" },
}
D.ABILITY_BY_KEY = {}
for _, a in ipairs(D.ABILITIES) do D.ABILITY_BY_KEY[a.key] = a end

D.SKILLS = {
  { key = "acrobatics", label = "Akrobatik", ab = "dex" },
  { key = "arcana", label = "Arkane Kunde", ab = "int" },
  { key = "athletics", label = "Athletik", ab = "str" },
  { key = "performance", label = "Auftreten", ab = "cha" },
  { key = "intimidation", label = "Einschüchtern", ab = "cha" },
  { key = "sleightOfHand", label = "Fingerfertigkeit", ab = "dex" },
  { key = "history", label = "Geschichte", ab = "int" },
  { key = "medicine", label = "Heilkunde", ab = "wis" },
  { key = "stealth", label = "Heimlichkeit", ab = "dex" },
  { key = "animalHandling", label = "Mit Tieren umgehen", ab = "wis" },
  { key = "insight", label = "Motiv erkennen", ab = "wis" },
  { key = "investigation", label = "Nachforschungen", ab = "int" },
  { key = "nature", label = "Naturkunde", ab = "int" },
  { key = "religion", label = "Religion", ab = "int" },
  { key = "deception", label = "Täuschen", ab = "cha" },
  { key = "survival", label = "Überlebenskunst", ab = "wis" },
  { key = "persuasion", label = "Überzeugen", ab = "cha" },
  { key = "perception", label = "Wahrnehmung", ab = "wis" },
}

D.PERSONAL = {
  { key = "age", label = "Alter" }, { key = "gender", label = "Geschlecht" }, { key = "height", label = "Größe" },
  { key = "weight", label = "Gewicht" }, { key = "size", label = "Größenkategorie" }, { key = "alignment", label = "Gesinnung" },
  { key = "faith", label = "Glaube" },
}

-- Zustände wie shared/conditions.json (wird beim Beitreten vom Server nachgeladen)
D.CONDITIONS = {
  { key = "blinded", label = "Blind", color = "#5b5b5b" }, { key = "charmed", label = "Bezaubert", color = "#e05aa8" },
  { key = "deafened", label = "Taub", color = "#8d8d8d" }, { key = "frightened", label = "Verängstigt", color = "#7b4fb3" },
  { key = "grappled", label = "Gepackt", color = "#b07a3c" }, { key = "incapacitated", label = "Kampfunfähig", color = "#9c6b52" },
  { key = "invisible", label = "Unsichtbar", color = "#7fc8e8" }, { key = "paralyzed", label = "Gelähmt", color = "#c2b23a" },
  { key = "petrified", label = "Versteinert", color = "#9a9a88" }, { key = "poisoned", label = "Vergiftet", color = "#3f9b57" },
  { key = "prone", label = "Liegend", color = "#8a6d3b" }, { key = "restrained", label = "Festgesetzt", color = "#6b4a2b" },
  { key = "stunned", label = "Betäubt", color = "#e6c22e" }, { key = "unconscious", label = "Bewusstlos", color = "#3a3a6a" },
  { key = "exhaustion", label = "Erschöpft", color = "#a0522d" }, { key = "surprised", label = "Überrascht", color = "#f08c2e" },
  { key = "burning", label = "Brennt", color = "#f26b1d" }, { key = "bleeding", label = "Blutend", color = "#b0172b" },
  { key = "blessed", label = "Segen", color = "#f2d16b" }, { key = "concentration", label = "Konzentration", color = "#3c7dd9" },
  { key = "slowed", label = "Verlangsamt", color = "#5fa8a8" },
}

D.HEALTH_COLORS = { ["angeschlagen"] = "#eda3a3", ["schwer verletzt"] = "#e8101c", ["am Boden"] = "#7a4a22", ["unbekannt"] = "#999999" }

function D.modifier(score) return math.floor(((tonumber(score) or 10) - 10) / 2) end
function D.prof(level)
  local l = math.max(1, math.min(20, tonumber(level) or 1))
  return 2 + math.floor((l - 1) / 4)
end
function D.signed(n) return n >= 0 and ("+" .. n) or tostring(n) end

--- Aktive Attribut-Effekte für Charakter c (wie effectiveAbilities in charsheet.js)
function D.effectiveAbilities(c, effects, round)
  local out, delta = {}, {}
  for _, a in ipairs(D.ABILITIES) do delta[a.key] = 0 end
  for _, e in ipairs(effects or {}) do
    if e.target and e.target.id == c.id and (e.endRound - round + 1) > 0 and delta[e.target.ability] then
      delta[e.target.ability] = delta[e.target.ability] + (e.target.delta or 0)
    end
  end
  local ab = c.abilities or {}
  for _, a in ipairs(D.ABILITIES) do
    out[a.key] = math.max(1, math.min(30, (ab[a.key] or 10) + delta[a.key]))
  end
  return out, delta
end

function D.skillBonus(c, skill, scores)
  local s
  for _, x in ipairs(D.SKILLS) do if x.key == skill then s = x break end end
  return D.modifier(scores[s.ab]) + ((c.skills or {})[skill] or 0) * D.prof(c.level)
end

function D.saveBonus(c, ab, scores)
  return D.modifier(scores[ab]) + (((c.saveProf or {})[ab]) and D.prof(c.level) or 0)
end

--- Würfelausdruck für einen W20-Wurf mit Bonus; mode: nil | "adv" | "dis"
function D.d20(bonus, mode)
  local base = mode == "adv" and "2d20kh1" or mode == "dis" and "2d20kl1" or "1d20"
  bonus = tonumber(bonus) or 0
  if bonus == 0 then return base end
  return base .. (bonus > 0 and "+" or "") .. bonus
end

--- Bonus aus Texten wie "+5", "5", "−1"
function D.parseBonus(s)
  s = tostring(s or ""):gsub("−", "-"):gsub("%s", "")
  return tonumber(s:match("^[+-]?%d+"))
end

--- Würfelausdruck aus einem Schadenstext wie "1d8+3 Hieb" oder "2W6 + 1"
function D.parseDamage(s)
  s = tostring(s or ""):lower():gsub("−", "-"):gsub("w", "d")
  local expr = s:gsub("%s", ""):match("^([%dd%+%-khl]+)")
  if expr and expr:find("d%d") then return expr end
  return nil
end

--- Lesbar: 1d20+5 -> 1W20+5, 2d20kh1+3 -> Vorteil +3
function D.describe(expr)
  local e = tostring(expr or ""):lower()
  local adv = e:match("^2d20kh1(.*)$")
  if adv then return "Vorteil" .. (adv ~= "" and (" " .. adv) or "") end
  local dis = e:match("^2d20kl1(.*)$")
  if dis then return "Nachteil" .. (dis ~= "" and (" " .. dis) or "") end
  return (e:gsub("d", "W"))
end

--- Nur die gewürfelten Zahlen aus dem Detail
function D.cleanDetail(d)
  return (tostring(d or ""):gsub("%d*d%d+k?[hl]?%d*%s*", ""):gsub("^%s+", ""))
end

return D
