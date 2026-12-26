-- choosing spells, macros and picking from the bars
SLOTS = { [1] = 285, [2] = 100, [3] = 2764, [6] = 78 }
MACROS = {
  [1] = { "ThrowMac", "#showtooltip\n/cast Throw", function() return 2764 end },
  [2] = { "Hunter", "#showtooltip\n/cast [nomod:shift] Concussive Shot\n/cast [mod:shift] Wing Clip", function() return SHIFT and 2974 or 5116 end },
  [3] = { "Mouse", "#showtooltip 18\n/startattack\n/cast [@mouseover,harm,exists,nodead] !Throw; !Throw", function() return 2764 end },
  [4] = { "Learns", "/cast [nomod] Charge\n/cast [mod] Rend", function() return 100 end },
}
start()
click("Only spells I choose")
at(50)
check("nothing ticked: nothing marked", look(1) .. look(2), "normalnormal")
click("Heroic Strike  |cff9d9d9dmelee|r", true)
at(50)
check("ticked spell marked, every rank", look(1) .. look(6), "redred")
check("unticked spell left alone", look(2), "normal")
at(22) check("indicator follows the ticked spell", colour(), "red")
click("Still mark every button (your choices only steer the range indicator)", true)
at(50) check("mark every button: Charge marked too", look(2), "red")
at(4) check("mark every button: indicator still follows the choice", colour(), "green")
RangeCheckCharDB.chosenSpells = { charge = true }
at(3)
check("only Charge chosen, in melee: too close", colour(), "too close")

-- picking from the bars
RangeCheckCharDB.chosenSpells = {}
click("Pick from my bars")
check("picking starts on the first click", RangeCheckPickBar._shown)
local overlays = {}
for _, f in ipairs(frames) do if rawget(f, "target") and f._shown then overlays[f.target.action] = f end end
overlays[2]._scripts.OnClick(overlays[2])
check("clicking a button adds its spell", RangeCheckCharDB.chosenSpells["charge"])
overlays[2]._scripts.OnClick(overlays[2])
check("clicking again removes it", RangeCheckCharDB.chosenSpells["charge"] == nil)
event("PLAYER_REGEN_DISABLED")
check("combat ends picking", overlays[2]._shown, false)

-- macros, however the game reports them
RangeCheckCharDB.spellMode = "all"
for _, mode in ipairs({ "number", "spell", "silent" }) do
  MACRO_MODE = mode
  SLOTS = { [1] = { macro = 1 }, [2] = { macro = 2 }, [3] = { macro = 3 } }
  event("ACTIONBAR_SLOT_CHANGED"); SHIFT = false
  at(50) check(mode .. ": macros out of range", look(1) .. look(2) .. look(3), "redredred")
  at(20) check(mode .. ": macros in range", look(1) .. look(2) .. look(3), "normalnormalnormal")
  SHIFT = true; tick() check(mode .. ": holding Shift switches to Wing Clip", look(2), "red")
  SHIFT = false; at(3) check(mode .. ": macro too close", look(1), "grey 8+")
  RC.Refresh() check(mode .. ": every spell in the macros is listed", listed(), "Concussive Shot, Throw, Wing Clip")
end
MACRO_MODE = "number"

-- learning a spell that a macro already names
UNKNOWN[772] = true; SLOTS = { [1] = { macro = 4 } }; event("ACTIONBAR_SLOT_CHANGED"); RC.Refresh()
check("not learned yet: not listed", listed(), "Charge")
UNKNOWN[772] = nil; event("SPELLS_CHANGED"); RC.Refresh()
check("learned: listed without a reload", listed(), "Charge, Rend")

-- moving a spell is noticed straight away
SLOTS = { [1] = 100 }; event("ACTIONBAR_SLOT_CHANGED"); at(20) check("Charge at 20 yd", look(1), "normal")
SLOTS = { [1] = 285 }; event("ACTIONBAR_SLOT_CHANGED"); at(20) check("swapped for Heroic Strike", look(1), "red")
