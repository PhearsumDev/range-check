-- the options panel, saved settings, and how much work the addon does
start({ estimateBeta = true, seenEstimateNotice = true, style = "border" })
check("the old beta switch carries over", RangeCheckDB.readout, "estimate")
check("other settings carry over", RangeCheckDB.style, "border")
check("the old switch is gone", RangeCheckDB.estimateBeta == nil)
RC.ResetToDefaults()
check("defaults: tint", RangeCheckDB.style, "tint")
check("defaults: within", RangeCheckDB.readout, "within")

-- every tab has to fit in Blizzard's options window, which doesn't scroll. The window
-- leaves 601 px for an addon's page; the panel's own header, tabs and borders take 127.
local ROOM = 601 - 127
local function bottom(f)
  local p
  for _, q in ipairs(f._points) do if q[1] == "TOPLEFT" then p = q end end
  local anchor, y = p[2], p[5]
  if p[3] == "BOTTOMLEFT" then return bottom(anchor) + f._h - y end
  return f._h - y
end
local tallest = {}
for _, f in ipairs(frames) do
  if rawget(f, "Fit") then local b = bottom(f); tallest[f._parent] = math.max(tallest[f._parent] or 0, b) end
end
local n = 0
for _, height in pairs(tallest) do n = n + 1; check("tab " .. height .. " px tall fits in " .. ROOM, height <= ROOM) end
check("all four tabs measured", n, 4)

-- choosing how the distance is written
click("20-25"); check("20-25", RangeCheckDB.readout, "band")
click("~23 (beta)"); check("~23", RangeCheckDB.readout, "estimate")
click("Within 25"); check("Within 25", RangeCheckDB.readout, "within")

-- every indicator style draws every kind of reading
for _, style in ipairs({ "arc", "gauge", "ring", "pips" }) do
  RC.SetIndicator(style)
  for _, yards in ipairs({ 3, 22, 60 }) do at(yards); arc._scripts.OnUpdate(arc, 0.1) end
  TARGET = nil; tick(); arc._scripts.OnUpdate(arc, 0.1); TARGET = "enemy"
  check(style .. " draws", arc.layers[style]._shown)
end

-- custom notches
check("a notch is added", RC.AddNotch("8", "dead zone") == nil and #RangeCheckCharDB.notches == 1)
check("a silly distance is refused", RC.AddNotch("500", "") ~= nil)
RC.RemoveNotch(1)

-- off means off
RC.SetStyle("border"); SLOTS = { [1] = 285 }; event("ACTIONBAR_SLOT_CHANGED"); at(50)
check("marked while on", look(1), "normal") -- Border style leaves the icon alone
check("border shown while on", buttonAt[1].RangeCheck.border._shown)
RC.SetEnabled(false); tick()
check("off: border gone", buttonAt[1].RangeCheck.border._shown, false)
check("off: indicator gone", arc._shown, false)
RC.SetEnabled(true)

-- the work it does: 60 full buttons
for i = 1, 60 do SLOTS[i] = ({ 285, 100, 2764, 772 })[(i - 1) % 4 + 1] end
event("ACTIONBAR_SLOT_CHANGED"); DIST = 22; tick(2)
CALLS = 0; tick(9)
check("under 1,100 game calls a second with 60 buttons (" .. CALLS .. ")", CALLS < 1100)
TARGET = nil; tick(); CALLS = 0; tick(9)
check("almost none without a target (" .. CALLS .. ")", CALLS < 100)

-- commands
TARGET = "enemy"
SlashCmdList.RANGECHECK("debug"); check("/rangecheck debug prints", #printed > 3)
SlashCmdList.RANGECHECK("dim"); check("/rangecheck dim", RangeCheckDB.style, "dim")
SlashCmdList.RANGECHECK("nameplate"); check("/rangecheck nameplate", RangeCheckDB.indicator, "pips")
