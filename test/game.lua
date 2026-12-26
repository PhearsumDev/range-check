-- A small stand-in for the game: just enough of its interface to run the addon for real.
-- Every suite starts from here. Change the world (DIST, TARGET, SHIFT ...), then tick().
local dir, files, masks = ...
out = {}
function check(name, got, want)
  if want == nil then want = true end
  if got ~= want then error(name .. ": got " .. tostring(got) .. ", wanted " .. tostring(want), 2) end
  out[#out + 1] = "ok   " .. name
end

-- the world
NOW, DIST, SHIFT, COMBAT = 0, 50, false, false
TARGET = "enemy" -- nil, "enemy", "npc", "corpse", "friend", "deadfriend", "self"
CALLS, printed = 0, {}
BANDS = { 0, 5, 8, 10, 15, 20, 25, 28, 30, 35, 40, 45, 100 }
SPELLS = { -- name, min, max, needs a target
  [78] = { "Heroic Strike", 0, 0, true }, [285] = { "Heroic Strike", 0, 0, true },
  [100] = { "Charge", 8, 25, true }, [2764] = { "Throw", 8, 30, true },
  [6673] = { "Battle Shout", 0, 0, false }, [772] = { "Rend", 0, 0, true },
  [5116] = { "Concussive Shot", 8, 35, true }, [2974] = { "Wing Clip", 0, 0, true },
}
UNKNOWN = {}  -- spell ids the character hasn't learned
SLOTS = {}    -- slot -> spell id, or { macro = n }
MACROS = {}   -- n -> { name, body, function returning the spell it casts now }
MACRO_MODE = "number" -- "number", "spell" (GetActionInfo gives the spell) or "silent" (the game says nothing)

local function spellOf(slot)
  local v = SLOTS[slot]
  if type(v) == "table" then return MACROS[v.macro][3]() end
  return v
end
local function reach(id)
  local s = SPELLS[id]
  return DIST <= (s[3] == 0 and 5 or s[3]) and DIST >= s[2]
end
local function called() CALLS = CALLS + 1 end
local function attackable() return TARGET == "enemy" or TARGET == "corpse" end

-- frames
frames, objects = {}, {}
-- Like the game, refuse to anchor something to a thing that's anchored to it.
local function hangsOn(o, target, seen)
  if o == target then return true end
  if type(o) ~= "table" or seen[o] then return false end
  seen[o] = true
  for _, p in ipairs(rawget(o, "_points") or {}) do
    if type(p[2]) == "table" and hangsOn(p[2], target, seen) then return true end
  end
  return false
end
local function newObj(kind, parent)
  local o = { _scripts = {}, _shown = true, _text = "", _kind = kind, _parent = parent, _points = {}, _h = 0, _w = 0 }
  objects[#objects + 1] = o
  return setmetatable(o, { __index = function(t, k)
    local m = {
      SetScript = function(s, n, f) s._scripts[n] = f end, GetScript = function(s, n) return s._scripts[n] end,
      CreateTexture = function(s) return newObj("texture", s) end,
      CreateFontString = function(s) return newObj("text", s) end,
      CreateMaskTexture = function(s) if not masks then error("no masks") end return newObj("mask", s) end,
      GetHighlightTexture = function(s) return newObj("texture", s) end,
      SetSize = function(s, w, h) s._w, s._h = w, h end, SetHeight = function(s, h) s._h = h end,
      SetWidth = function(s, w) s._w = w end,
      GetHeight = function(s) return s._h end, GetWidth = function(s) return s._w end,
      GetStringWidth = function(s) return #s._text * 7 end,
      SetPoint = function(s, ...)
        local to = select(2, ...)
        if type(to) == "table" and hangsOn(to, s, {}) then error("SetPoint: cannot anchor to a region dependent on it", 2) end
        s._points[#s._points + 1] = { ... }
      end,
      ClearAllPoints = function(s) s._points = {} end,
      GetPoint = function() return "CENTER", nil, "CENTER", 0, 0 end,
      IsVisible = function(s) return s._shown end, IsShown = function(s) return s._shown end,
      Show = function(s) s._shown = true end,
      Hide = function(s) local was = s._shown; s._shown = false; if was and s._scripts.OnHide then s._scripts.OnHide(s) end end,
      SetShown = function(s, on) s._shown = on and true or false end,
      SetChecked = function(s, on) s._checked = on and true or false end, GetChecked = function(s) return s._checked end,
      SetEnabled = function(s, on) s._enabled = on and true or false end,
      SetText = function(s, x) s._text = x or "" end, GetText = function(s) return s._text end,
      SetVertexColor = function(s, r, g, b) s._rgb = string.format("%.2f,%.2f,%.2f", r, g, b) end,
      SetTexture = function(s, x) s._texture = x end,
      SetDesaturated = function(s, on) s._grey = on and true or false end,
      SetAlpha = function(s, a) s._alpha = a end,
      GetName = function(s) return s._name end, GetFrameLevel = function() return 1 end,
      SetScale = function(s, x) s._scale = x end,
      SetMinMaxValues = function(s, a, b) s._min, s._max = a, b end,
      SetValue = function(s, v) v = math.max(s._min, math.min(s._max, v)); s._value = v; if s._scripts.OnValueChanged then s._scripts.OnValueChanged(s, v) end end,
      GetValue = function(s) return s._value end, IsOwned = function() return false end,
    }
    if m[k] then return m[k] end
    if type(k) ~= "string" or not k:match("^%u") or k == "RangeCheck" then return nil end
    return function() end
  end })
end
function CreateFrame(kind, name, parent)
  local f = newObj(kind, parent); f._name = name; frames[#frames + 1] = f
  if name then _G[name] = f end
  return f
end
UIParent, GameTooltip, ColorPickerFrame = newObj("frame"), newObj("tip"), newObj("picker")
UISpecialFrames, SlashCmdList, BackdropTemplateMixin = {}, {}, {}
STANDARD_TEXT_FONT = "font"
function hooksecurefunc() end
function wipe(t) for k in pairs(t) do t[k] = nil end return t end
tinsert, strlower = table.insert, string.lower
function strtrim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
function print(...) local t = { ... }; for i = 1, select("#", ...) do t[i] = tostring(t[i]) end printed[#printed + 1] = table.concat(t, " ") end
function GetTime() return NOW end
function InCombatLockdown() return COMBAT end
function GetBuildInfo() return "1.60.1", "71619", "", 16001 end
function HideUIPanel(f) f:Hide() end
Settings = { RegisterCanvasLayoutCategory = function() return { ID = 1 } end, RegisterAddOnCategory = function() end,
  OpenToCategory = function() end }

-- the target
function UnitExists() return TARGET ~= nil end
function UnitCanAttack() return attackable() end
function UnitIsUnit() return TARGET == "self" end
function UnitIsPlayer() return TARGET == "friend" or TARGET == "deadfriend" or TARGET == "self" end
function UnitIsFriend() return not attackable() end
function UnitIsDeadOrGhost() return TARGET == "corpse" or TARGET == "deadfriend" end
function UnitAffectingCombat() return COMBAT end
function UnitDistanceSquared()
  if TARGET == "friend" or TARGET == "deadfriend" then return DIST * DIST, true end
  return 0, false
end
SPEED = 0
function GetUnitSpeed() return SPEED end
local lib = { GetRange = function()
  if LIB_BROKEN then error("hidden") end
  for i = 1, #BANDS - 1 do if DIST >= BANDS[i] and DIST < BANDS[i + 1] then return BANDS[i], BANDS[i + 1] end end
  return 100, nil
end }
LibStub = setmetatable({}, { __call = function(_, n) if n == "LibRangeCheck-3.0" then return lib end end })

-- spells, slots and macros
local function find(x)
  if type(x) ~= "string" then return SPELLS[x] and x end
  local best
  for id, s in pairs(SPELLS) do if s[1]:lower() == x:lower() and not UNKNOWN[id] and (not best or id > best) then best = id end end
  return best
end
C_Spell = {
  GetSpellInfo = function(x) called() local id = find(x); local s = SPELLS[id]
    return s and { name = s[1], iconID = id, minRange = s[2], maxRange = s[3], spellID = id } or nil end,
  SpellHasRange = function(x) called() local id = find(x); return id and SPELLS[id][4] end,
  IsSpellInRange = function(x) called() local id = find(x); if not id or not attackable() then return nil end return reach(id) end,
}
function HasAction(s) called() return SLOTS[s] ~= nil end
function GetActionInfo(s) called() local v = SLOTS[s]
  if type(v) == "table" then
    if MACRO_MODE == "spell" then return "macro", spellOf(s), "spell" end
    return "macro", v.macro
  end
  if v then return "spell", v end
end
function GetActionText(s) called() local v = SLOTS[s]; return type(v) == "table" and MACROS[v.macro][1] or nil end
function GetActionTexture() return 1 end
function IsUsableAction() return true, false end
function ActionHasRange(s) called() if type(SLOTS[s]) == "table" and MACRO_MODE == "silent" then return false end
  local id = spellOf(s); return id and SPELLS[id][4] end
function IsActionInRange(s) called()
  if type(SLOTS[s]) == "table" and MACRO_MODE ~= "number" then return nil end
  local id = spellOf(s)
  if not id or not attackable() or not SPELLS[id][4] then return nil end
  return reach(id)
end
function GetMacroInfo(i) called() local m = MACROS[i]; if m then return m[1], 1, m[2] end end
function GetMacroIndexByName(n) called() for i, m in pairs(MACROS) do if m[1] == n then return i end end return 0 end
function GetMacroSpell(i) called() if MACRO_MODE == "silent" then return nil end local m = MACROS[i]; return m and m[3]() end
function SecureCmdOptionParse(args)
  for clause in (args .. ";"):gmatch("([^;]*);") do
    local pass, any = true, false
    for cond in clause:gmatch("%[(.-)%]") do
      local ok = true
      for c in cond:gmatch("[^,%s]+") do
        if c == "mod" or c == "mod:shift" then ok = ok and SHIFT
        elseif c == "nomod" or c == "nomod:shift" then ok = ok and not SHIFT
        elseif c == "@mouseover" then ok = false end
      end
      if not any then pass, any = ok, true elseif ok then pass = true end
    end
    if pass then return strtrim((clause:gsub("%b[]", ""))) end
  end
end
local prefixes = { "ActionButton", "MultiBarBottomLeftButton", "MultiBarBottomRightButton", "MultiBarRightButton", "MultiBarLeftButton" }
buttonAt = {}
for p, prefix in ipairs(prefixes) do
  for i = 1, 12 do
    local b = newObj("button"); b.action = (p - 1) * 12 + i; b.icon = newObj("texture"); b:SetSize(36, 36)
    b._name = prefix .. i; _G[prefix .. i] = b; buttonAt[b.action] = b
  end
end

-- running the addon
RC = {}
function start(savedAccount, savedCharacter)
  RangeCheckDB, RangeCheckCharDB = savedAccount or { seenEstimateNotice = true }, savedCharacter
  for file in files:gmatch("[^;]+") do
    local f, e = loadfile(dir .. "/" .. file)
    if not f then error(e) end
    f("RangeCheck", RC)
  end
  for _, f in ipairs(frames) do if f._scripts.OnEvent and not rawget(f, "target") then driver = f end end
  event("ADDON_LOADED", "RangeCheck")
  for _, f in ipairs(frames) do if rawget(f, "layers") then arc = arc or f end end -- the first; the other is the preview
  event("PLAYER_LOGIN")
end
function event(name, arg) driver._scripts.OnEvent(driver, name, arg) end
function tick(times)
  for _ = 1, times or 1 do NOW = NOW + 0.11; driver._scripts.OnUpdate(driver, 0.11) end
end
function at(yards) DIST = yards; tick() end

-- what the player sees
local NAMES = { ["0.90,0.15,0.15"] = "red", ["0.79,0.64,0.36"] = "gold", ["0.36,0.73,0.39"] = "green",
  ["0.62,0.72,0.84"] = "nothing to check", ["0.55,0.78,1.00"] = "too close",
  ["0.96,0.45,0.08"] = "orange", ["0.95,0.93,0.88"] = "white", ["0.16,0.55,0.95"] = "blue" }
function colour() if arc.goalAlpha == 0 then return "hidden" end
  local c = string.format("%.2f,%.2f,%.2f", arc.goalR, arc.goalG, arc.goalB); return NAMES[c] or c end
function readout() return arc.goalAlpha == 0 and "hidden" or arc.label end
function look(slot) -- how a button is marked: "normal", "red", "grey 8+" ...
  local b = buttonAt[slot]; local d = b.RangeCheck
  if d.text._shown then return (b.icon._grey and "grey " or "") .. d.text._text end
  return NAMES[b.icon._rgb or ""] or "normal"
end
local function within(f, page) while f do if f == page then return true end f = f._parent end end
function control(label, page) for _, f in ipairs(frames) do if (not page or within(f, page)) and ((rawget(f, "label") and type(f.label) == "table" and f.label._text == label) or (f._kind == "Button" and f._text == label)) then return f end end end
function click(label, on, page) local f = control(label, page) or error("no control: " .. label); if on ~= nil then f:SetChecked(on) end f._scripts.OnClick(f) end
function listed() local t, mode = {}, RangeCheckCharDB.spellMode
  RangeCheckCharDB.spellMode = "chosen"; RC.panel.Refresh(); RangeCheckCharDB.spellMode = mode
  for _, f in ipairs(frames) do if rawget(f, "entry") and f._shown then t[#t + 1] = f.entry.name end end
  table.sort(t); return table.concat(t, ", ") end
