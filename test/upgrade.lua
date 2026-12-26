-- settings saved by older versions carry over
local old = { seenEstimateNotice = true, color = { r = 0.1, g = 0.2, b = 1 }, targetOnly = false, style = "dim", arcScale = 1.4 }
start(old, { notches = { { yards = 8, label = "dead zone", on = true } } })
check("your colour becomes My own", RangeCheckDB.colorSet, "own")
check("with the same colour", RangeCheckDB.ownColors.out.b, 1)
check("always on carries over", RangeCheckDB.show, "always")
check("notches carry over", RangeCheckCharDB.notches[1].label, "dead zone")
check("the bar starts automatic", RangeCheckCharDB.barOwn, false)
check("old keys are gone", RangeCheckDB.color == nil and RangeCheckDB.targetOnly == nil)
local function reload(saved)
  RangeCheckDB = saved
  RC.LoadSettings()
  return RangeCheckDB
end
check("combat only carries over", reload({ combatOnly = true, targetOnly = true }).show, "combat")
check("the default stays the default", reload({ targetOnly = true }).show, "target")
check("colour-blind carries over", reload({ colorBlind = true, color = { r = 0.96, g = 0.45, b = 0.08 } }).colorSet, "safe")
check("a second load changes nothing", reload(reload({ color = { r = 0, g = 0, b = 1 } })).colorSet, "own")
