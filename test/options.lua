-- the options panel, saved settings, and how much work the addon does
start({ estimateBeta = true, seenEstimateNotice = true, style = "border" })
check("the old beta switch carries over", RangeCheckDB.readout, "estimate")
check("other settings carry over", RangeCheckDB.style, "border")
check("the old switch is gone", RangeCheckDB.estimateBeta == nil)
check("nothing changed: standard colours", RangeCheckDB.colorSet, "standard")
RC.ResetToDefaults()
check("defaults: tint", RangeCheckDB.style, "tint")
check("defaults: within", RangeCheckDB.readout, "within")

-- every tab has to fit in Blizzard's options window, which doesn't scroll. The window
-- leaves 665 x 601 px for an addon's page; the panel's own edges and tabs take 50 x 127.
local WIDE, HIGH = 665 - 50, 601 - 127
local pages = RC.panel.pages
check("three tabs", #pages, 3)
local function spot(o, page) -- left and top of an object, from the page's corner
  if o == page then return 0, 0 end
  local p = o._points[1]
  if not p then return 0, 0 end -- fills its parent
  if p[1] ~= "TOPLEFT" or type(p[2]) ~= "number" then return nil end -- hangs off something else
  local x, y = spot(o._parent, page)
  if x then return x + p[2], y - p[3] end
end
local function inside(o, page) while o do if o == page then return true end o = o._parent end end
for i, page in ipairs(pages) do
  local right, low, n = 0, 0, 0
  for _, o in ipairs(objects) do
    if o ~= page and o._kind ~= "texture" and not (o._kind == "text" and o._text == "") and inside(o, page) and not inside(o, page.preview or false) then
      local x, y = spot(o, page)
      if x then
        n = n + 1
        local w, h = o._w, o._h
        if o._kind == "text" then
          if w == 0 then w = #o._text * 6.2 end
          h = 13 * math.max(1, math.ceil(#o._text * 5.6 / w))
        end
        right, low = math.max(right, x + w), math.max(low, y + h)
      end
    end
  end
  check(("tab %d: %d controls, %d x %d fits in %d x %d"):format(i, n, right, low, WIDE, HIGH), right <= WIDE and low <= HIGH)
end

-- the live preview
RC.panel._shown = true
local page = pages[2]
page.distance:SetValue(50 - 29)
check("preview at 29 yd", page.preview.label, "within 30 yd")
page.distance:SetValue(50 - 3)
check("preview at 3 yd", page.preview.label, "within 5 yd")
for _, style in ipairs({ "gauge", "ring", "pips", "arc" }) do
  RC.SetIndicator(style); page.preview._scripts.OnUpdate(page.preview, 0.1)
  check("preview follows the style: " .. style, page.preview.layers[style]._shown)
end
click("Off", nil, page)
check("Off hides the preview and the indicator", page.preview._shown == false and RangeCheckDB.arcEnabled == false)
click("Arc")
check("picking a style brings it back", RangeCheckDB.arcEnabled and RangeCheckDB.indicator == "arc")

-- the bar's sliders
click("My own", nil, page)
check("the bar can be your own", RangeCheckCharDB.barOwn)
local far
for _, f in ipairs(frames) do if f._kind == "Slider" and f.caption._text == "Max distance: 40 yd" then far = f end end
far:SetValue(25)
check("sliding the far end", RangeCheckCharDB.barFar .. " " .. far.caption._text, "25 Max distance: 25 yd")
check("the preview shows both ends", page.preview.maxText._text .. " to " .. page.preview.minText._text, "25 to 0")
click("Automatic", nil, page)
check("and back to automatic", RangeCheckCharDB.barOwn, false)

-- switching between any two styles, in any order, puts everything where it belongs
local styles = { "arc", "gauge", "ring", "pips" }
local home = {}
for _, style in ipairs(styles) do
  RC.SetIndicator(style); page.preview._scripts.OnUpdate(page.preview, 0.1)
  home[style] = page.preview._points[1][5]
end
for _, from in ipairs(styles) do
  for _, to in ipairs(styles) do
    for _, f in ipairs({ page.preview, arc }) do
      RC.SetIndicator(from); at(22); f._scripts.OnUpdate(f, 0.1)
      RC.SetIndicator(to); at(22); f._scripts.OnUpdate(f, 0.1)
      if #f.text._points ~= 1 or #f.unit._points ~= 1 then error(from .. " to " .. to .. ": the distance text lost its place") end
    end
    if page.preview._points[1][5] ~= home[to] then error(from .. " to " .. to .. ": the preview moved") end
  end
end
check("all 16 style switches keep the preview and text in place", true)
RC.SetIndicator("arc")

-- moving the indicator
RC.SetColorSet("standard"); RC.SetBarOwn(false)
click("Move it")
check("Move it unlocks", RangeCheckDB.arcUnlocked and RangeCheckMoveBar._shown)
RangeCheckMoveBar:Hide() -- Escape
check("Escape locks it again", RangeCheckDB.arcUnlocked, false)
click("Move it"); event("PLAYER_REGEN_DISABLED")
check("combat locks it again", RangeCheckDB.arcUnlocked == false and RangeCheckMoveBar._shown == false)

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
check("and removed", #RangeCheckCharDB.notches, 0)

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
