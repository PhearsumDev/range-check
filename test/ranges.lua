-- marking buttons, the indicator's colour and the distance it shows
SLOTS = { [1] = 285, [2] = 100, [3] = 2764, [4] = 6673 }
start()
at(50)
check("50 yd: everything red", look(1) .. look(2) .. look(3), "redredred")
check("shouts are never marked", look(4), "normal")
check("50 yd: indicator red", colour(), "red")
check("a very wide band reads 45+", readout(), "45+ yd")
at(29)
check("29 yd: Throw reaches", look(3), "normal")
check("29 yd: some reach is gold", colour(), "gold")
check("29 yd reads within 30", readout(), "within 30 yd")
at(22)
check("22 yd reads within 25", readout(), "within 25 yd")
check("22 yd: only melee is out", look(1) .. look(2) .. look(3), "rednormalnormal")
at(3)
check("melee: Charge is too close, not red", look(2), "grey 8+")
check("melee: Throw is too close, not red", look(3), "grey 8+")
check("melee: indicator green", colour(), "green")
at(6)
check("6 yd: Heroic Strike too far, Charge too close", look(1) .. ", " .. look(2), "red, grey 8+")
check("6 yd: nothing works, red", colour(), "red")
at(22)
check("grey clears once Charge works again", look(2) .. tostring(buttonAt[2].icon._grey), "normalfalse")

-- every style shows "too close" the same way and cleans up after itself
for _, style in ipairs({ "tint", "border", "dim", "range" }) do
  RC.SetStyle(style); at(50); at(3)
  check(style .. ": too close", look(2), "grey 8+")
  check(style .. ": no leftover border or fade", buttonAt[2].RangeCheck.border._shown == false and buttonAt[2].icon._alpha == 1)
  at(50)
  check(style .. ": then too far", look(2), style == "range" and "grey 25" or style == "tint" and "red" or "normal")
  at(22)
  check(style .. ": then clean", look(2) == "normal" and not buttonAt[2].icon._grey and buttonAt[2].icon._alpha == 1 and not buttonAt[2].RangeCheck.border._shown)
end
RC.SetStyle("tint")
click("Show \"too close\" in grey, with the range the spell needs", false); at(3)
check("switched off: too close is red again", look(2), "red")
click("Show \"too close\" in grey, with the range the spell needs", true)

-- when the distance library can't answer (as in some dungeons)
LIB_BROKEN = true
at(3)
check("no library: too close still spotted from melee spells", look(2), "grey 8+")
check("no library: reads within 5", readout(), "within 5 yd")
at(50)
check("no library: reads 30+", readout(), "30+ yd")
LIB_BROKEN = nil

-- ways of writing the distance
RC.SetReadout("band"); at(22)
check("band", readout(), "20-25 yd")
RC.SetReadout("estimate"); SPEED = 7
DIST = 44; tick(2)
for _ = 1, 30 do DIST = DIST - 0.77; tick() end
local guess = tonumber(readout():match("~(%d+)"))
check("estimate stays within 2 yd while running in", guess ~= nil and math.abs(guess - DIST) <= 2)
RC.SetReadout("within"); SPEED = 0

-- colour-blind colours
click("Colour-blind")
at(50) check("colour-blind: out of range is orange", colour() .. " " .. look(1), "orange orange")
at(29) check("colour-blind: some reach is white", colour(), "white")
at(3) check("colour-blind: all reach is blue", colour(), "blue")
click("Standard")
at(50) check("and back to red", colour(), "red")

-- your own colours survive trying another set
RC.SetOwnColor("out", 0.2, 0.9, 0.9); tick()
check("changing a colour makes the set your own", RangeCheckDB.colorSet, "own")
click("Colour-blind"); click("My own"); tick()
check("your colour is still there", buttonAt[1].icon._rgb .. " " .. colour(), "0.20,0.90,0.90 0.20,0.90,0.90")
check("the others started from what you could see", RangeCheckDB.ownColors.full.g, 0.73)
click("Standard")

-- marking switched off: buttons left alone, the indicator carries on
RC.SetStyle("off"); at(50)
check("off: button left alone", look(1), "normal")
check("off: indicator still works", colour(), "red")
at(3) check("off: no too close either", look(2), "normal")
RC.SetStyle("tint")

-- the bar's ends
local function filled() return math.floor(arc.goal * 100 + 0.5) end
at(22) check("automatic: runs to 48 yd with 30 yd spells", filled(), 53)
RC.SetBar(40, 0); at(22) check("40 to 0", filled(), 44)
at(50) check("past the far end: just a sliver", filled(), 4)
RC.SetBar(10, 0); at(6) check("10 to 0, for melee", filled(), 35)
RC.SetBar(30, 10); at(8) check("closer than the near end: full", filled(), 100)
RC.SetBar(30, 28); check("ends stay 5 yd apart, near pushing far", RangeCheckCharDB.barFar .. " " .. RangeCheckCharDB.barNear, "33 28")
RC.SetBar(10, 28); check("ends stay 5 yd apart, far pushing near", RangeCheckCharDB.barFar .. " " .. RangeCheckCharDB.barNear, "10 5")
RC.SetBar(500, 0); check("no further than 100", RangeCheckCharDB.barFar, 100)
RC.SetBar(28, 0); at(22)
local shown = 0
for _, t in ipairs(arc.layers.arc.ticks) do if t._shown then shown = shown + 1 end end
check("notches past the end are left out (25 and 5 stay, 30 goes)", shown, 2)
RC.SetBarOwn(false)
