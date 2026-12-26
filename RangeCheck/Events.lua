-- RangeCheck events: starting up, the ten-times-a-second check, and /rangecheck.

local ADDON, RC = ...

local ButtonInRange = RC.ButtonInRange
local ButtonSlot = RC.ButtonSlot
local ButtonSpellId = RC.ButtonSpellId
local ForgetSpells = RC.ForgetSpells
local INDICATOR_INFO = RC.INDICATOR_INFO
local Refresh = RC.Refresh
local ResetEstimate = RC.ResetEstimate
local STYLE_INFO = RC.STYLE_INFO
local ScanButtons = RC.ScanButtons
local SetIndicator = RC.SetIndicator
local SetStyle = RC.SetStyle
local SlotSpell = RC.SlotSpell
local SpellDetails = RC.SpellDetails
local Tick = RC.Tick
local UPDATE_INTERVAL = RC.UPDATE_INTERVAL
local UpdateArc = RC.UpdateArc
local buttons = RC.buttons
local marked = RC.marked
local sense = RC.sense

local db, charDb -- the settings; filled in once the game has loaded them

---------------------------------------------------------------------------
-- Driver
---------------------------------------------------------------------------

local driver = CreateFrame("Frame")
local elapsed = 0
local sinceScan = 0
local SCAN_INTERVAL = 3 -- seconds between looking for newly created bar buttons

driver:RegisterEvent("ADDON_LOADED")
driver:RegisterEvent("PLAYER_LOGIN")
driver:RegisterEvent("PLAYER_REGEN_ENABLED")
driver:RegisterEvent("PLAYER_REGEN_DISABLED")
driver:RegisterEvent("PLAYER_TARGET_CHANGED")
driver:RegisterEvent("SPELLS_CHANGED")
driver:RegisterEvent("UPDATE_MACROS")
driver:RegisterEvent("ACTIONBAR_SLOT_CHANGED")
driver:SetScript("OnEvent", function(self, event, arg1)
    if event == "ADDON_LOADED" and arg1 == ADDON then
        RC.LoadSettings()
        db, charDb = RC.db, RC.charDb
        RC.StartIndicator()
        RC.RegisterPanel()
        Refresh()
    elseif event == "PLAYER_LOGIN" then
        ScanButtons()
        if not db.seenEstimateNotice then
            if C_Timer and C_Timer.After then C_Timer.After(4, RC.ShowNotice) else RC.ShowNotice() end
        end
        self:SetScript("OnUpdate", function(_, e)
            sinceScan = sinceScan + e
            if sinceScan >= SCAN_INTERVAL then
                sinceScan = 0
                ForgetSpells()
                ScanButtons()
            end
            elapsed = elapsed + e
            if elapsed < UPDATE_INTERVAL then return end
            elapsed = 0
            if db.enabled then
                Tick()
            else
                UpdateArc()
            end
        end)
    elseif event == "PLAYER_TARGET_CHANGED" then
        ResetEstimate() -- a new target starts with the band until its first crossing
    elseif event == "SPELLS_CHANGED" or event == "UPDATE_MACROS" or event == "ACTIONBAR_SLOT_CHANGED" then
        ForgetSpells()
    elseif event == "PLAYER_REGEN_DISABLED" then
        RC.CombatStarted()
    elseif event == "PLAYER_REGEN_ENABLED" then
        RC.AfterCombat()
    end
end)

---------------------------------------------------------------------------
-- Slash command: /rangecheck opens the panel, /rangecheck <style> still works.
---------------------------------------------------------------------------

-- For bug reports: what RangeCheck sees right now.
local function PrintDebug()
    local meta = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
    local version = meta and meta(ADDON, "Version") or "?"
    local build, number, _, toc = GetBuildInfo()
    print("|cffff4040RangeCheck|r " .. version .. ", game " .. tostring(build) .. " (" .. tostring(number) .. ", " .. tostring(toc) .. ")")
    print("  buttons " .. db.style .. ", indicator " .. (db.arcEnabled and db.indicator or "off") .. " (" .. db.show ..
        ", bar " .. (charDb.barOwn and charDb.barFar .. "-" .. charDb.barNear or "auto") .. "), distance as " .. db.readout ..
        ", spells " .. charDb.spellMode .. (charDb.markAll and " (mark all)" or "") .. ", " .. #buttons .. " buttons found")
    RC.SenseTarget()
    if not sense.exists then
        print("  no target")
        return
    end
    print("  target: band " .. tostring(sense.min) .. "-" .. tostring(sense.max) .. ", exact " ..
        (sense.exact and string.format("%.1f", sense.exact) or "no") .. (sense.skip and ", skipped" or ""))
    local shown = 0
    for _, button in ipairs(buttons) do
        local inRange = ButtonInRange(button)
        local name, _, minR, maxR = SpellDetails(ButtonSpellId(button))
        if name and shown < 20 and (inRange ~= nil or (maxR or 0) > 0) then
            shown = shown + 1
            local _, isMacro = SlotSpell(ButtonSlot(button))
            print("  " .. name .. (isMacro and " (macro)" or "") .. ": " .. tostring(minR) .. "-" .. tostring(maxR) ..
                " yd, in range: " .. tostring(inRange) .. (marked[button] and ", marked " .. tostring(marked[button]) or ""))
        end
    end
end

SLASH_RANGECHECK1 = "/rangecheck"
SlashCmdList.RANGECHECK = function(msg)
    msg = strlower(strtrim(msg or ""))
    if msg == "nameplate" then msg = "pips" end
    if msg == "on" or msg == "off" then
        RC.SetEnabled(msg == "on")
        print("|cffff4040RangeCheck|r: " .. msg)
    elseif STYLE_INFO[msg] then
        SetStyle(msg)
        print("|cffff4040RangeCheck|r: button style set to " .. msg)
    elseif INDICATOR_INFO[msg] then
        SetIndicator(msg)
        print("|cffff4040RangeCheck|r: range indicator set to " .. INDICATOR_INFO[msg].label)
    elseif msg == "debug" then
        PrintDebug()
    else
        RC.OpenPanel()
    end
end
