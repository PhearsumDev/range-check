-- when the indicator shows, and exact distances for group members
SLOTS = { [1] = 285, [2] = 100, [3] = 2764 }
start()
at(22) check("enemy: shown", colour(), "gold")
TARGET = "corpse"; tick() check("corpse: hidden", colour(), "hidden")
TARGET = "npc"; tick() check("vendor you can't cast on: hidden", colour(), "hidden")
TARGET = "self"; tick() check("yourself: hidden", colour(), "hidden")
TARGET = nil; tick() check("no target: hidden", colour(), "hidden")
TARGET = "friend"; at(17.4) check("group member: the real distance", readout(), "17 yd")
at(33.6) check("group member further away", readout(), "34 yd")
TARGET = "deadfriend"; tick() check("dead group member still shows, for a resurrect", readout(), "34 yd")

TARGET = "enemy"; at(50)
check("marked", look(1), "red")
TARGET = nil; tick()
check("clearing the target clears the buttons", look(1), "normal")

click("Only show with a target", false); tick()
check("always on: says No target", readout(), "No target")
TARGET = "corpse"; tick()
check("always on: a corpse has no distance", readout(), "-- yd")
click("Only show with a target", true)

TARGET = "enemy"; at(22)
click("Only show in combat", true); tick()
check("combat only: hidden out of combat", colour(), "hidden")
check("combat only: buttons still marked", look(1), "red")
COMBAT = true; tick() check("combat only: shown in combat", colour(), "gold")
COMBAT = false

-- hidden answers must never cause an error
click("Only show in combat", false)
issecretvalue = function() return true end
at(22) check("hidden target info: still works", colour(), "gold")
