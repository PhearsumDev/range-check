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
click("Show \"too close\" separately", false); at(3)
check("switched off: too close is red again", look(2), "red")
click("Show \"too close\" separately", true)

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
local shown = tonumber(readout():match("~(%d+)"))
check("estimate stays within 2 yd while running in", shown ~= nil and math.abs(shown - DIST) <= 2)
RC.SetReadout("within"); SPEED = 0

-- colour-blind colours
click("Colour-blind friendly", true)
at(50) check("colour-blind: out of range is orange", colour() .. " " .. look(1), "orange orange")
at(29) check("colour-blind: some reach is white", colour(), "white")
at(3) check("colour-blind: all reach is blue", colour(), "blue")
click("Colour-blind friendly", false)
at(50) check("and back to red", colour(), "red")
