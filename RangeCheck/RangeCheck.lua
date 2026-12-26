-- RangeCheck: makes out-of-range action buttons obvious.
-- Options live in Esc > Options > AddOns > RangeCheck (or type /rangecheck).
--
-- Button styles:
--   tint   - icon turns your chosen colour      (default)
--   border - coloured glow around the button, icon untouched
--   dim    - icon goes grey and faded
--   range  - icon greyed, spell's max range (yards) shown on the button
--
-- Works with Blizzard's default bars, Dominos, Bartender4 and ElvUI.
--
-- Range arc: a curved bar under your character that fills as you close in on
-- your target. WoW doesn't give addons exact distances to enemies, so the arc
-- uses LibRangeCheck-3.0 (embedded) to narrow the distance down to a band of a
-- few yards, using item, spell and interact range checks. Its colour comes from
-- your action bar spells. Notches mark distances: automatically for the spells
-- on your bars, plus any custom ones you add (saved per character).

local ADDON, RC = ... -- RC is shared between RangeCheck's files

local MEDIA = "Interface\\AddOns\\RangeCheck\\Media\\"
local ICON_PATH = MEDIA .. "icon"
local DOT_PATH = MEDIA .. "dot"
local PREVIEW_ICON = "Interface\\Icons\\Spell_Fire_FlameBolt"
local UPDATE_INTERVAL = 0.1 -- seconds between range checks
local MELEE_RANGE = 5       -- spells that report 0 max range are melee
local MAX_CUSTOM_NOTCHES = 8

local STYLES = { "off", "tint", "border", "dim", "range" }
local STYLE_INFO = {
    off    = { label = "Off",    desc = "Buttons are left alone" },
    tint   = { label = "Tint",   desc = "Icon turns your chosen colour" },
    border = { label = "Border", desc = "Coloured glow around the button" },
    dim    = { label = "Dim",    desc = "Icon greys out and fades" },
    range  = { label = "Range",  desc = "Greyed icon showing the spell's max range" },
}
-- Range indicator styles (drawn in the "Range indicator" section below).
-- When the range indicator shows.
local SHOWS = { "always", "target", "combat" }
local SHOW_INFO = { always = "Always", target = "With a target", combat = "In combat" }
-- Colour sets: "own" is whatever the player picks, kept even while another set is in use.
local COLOR_SETS = { "standard", "safe", "own" }
local COLOR_SET_INFO = { standard = "Standard", safe = "Colour-blind", own = "My own" }
-- The indicator's bar, when it isn't automatic: its max distance (empty) and min distance (full).
local BAR_FAR_MIN, BAR_FAR_MAX, BAR_NEAR_MAX, BAR_SHORTEST = 10, 100, 40, 5
-- How the distance is written.
local READOUTS = { "within", "band", "estimate" }
local READOUT_INFO = { within = "Within 25", band = "20-25", estimate = "~23 (beta)" }
local INDICATORS = { "arc", "gauge", "ring", "pips" }
local INDICATOR_INFO = {
    arc   = { label = "Arc",       desc = "Curved bar under your character" },
    gauge = { label = "Gauge",     desc = "Vertical bar with yard marks" },
    ring  = { label = "Ring",      desc = "Reticle ring that closes as you approach" },
    pips  = { label = "Nameplate", desc = "Chevrons under your target's nameplate" },
}
local DEFAULT_COLOR = { r = 0.9, g = 0.15, b = 0.15 }
local PARTIAL_COLOR = { r = 0.79, g = 0.64, b = 0.36 } -- gold: some spells reach
local FULL_COLOR    = { r = 0.36, g = 0.73, b = 0.39 } -- green: everything reaches
local TRACK_COLOR   = { r = 0.23, g = 0.18, b = 0.13 }
local CUSTOM_COLOR  = { r = 0.95, g = 0.90, b = 0.80 } -- cream: your own notches
local IDLE_COLOR    = { r = 0.62, g = 0.56, b = 0.46 } -- muted: shown with no target
local NEUTRAL_COLOR = { r = 0.62, g = 0.72, b = 0.84 } -- cool grey: nothing on your bars can be checked against the target
local CLOSE_COLOR   = { r = 0.55, g = 0.78, b = 1.00 } -- pale blue: too close (inside a minimum range)
-- out: nothing reaches (and out-of-range buttons); partial: some reach; full: everything reaches.
-- The colour-blind set stays apart with every common kind of colour blindness.
local PALETTES = {
    standard = { out = DEFAULT_COLOR, partial = PARTIAL_COLOR, full = FULL_COLOR },
    safe = { out = { r = 0.96, g = 0.45, b = 0.08 }, partial = { r = 0.95, g = 0.93, b = 0.88 },
             full = { r = 0.16, g = 0.55, b = 0.95 } },
}
local DEFAULT_ARC_POS = { "CENTER", "CENTER", 0, -150 }

-- Default Blizzard bars. Bars that don't exist on this client are skipped.
local BAR_PREFIXES = {
    "ActionButton",
    "MultiBarBottomLeftButton",
    "MultiBarBottomRightButton",
    "MultiBarRightButton",
    "MultiBarLeftButton",
    "MultiBar5Button",
    "MultiBar6Button",
    "MultiBar7Button",
}

local db       -- account-wide settings
local charDb   -- this character's custom notches
local buttons = {}
local marked = {} -- buttons currently shown as out of range
local probes = {} -- range in yards -> true if a spell with that range reaches the target
local arc         -- the range arc

local IsInRange = IsActionInRange or (C_ActionBar and C_ActionBar.IsActionInRange)
local RangeLib = LibStub and LibStub("LibRangeCheck-3.0", true)

---------------------------------------------------------------------------
-- Saved settings
---------------------------------------------------------------------------

local function CopyColor(c) return { r = c.r, g = c.g, b = c.b } end

-- The three colours in use.
local function Colors() return PALETTES[db.colorSet] or db.ownColors end

local function LoadSettings()
    RangeCheckDB = RangeCheckDB or {}
    db = RangeCheckDB
    if db.enabled == nil then db.enabled = true end
    if not STYLE_INFO[db.style] then db.style = "tint" end
    if db.arcEnabled == nil then db.arcEnabled = true end
    db.arcUnlocked = false -- always start locked
    if type(db.arcScale) ~= "number" then db.arcScale = 1 end
    if type(db.arcPos) ~= "table" then db.arcPos = { unpack(DEFAULT_ARC_POS) } end
    if db.autoNotches == nil then db.autoNotches = true end
    if db.notchLabels == nil then db.notchLabels = true end
    if not INDICATOR_INFO[db.indicator] then db.indicator = "arc" end
    -- Up to 1.12.0, when to show it was two switches.
    if not SHOW_INFO[db.show] then
        db.show = (db.combatOnly and "combat") or (db.targetOnly == false and "always") or "target"
    end
    db.targetOnly, db.combatOnly = nil, nil
    if db.markClose == nil then db.markClose = true end
    -- Up to 1.12.0, only the out-of-range colour could be changed.
    if type(db.ownColors) ~= "table" then
        local old = not db.colorBlind and type(db.color) == "table" and type(db.color.r) == "number" and db.color or DEFAULT_COLOR
        db.ownColors = { out = CopyColor(old), partial = CopyColor(PARTIAL_COLOR), full = CopyColor(FULL_COLOR) }
        if not COLOR_SET_INFO[db.colorSet] and
            (math.abs(old.r - DEFAULT_COLOR.r) + math.abs(old.g - DEFAULT_COLOR.g) + math.abs(old.b - DEFAULT_COLOR.b)) > 0.03 then
            db.colorSet = "own"
        end
    end
    if not COLOR_SET_INFO[db.colorSet] then db.colorSet = db.colorBlind and "safe" or "standard" end
    db.color, db.colorBlind = nil, nil
    -- Before 1.12.0 the beta estimate was its own on/off switch.
    if not READOUT_INFO[db.readout] then db.readout = db.estimateBeta and "estimate" or "within" end
    db.estimateYards, db.estimateBeta = nil, nil

    RangeCheckCharDB = RangeCheckCharDB or {}
    charDb = RangeCheckCharDB
    RC.db, RC.charDb = db, charDb
    if type(charDb.notches) ~= "table" then charDb.notches = {} end
    if charDb.spellMode ~= "chosen" then charDb.spellMode = "all" end
    if type(charDb.barFar) ~= "number" or type(charDb.barNear) ~= "number" then
        charDb.barFar, charDb.barNear = 40, 0
        charDb.barOwn = false
    end
    if charDb.markAll == nil then charDb.markAll = false end -- "chosen" mode: still mark every button
    if type(charDb.chosenSpells) ~= "table" then charDb.chosenSpells = {} end
    if type(charDb.chosenSlots) ~= "table" then charDb.chosenSlots = {} end -- picked buttons that hold no spell
end

---------------------------------------------------------------------------
-- Action button helpers
--
-- Supported buttons:
--   * Blizzard's default bars, and Dominos (which builds its buttons from
--     Blizzard's template): the action slot is button.action.
--   * LibActionButton buttons, used by Bartender4 and ElvUI (which has its own
--     copy of the library). These can hold spells, items or macros directly and
--     answer IsInRange() themselves.
---------------------------------------------------------------------------

local LAB_NAMES = { "LibActionButton-1.0", "LibActionButton-1.0-ElvUI" }

-- What the game says about spells and action slots barely changes, but it's needed
-- ten times a second for every button, so it's remembered. ForgetSpells clears it
-- whenever your spells, macros or bars change (and every few seconds regardless).
local spellCache, slotCache = {}, {}
local macroSpellCache = {} -- macro text -> list of spell ids it can cast

local function ForgetSpells()
    wipe(spellCache)
    wipe(slotCache)
    wipe(macroSpellCache) -- a macro can name a spell you've only just learned
end

-- Name, icon and range (min, max) of a spell.
local function SpellDetails(id)
    if not id then return nil end
    local c = spellCache[id]
    if not c then
        if C_Spell and C_Spell.GetSpellInfo then
            local info = C_Spell.GetSpellInfo(id)
            if not info then return nil end
            c = { info.name, info.iconID, info.minRange, info.maxRange }
        elseif GetSpellInfo then
            local name, _, icon, _, minRange, maxRange = GetSpellInfo(id)
            if not name then return nil end
            c = { name, icon, minRange, maxRange }
        else
            return nil
        end
        spellCache[id] = c
    end
    return c[1], c[2], c[3], c[4]
end

local function SpellMaxRange(id)
    local _, _, _, maxRange = SpellDetails(id)
    return maxRange
end

-- What an action slot holds: { has, macro, spell }.
local function SlotInfo(slot)
    local c = slotCache[slot]
    if not c then
        local kind, id = GetActionInfo(slot)
        c = { has = HasAction(slot) and true or false, macro = kind == "macro", spell = kind == "spell" and id or nil }
        slotCache[slot] = c
    end
    return c
end

-- A spell's id from its name, if this character knows it.
local function SpellIdByName(name)
    if C_Spell and C_Spell.GetSpellInfo then
        local info = C_Spell.GetSpellInfo(name)
        return info and info.spellID
    end
    if GetSpellInfo then return (select(7, GetSpellInfo(name))) end
end

---------------------------------------------------------------------------
-- Macros
--
-- The game can tell us which spell a macro casts right now (following its
-- [mod], [@mouseover] etc. conditions), but older clients hand back the macro's
-- number from GetActionInfo and newer ones can hand back the spell instead.
-- RangeCheck accepts either, and as a last resort reads the macro's own
-- /cast lines.
---------------------------------------------------------------------------

local function MacroIndexForSlot(slot, id)
    local text = GetActionText and GetActionText(slot)
    if id and GetMacroInfo then
        local name = GetMacroInfo(id)
        if name and (not text or text == "" or name == text) then return id end
    end
    if text and text ~= "" and GetMacroIndexByName then
        local index = GetMacroIndexByName(text)
        if index and index > 0 then return index end
    end
    return nil
end

-- Clean a spell name taken from a macro line: drop "!" toggles and ranks.
local function MacroSpellName(text)
    return (text:gsub("^[%s!]+", ""):gsub("%s*%(.-%)%s*$", ""):gsub("%s+$", ""))
end

-- Every spell a macro's /cast lines mention, in order, ignoring conditions,
-- "!" toggles, ranks and anything that isn't a known spell (items, slots).
local function ParseMacroSpells(body)
    local cached = macroSpellCache[body]
    if cached then return cached end
    local list, seen = {}, {}
    for line in body:gmatch("[^\r\n]+") do
        local cmd, args = line:match("^%s*/(%a+)%s+(.+)$")
        cmd = cmd and strlower(cmd)
        if cmd == "cast" or cmd == "use" or cmd == "castsequence" or cmd == "castrandom" then
            for rawClause in (args .. ";"):gmatch("([^;]*);") do
                local clause = rawClause:gsub("%b[]", "")
                local parts = { clause }
                if cmd == "castsequence" or cmd == "castrandom" then
                    clause = clause:gsub("reset=%S+", "")
                    parts = {}
                    for part in (clause .. ","):gmatch("([^,]*),") do parts[#parts + 1] = part end
                end
                for _, part in ipairs(parts) do
                    local name = MacroSpellName(part)
                    local id = name ~= "" and not tonumber(name) and SpellIdByName(name)
                    if id and not seen[id] then
                        seen[id] = true
                        list[#list + 1] = id
                    end
                end
            end
        end
    end
    macroSpellCache[body] = list
    return list
end

-- Which spell the macro's lines pick right now, working through its conditions
-- the same way the game does ([mod:shift], [@mouseover,harm] ...).
local function MacroCurrentSpell(body)
    if not SecureCmdOptionParse then return nil end
    for line in body:gmatch("[^\r\n]+") do
        local cmd, args = line:match("^%s*/(%a+)%s+(.+)$")
        cmd = cmd and strlower(cmd)
        if cmd == "cast" or cmd == "use" or cmd == "castsequence" or cmd == "castrandom" then
            local ok, result = pcall(SecureCmdOptionParse, args)
            if ok and type(result) == "string" and result ~= "" then
                if cmd ~= "cast" and cmd ~= "use" then
                    result = result:gsub("reset=%S+", ""):match("^([^,]*)") or ""
                end
                local name = MacroSpellName(result)
                local id = name ~= "" and not tonumber(name) and SpellIdByName(name)
                if id then return id end
            end
        end
    end
    return nil
end

local function MacroSpellsForSlot(slot, id)
    local index = MacroIndexForSlot(slot, id)
    if not index or not GetMacroInfo then return nil, index end
    local _, _, body = GetMacroInfo(index)
    if type(body) ~= "string" then return nil, index end
    return ParseMacroSpells(body), index
end

-- The spell an action slot casts right now. For a macro, that's the branch its
-- conditions pick at this moment: holding Shift switches a [mod:shift] line.
-- Second value: true if the slot holds a macro.
local function SlotSpell(slot)
    if not slot or slot == 0 then return nil end
    local info = SlotInfo(slot)
    if not info.macro then return info.spell, false end
    local _, id = GetActionInfo(slot) -- macros are asked every time: the spell can follow your modifier keys
    local index = MacroIndexForSlot(slot, id)
    local spell = index and GetMacroSpell and GetMacroSpell(index)
    if not spell and id and id ~= index and SpellDetails(id) then
        spell = id -- the client gave us the macro's spell directly
    end
    if not spell and index and GetMacroInfo then
        -- Last resort: read the macro ourselves.
        local _, _, body = GetMacroInfo(index)
        if type(body) == "string" then
            spell = MacroCurrentSpell(body) or ParseMacroSpells(body)[1]
        end
    end
    return spell, true
end

-- Every spell a macro on this slot can cast (nil if it isn't a macro).
local function SlotMacroSpells(slot)
    if not slot or slot == 0 then return nil end
    local kind, id = GetActionInfo(slot)
    if kind ~= "macro" then return nil end
    return (MacroSpellsForSlot(slot, id))
end

-- Is the target within a spell's range? true / false / nil (can't tell).
local function SpellInRangeOfTarget(id)
    if not id or not UnitExists("target") then return nil end
    local ok, r
    if C_Spell and C_Spell.IsSpellInRange then
        ok, r = pcall(C_Spell.IsSpellInRange, id, "target")
    elseif IsSpellInRange then
        local name = SpellDetails(id)
        if not name then return nil end
        ok, r = pcall(IsSpellInRange, name, "target")
    end
    if not ok or r == nil then return nil end
    return r == true or r == 1
end

-- Max range in yards of the spell on this action slot (spells and macros).
local function GetActionMaxRange(slot)
    return SpellMaxRange((SlotSpell(slot)))
end

-- The action slot behind a button, if it has one.
local function ButtonSlot(button)
    if button._state_type ~= nil and type(button.IsInRange) == "function" then
        return button._state_type == "action" and button._state_action or nil
    end
    return button.action
end

local function IsLABButton(button)
    return button._state_type ~= nil and type(button.IsInRange) == "function"
end

-- true = in range, false = out of range, nil = no target / no range check.
local function ButtonInRange(button)
    if not button:IsVisible() then return nil end
    local r
    if IsLABButton(button) then
        if button._state_type == "empty" then return nil end
        local ok, value = pcall(button.IsInRange, button)
        if not ok then return nil end
        r = value
    else
        local slot = button.action
        if not slot or slot == 0 or not IsInRange or not SlotInfo(slot).has then return nil end
        r = IsInRange(slot)
    end
    if r == nil then
        -- A macro the game won't range-check (it can't always tell what a macro
        -- casts): check the macro's spell ourselves.
        local spell, isMacro = SlotSpell(ButtonSlot(button))
        if isMacro then return SpellInRangeOfTarget(spell) end
        return nil
    end
    return r == true or r == 1
end

-- Max range in yards of whatever spell the button holds.
local function ButtonMaxRange(button)
    if IsLABButton(button) then
        local kind, value = button._state_type, button._state_action
        if kind == "action" then return GetActionMaxRange(value) end
        if kind == "spell" then return SpellMaxRange(value) end
        if button.GetSpellId then
            local ok, id = pcall(button.GetSpellId, button)
            if ok then return SpellMaxRange(id) end
        end
        return nil
    end
    return GetActionMaxRange(button.action)
end

-- Does the button's ability need a target in range at all? Shouts, stances,
-- Bloodrage and the like don't, and some clients report them as "in range" of
-- anything, so they're left out of the range indicator's colour.
local ActionHasRangeFn = ActionHasRange or (C_ActionBar and C_ActionBar.HasRangeRequirements)
local SpellHasRangeFn = (C_Spell and C_Spell.SpellHasRange) or SpellHasRange

local ButtonSpellId -- defined below

local function CheckNeedsRange(button)
    local fn, arg
    if IsLABButton(button) then
        local kind, value = button._state_type, button._state_action
        if kind == "action" then
            fn, arg = ActionHasRangeFn, value
        elseif kind == "spell" then
            fn, arg = SpellHasRangeFn, value
        end
    elseif button.action and button.action ~= 0 then
        fn, arg = ActionHasRangeFn, button.action
    end
    if not fn or not arg then return true end -- can't tell: include it
    local ok, has = pcall(fn, arg)
    if not ok or has == true or has == 1 then return true end
    -- Some weapon abilities (Throw, Shoot) report no range requirement because the
    -- range comes from the weapon. A real maximum range still counts; shouts and
    -- stances have none.
    local spell = ButtonSpellId(button)
    if spell and SpellHasRangeFn then
        local ok2, spellHas = pcall(SpellHasRangeFn, spell)
        if ok2 and (spellHas == true or spellHas == 1) then return true end
    end
    local maxRange = ButtonMaxRange(button)
    return maxRange ~= nil and maxRange > 0
end

local function ButtonNeedsRange(button)
    local slot = ButtonSlot(button)
    local info = slot and slot ~= 0 and SlotInfo(slot)
    if not info or info.macro then return CheckNeedsRange(button) end
    if info.needs == nil then info.needs = CheckNeedsRange(button) end
    return info.needs
end

-- The spell a button holds, as an id (spells and spell macros; nil for items etc.).
function ButtonSpellId(button)
    if IsLABButton(button) then
        local kind, value = button._state_type, button._state_action
        if kind == "spell" then return value end
        if kind ~= "action" then
            if button.GetSpellId then
                local ok, id = pcall(button.GetSpellId, button)
                if ok then return id end
            end
            return nil
        end
        button = { action = value } -- an action slot: fall through to the slot lookup
    end
    return (SlotSpell(button.action))
end

-- "Only spells I choose": the list is kept by lower-case spell name, so every
-- rank of a spell (each its own id in Classic-style clients) counts as one.
local function SpellKey(name) return name and strlower(name) or nil end

-- Where a button sits, for picked buttons that hold no spell (items, odd macros).
local function ButtonPositionKey(button)
    if IsLABButton(button) then
        if button._state_type == "action" then return "slot:" .. tostring(button._state_action) end
        local name = button:GetName()
        return name and ("button:" .. name) or nil
    end
    if button.action and button.action ~= 0 then return "slot:" .. button.action end
    return nil
end

local function ButtonChosen(button)
    local name = SpellDetails(ButtonSpellId(button))
    if name and charDb.chosenSpells[SpellKey(name)] then return true end
    local pos = ButtonPositionKey(button)
    return pos ~= nil and charDb.chosenSlots[pos] == true
end

local function ButtonCounts(button)
    if charDb.spellMode ~= "chosen" then return true end
    return ButtonChosen(button)
end

-- What the button's own addon thinks: usable / not enough mana.
local function ButtonUsable(button)
    if IsLABButton(button) and button.IsUsable then
        local ok, usable, noMana = pcall(button.IsUsable, button)
        if ok then return usable, noMana end
    elseif button.action and button.action ~= 0 then
        return IsUsableAction(button.action)
    end
    return true, false
end

---------------------------------------------------------------------------
-- Button marking
--
-- Every bar addon recolours its icons on its own schedule (usable, no mana,
-- its own range colouring). RangeCheck hooks each icon's SetVertexColor and
-- SetDesaturated: when the owning addon changes them, RangeCheck remembers
-- what it asked for and puts its own marker straight back on top. When the
-- target comes back into range, the owner's last colour is restored exactly,
-- so custom colours (ElvUI's, for example) survive.
---------------------------------------------------------------------------

local applying = false -- true while RangeCheck itself is changing an icon
local MarkButton       -- defined below

-- Extra border texture and range text for a button-sized frame.
local function MakeDecor(frame, icon, size)
    local d = { icon = icon }

    d.border = frame:CreateTexture(nil, "OVERLAY")
    d.border:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
    d.border:SetBlendMode("ADD")
    d.border:SetPoint("CENTER", frame, "CENTER")
    d.border:SetSize(size * 1.75, size * 1.75)
    d.border:Hide()

    d.text = frame:CreateFontString(nil, "OVERLAY")
    d.text:SetFont(STANDARD_TEXT_FONT, math.max(10, math.floor(size * 0.42)), "THICKOUTLINE")
    d.text:SetPoint("CENTER", frame, "CENTER", 0, 0)
    d.text:Hide()

    return d
end

local function Decor(button)
    if button.RangeCheck then return button.RangeCheck end

    local name = button:GetName()
    local icon = button.icon or (name and _G[name .. "Icon"])
    local size = button:GetHeight()
    local d = MakeDecor(button, icon, (size and size > 0) and size or 36)
    d.owner = { known = false, r = 1, g = 1, b = 1, a = 1, desat = false }

    if icon then
        hooksecurefunc(icon, "SetVertexColor", function(_, r, g, b, a)
            if applying then return end
            local o = d.owner
            o.known, o.r, o.g, o.b, o.a = true, r or 1, g or 1, b or 1, a or 1
            if marked[button] then MarkButton(button) end
        end)
        hooksecurefunc(icon, "SetDesaturated", function(_, on)
            if applying then return end
            d.owner.desat = on and true or false
            if marked[button] then MarkButton(button) end
        end)
    end

    button.RangeCheck = d
    return d
end

-- Undo RangeCheck's marker, restoring what the owning addon last set.
local function ClearDecor(d, button)
    applying = true
    d.border:Hide()
    d.text:Hide()
    local icon = d.icon
    if icon then
        local o = d.owner
        icon:SetAlpha(1)
        icon:SetDesaturated(o and o.desat or false)
        if o and o.known then
            icon:SetVertexColor(o.r, o.g, o.b, o.a)
        elseif button then
            -- Owner hasn't recoloured since we started watching: work it out.
            local usable, noMana = ButtonUsable(button)
            if usable then
                icon:SetVertexColor(1, 1, 1)
            elseif noMana then
                icon:SetVertexColor(0.5, 0.5, 1)
            else
                icon:SetVertexColor(0.4, 0.4, 0.4)
            end
        else
            icon:SetVertexColor(1, 1, 1)
        end
    end
    applying = false
end

-- closeRange: set when you're too close, to the spell's minimum range in yards.
-- style: which look to draw; the player's choice unless given.
local function ApplyOutOfRange(d, yards, closeRange, style)
    if not d.icon then return end
    applying = true
    style = style or db.style
    local c = Colors().out
    if closeRange then
        -- Too close is its own thing: quiet grey with the range it starts working at,
        -- so the out-of-range colour only ever means "too far".
        d.border:Hide()
        d.icon:SetAlpha(1)
        d.icon:SetDesaturated(true)
        d.icon:SetVertexColor(0.55, 0.55, 0.55)
        d.text:SetTextColor(CLOSE_COLOR.r, CLOSE_COLOR.g, CLOSE_COLOR.b)
        d.text:SetText(closeRange .. "+")
        d.text:Show()

    elseif style == "tint" then
        d.icon:SetVertexColor(c.r, c.g, c.b)

    elseif style == "border" then
        d.border:SetVertexColor(c.r, c.g, c.b)
        d.border:Show()

    elseif style == "dim" then
        d.icon:SetDesaturated(true)
        d.icon:SetAlpha(0.35)

    elseif style == "range" then
        d.icon:SetDesaturated(true)
        d.icon:SetVertexColor(0.6, 0.6, 0.6)
        d.text:SetTextColor(c.r, c.g, c.b)
        d.text:SetText((yards and yards > 0) and tostring(yards) or "OOR")
        d.text:Show()
    end
    applying = false
end

local function RestoreButton(button)
    ClearDecor(Decor(button), button)
end

-- marked[button] is "far", or the minimum range in yards when you're too close.
function MarkButton(button)
    local mark = marked[button]
    if type(mark) == "number" then
        ApplyOutOfRange(Decor(button), nil, mark)
    else
        ApplyOutOfRange(Decor(button), db.style == "range" and ButtonMaxRange(button) or nil)
    end
end

local function ResetAll()
    for button in pairs(marked) do RestoreButton(button) end
    wipe(marked)
end

---------------------------------------------------------------------------
-- Finding buttons. Bar addons can create buttons late (or when you add a
-- bar), so this runs at login and then every few seconds; it's cheap.
---------------------------------------------------------------------------

local known = {} -- button -> true, for de-duplication

local function AddButton(button)
    if not button or known[button] or type(button) ~= "table" or not button.IsVisible then return end
    known[button] = true
    buttons[#buttons + 1] = button
    Decor(button) -- start watching its icon straight away
end

local function ScanButtons()
    -- Blizzard's default bars (hidden ones are skipped at check time)
    for _, prefix in ipairs(BAR_PREFIXES) do
        for i = 1, 12 do AddButton(_G[prefix .. i]) end
    end

    -- Dominos
    local dominos = _G.Dominos
    if dominos and dominos.ActionButtons and type(dominos.ActionButtons.buttons) == "table" then
        for button in pairs(dominos.ActionButtons.buttons) do AddButton(button) end
    end
    for i = 1, 168 do AddButton(_G["DominosActionButton" .. i]) end

    -- Bartender4 and ElvUI (LibActionButton)
    if LibStub then
        for _, libName in ipairs(LAB_NAMES) do
            local lab = LibStub(libName, true)
            if lab and lab.GetAllButtons then
                for button in pairs(lab:GetAllButtons()) do AddButton(button) end
            end
        end
    end
end

---------------------------------------------------------------------------
-- Range indicator
--
-- One movable frame that can be drawn four ways (picked in the options):
--   arc   - curved bar under your character, fills left to right
--   gauge - vertical bar with yard marks beside it, fills upwards
--   ring  - reticle ring that closes clockwise as you approach
--   pips  - five chevrons under your target's nameplate
-- All four share the same fill (0 = far away, 1 = point blank), colour,
-- distance text and notches; each style only decides how to draw them.
---------------------------------------------------------------------------

local CHEVRON_PATH = MEDIA .. "chevron"
local MAX_TICKS = 20

local function Lerp(a, b, k) return a + (b - a) * k end

local function NewTick(layer, w, h)
    local t = layer:CreateTexture(nil, "OVERLAY")
    t:SetColorTexture(1, 1, 1, 1)
    t:SetSize(w, h)
    t:Hide()
    t.label = layer:CreateFontString(nil, "OVERLAY")
    t.label:SetFont(STANDARD_TEXT_FONT, 10, "OUTLINE")
    t.label:Hide()
    return t
end

local function ShowTickLabel(t, label, color, point, rel, relPoint, x, y)
    if db.notchLabels and label then
        t.label:ClearAllPoints()
        t.label:SetPoint(point, rel, relPoint, x, y)
        t.label:SetTextColor(color.r, color.g, color.b)
        t.label:SetText(label)
        t.label:Show()
    else
        t.label:Hide()
    end
end

local function NewDot(layer, size, sublevel)
    local t = layer:CreateTexture(nil, "ARTWORK", nil, sublevel or 1)
    t:SetTexture(DOT_PATH)
    t:SetSize(size, size)
    return t
end

local Styles = {}

-- Pre-rendered artwork (Media/*.tga, drawn at 2x and tinted in game).
local TEX = {
    arcTrack = MEDIA .. "arc_track", arcFill = MEDIA .. "arc_fill",
    arcSheen = MEDIA .. "arc_sheen", arcGlow = MEDIA .. "arc_glow", arcMask = MEDIA .. "arc_mask",
    gaugeTrack = MEDIA .. "gauge_track", gaugeFill = MEDIA .. "gauge_fill",
    gaugeSheen = MEDIA .. "gauge_sheen", gaugeGlow = MEDIA .. "gauge_glow",
    ringTrack = MEDIA .. "ring_track", ringFill = MEDIA .. "ring_fill",
    ringSheen = MEDIA .. "ring_sheen", ringGlow = MEDIA .. "ring_glow",
    glow = MEDIA .. "glow", diamond = MEDIA .. "diamond",
}
local BG = { r = 0.09, g = 0.07, b = 0.05 } -- what unreached notches fade towards

-- Distance text: a big number with a small "yd", soft shadow instead of a thick outline.
local function SetIndicatorFont(f, size, outline)
    for _, fs in ipairs({ f.text, f.unit, f.prefix }) do
        local s = (fs ~= f.text) and math.max(9, math.floor(size * 0.55 + 0.5)) or size
        fs:SetFont(STANDARD_TEXT_FONT, s, outline or "")
        if outline then
            fs:SetShadowOffset(0, 0)
        else
            fs:SetShadowOffset(1, -1)
            fs:SetShadowColor(0, 0, 0, 0.9)
        end
    end
end

-- Usual layout: the small "yd" follows the number. (The gauge reverses this.)
-- Call it once the number has let go of its old place: the gauge hangs the number off
-- the "yd", and the game refuses to hang two things off each other.
local function UnitAfterText(f)
    f.unit:ClearAllPoints()
    f.unit:SetPoint("BOTTOMLEFT", f.text, "BOTTOMRIGHT", 2, 2)
end

-- Centre "within 25 yd" as a whole, not just the number in the middle of it.
local function CentreText(f, y)
    local left = f.prefix:IsShown() and (f.prefix:GetStringWidth() + 4) or 0
    local right = f.unit:IsShown() and (f.unit:GetStringWidth() + 2) or 0
    f.text:ClearAllPoints()
    f.text:SetPoint("CENTER", f, "TOP", (left - right) / 2, y)
end

local function Art(layer, path, sublevel, w, h, blend)
    local t = layer:CreateTexture(nil, "ARTWORK", nil, sublevel)
    t:SetTexture(path)
    t:SetSize(w, h)
    if blend then t:SetBlendMode(blend) end
    return t
end

-- Glowing head that marks the end of the fill.
local function MakeHead(layer)
    local halo = Art(layer, TEX.glow, 4, 30, 30)
    local core = Art(layer, TEX.glow, 5, 14, 14, "ADD")
    halo:Hide()
    core:Hide()
    return halo, core
end

local function PlaceHead(halo, core, f, x, y, r, g, b, show)
    if not show then
        halo:Hide()
        core:Hide()
        return
    end
    halo:ClearAllPoints()
    halo:SetPoint("CENTER", f, "TOP", x, y)
    core:ClearAllPoints()
    core:SetPoint("CENTER", f, "TOP", x, y)
    halo:SetVertexColor(r, g, b, 0.85)
    core:SetVertexColor(r + (1 - r) * 0.6, g + (1 - g) * 0.6, b + (1 - b) * 0.6, 1)
    halo:Show()
    core:Show()
end

-- Diamond notch marker with a small shadowed label.
local function NewDiamond(layer)
    local t = layer:CreateTexture(nil, "OVERLAY", nil, 2)
    t:SetTexture(TEX.diamond)
    t:SetSize(10, 10)
    t:Hide()
    t.label = layer:CreateFontString(nil, "OVERLAY")
    t.label:SetFont(STANDARD_TEXT_FONT, 9, "")
    t.label:SetShadowOffset(1, -1)
    t.label:SetShadowColor(0, 0, 0, 1)
    t.label:Hide()
    return t
end

-- Notches you've reached are full colour; ones you haven't are dimmed.
local function NotchColor(f, fill, color)
    if fill <= f.goal + 0.001 then return color.r, color.g, color.b end
    return Lerp(color.r, BG.r, 0.45), Lerp(color.g, BG.g, 0.45), Lerp(color.b, BG.b, 0.45)
end

local function ShowDiamond(f, t, fill, color, label, x, y, labelPoint, lx, ly)
    local r, g, b = NotchColor(f, fill, color)
    t:ClearAllPoints()
    t:SetPoint("CENTER", f, "TOP", x, y)
    t:SetVertexColor(r, g, b, 1)
    if t.SetRotation then t:SetRotation(0) end
    ShowTickLabel(t, label, { r = r, g = g, b = b }, labelPoint, f, "TOP", lx, ly)
end

----- Arc -----------------------------------------------------------------
-- Track, fill, sheen and glow are full-arc textures. A half-plane mask rotated
-- about the arc's centre reveals the fill from the left end up to the current
-- distance, so the edge stays clean at any fill. Clients without mask support
-- fall back to drawing the fill with dots.

local ARC_RADIUS, ARC_THICKNESS = 80, 12
local ARC_START, ARC_SWEEP = 160, 140 -- degrees; lower-left round to lower-right
local ARC_DOTS, ARC_TOP = 80, 20      -- arc centre sits ARC_TOP above the frame's top

local function ArcXY(f, radius)
    local a = math.rad(ARC_START - ARC_SWEEP * f)
    return radius * math.cos(a), ARC_TOP - radius * math.sin(a)
end

-- Ends: where the preview writes the bar's max and min distance (x, y from the frame's top).
Styles.arc = {
    Ends = function()
        local x1, y1 = ArcXY(0, ARC_RADIUS)
        local x2, y2 = ArcXY(1, ARC_RADIUS)
        return x1, y1 + 15, x2, y2 + 15
    end,
    width = ARC_RADIUS * 2 + 40, height = 110, splitUnit = true,
    Build = function(f, layer)
        local function arcArt(path, sublevel, blend)
            local t = Art(layer, path, sublevel, 256, 128, blend)
            t:SetPoint("TOPLEFT", f, "TOP", -128, ARC_TOP + 16) -- arc centre is 16px below the art's top
            return t
        end
        layer.track = arcArt(TEX.arcTrack, 0)
        layer.glowTex = arcArt(TEX.arcGlow, 1)
        layer.fillTex = arcArt(TEX.arcFill, 2)
        layer.sheen = arcArt(TEX.arcSheen, 3, "ADD")

        local ok = pcall(function()
            local m = layer:CreateMaskTexture()
            m:SetTexture(TEX.arcMask, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
            m:SetSize(256, 256)
            m:SetPoint("CENTER", f, "TOP", 0, ARC_TOP)
            for _, t in ipairs({ layer.glowTex, layer.fillTex, layer.sheen }) do t:AddMaskTexture(m) end
            if not m.SetRotation then error("no mask rotation") end
            layer.mask = m
        end)

        if not ok then
            -- Fallback: dots along the arc, as in earlier versions.
            layer.mask = nil
            layer.glowTex:Hide()
            layer.fillTex:Hide()
            layer.sheen:Hide()
            layer.dots = {}
            for i = 1, ARC_DOTS do
                local pos = (i - 1) / (ARC_DOTS - 1)
                local x, y = ArcXY(pos, ARC_RADIUS)
                local dot = NewDot(layer, ARC_THICKNESS - 3, 2)
                dot:SetPoint("CENTER", f, "TOP", x, y)
                dot.pos = pos
                dot:Hide()
                layer.dots[i] = dot
            end
        end

        layer.halo, layer.core = MakeHead(layer)
        layer.ticks = {}
        for i = 1, MAX_TICKS do layer.ticks[i] = NewDiamond(layer) end
    end,
    PlaceText = function(f)
        SetIndicatorFont(f, 20)
        CentreText(f, ARC_TOP - ARC_RADIUS + 38) -- inside the curve
        UnitAfterText(f)
    end,
    Render = function(f, layer, cur, r, g, b)
        local empty = cur <= 0
        local c = math.max(0, math.min(1, cur))
        if layer.mask then
            layer.mask:SetRotation(-math.rad(ARC_START - ARC_SWEEP * c))
            layer.fillTex:SetVertexColor(r, g, b, 1)
            layer.glowTex:SetVertexColor(r, g, b, 0.55)
            layer.sheen:SetVertexColor(1, 1, 1, 0.35)
            layer.fillTex:SetShown(not empty)
            layer.glowTex:SetShown(not empty)
            layer.sheen:SetShown(not empty)
        else
            for i = 1, ARC_DOTS do
                local t = layer.dots[i]
                if not empty and t.pos <= c + 0.001 then
                    t:SetVertexColor(r, g, b)
                    t:Show()
                else
                    t:Hide()
                end
            end
        end
        local x, y = ArcXY(c, ARC_RADIUS)
        PlaceHead(layer.halo, layer.core, f, x, y, r, g, b, not empty)
    end,
    Tick = function(f, t, fill, color, label)
        local x, y = ArcXY(fill, ARC_RADIUS + ARC_THICKNESS / 2 + 6)
        local lx, ly = ArcXY(fill, ARC_RADIUS + ARC_THICKNESS / 2 + 19)
        ShowDiamond(f, t, fill, color, label, x, y, "CENTER", lx, ly)
    end,
}

----- Gauge ---------------------------------------------------------------
-- Vertical pill. The art is 64 x 256 with the bar on rows 48..208 (160 long,
-- caps included); the fill is the same art cropped from the bottom up.

local GAUGE_BOTTOM, GAUGE_LENGTH = 26, 148 -- bottom cap centre above the frame's bottom; cap-to-cap length
local GAUGE_ART_BOTTOM = GAUGE_BOTTOM - 6 - 48 -- art's bottom edge, relative to the frame's bottom

Styles.gauge = {
    Ends = function(f)
        local bottom = GAUGE_BOTTOM - f:GetHeight()
        return 0, bottom - 16, 0, bottom + GAUGE_LENGTH + 16
    end,
    width = 150, height = 200, splitUnit = true,
    Build = function(f, layer)
        local function gaugeArt(path, sublevel, blend)
            local t = Art(layer, path, sublevel, 64, 256, blend)
            t:SetPoint("BOTTOM", f, "BOTTOM", 0, GAUGE_ART_BOTTOM)
            return t
        end
        layer.track = gaugeArt(TEX.gaugeTrack, 0)
        layer.glowTex = gaugeArt(TEX.gaugeGlow, 1)
        layer.fillTex = gaugeArt(TEX.gaugeFill, 2)
        layer.sheen = gaugeArt(TEX.gaugeSheen, 3, "ADD")
        layer.halo, layer.core = MakeHead(layer)
        layer.ticks = {}
        for i = 1, MAX_TICKS do layer.ticks[i] = NewDiamond(layer) end
    end,
    PlaceText = function(f) SetIndicatorFont(f, 16) end, -- position rides with the fill, see Render
    Render = function(f, layer, cur, r, g, b)
        local empty = cur <= 0
        local c = math.max(0, math.min(1, cur))
        local filled = 12 + c * GAUGE_LENGTH          -- visible bar height, caps included
        local top = 208 - filled                      -- first visible row of the art
        for _, t in ipairs({ layer.glowTex, layer.fillTex, layer.sheen }) do
            -- the glow is cut a little lower so its straight edge hides under the head
            local row = (t == layer.glowTex) and math.min(208, top + 8) or top
            t:SetTexCoord(0, 1, row / 256, 1)
            t:SetHeight(256 - row)
            t:SetShown(not empty)
        end
        layer.fillTex:SetVertexColor(r, g, b, 1)
        layer.glowTex:SetVertexColor(r, g, b, 0.55)
        layer.sheen:SetVertexColor(1, 1, 1, 0.35)
        local headY = GAUGE_BOTTOM + c * GAUGE_LENGTH -- relative to the frame's bottom
        PlaceHead(layer.halo, layer.core, f, 0, headY - f:GetHeight(), r, g, b, not empty)
        -- Keep the whole label left of the bar: "yd" pinned next to the bar, number before it.
        local labelY = empty and GAUGE_BOTTOM or headY
        f.text:ClearAllPoints()
        f.unit:ClearAllPoints()
        if f.unit:IsShown() then
            f.unit:SetPoint("RIGHT", f, "BOTTOM", -16, labelY - 2)
            f.text:SetPoint("BOTTOMRIGHT", f.unit, "BOTTOMLEFT", -2, -2)
        else
            f.text:SetPoint("RIGHT", f, "BOTTOM", -16, labelY)
        end
    end,
    Tick = function(f, t, fill, color, label)
        local y = GAUGE_BOTTOM + fill * GAUGE_LENGTH - f:GetHeight()
        local r, g, b = NotchColor(f, fill, color)
        t:ClearAllPoints()
        t:SetPoint("CENTER", f, "TOP", 16, y)
        t:SetVertexColor(r, g, b, 1)
        ShowTickLabel(t, label, { r = r, g = g, b = b }, "LEFT", f, "TOP", 25, y)
    end,
}

----- Ring ----------------------------------------------------------------
-- Five pre-drawn segments (one piece of art rotated by 72 degrees each). They
-- light up clockwise from the top, each fading in as you close the distance.

local RING_RADIUS, RING_SEGMENTS = 52, 5
local RING_CENTRE_Y = -88 -- below the frame's top

local function RingXY(pos, radius)
    local a = math.rad(pos * 360) -- clockwise from the top
    return radius * math.sin(a), RING_CENTRE_Y + radius * math.cos(a)
end

Styles.ring = {
    Ends = function() -- it starts and finishes at the top
        return 16, RING_CENTRE_Y + RING_RADIUS - 18, -16, RING_CENTRE_Y + RING_RADIUS - 18
    end,
    width = 190, height = 200, splitUnit = true,
    Build = function(f, layer)
        layer.segments = {}
        for i = 1, RING_SEGMENTS do
            local rot = -math.rad((i - 1) * 360 / RING_SEGMENTS)
            local seg = {}
            for key, spec in pairs({ track = { TEX.ringTrack, 0 }, glow = { TEX.ringGlow, 1 },
                                     fill = { TEX.ringFill, 2 }, sheen = { TEX.ringSheen, 3, "ADD" } }) do
                local t = Art(layer, spec[1], spec[2], 128, 128, spec[3])
                t:SetPoint("CENTER", f, "TOP", 0, RING_CENTRE_Y)
                if t.SetRotation then t:SetRotation(rot) end
                seg[key] = t
            end
            layer.segments[i] = seg
        end
        -- crosshair marks and centre dot, like the addon icon
        for _, pos in ipairs({ 0, 0.25, 0.5, 0.75 }) do
            local x, y = RingXY(pos, RING_RADIUS + 22)
            local mark = layer:CreateTexture(nil, "ARTWORK")
            mark:SetColorTexture(PARTIAL_COLOR.r, PARTIAL_COLOR.g, PARTIAL_COLOR.b, 0.9)
            if pos == 0 or pos == 0.5 then mark:SetSize(3, 10) else mark:SetSize(10, 3) end
            mark:SetPoint("CENTER", f, "TOP", x, y)
        end
        local centre = NewDot(layer, 10, 3)
        centre:SetPoint("CENTER", f, "TOP", 0, RING_CENTRE_Y)
        centre:SetVertexColor(CUSTOM_COLOR.r, CUSTOM_COLOR.g, CUSTOM_COLOR.b)
        layer.ticks = {}
        for i = 1, MAX_TICKS do layer.ticks[i] = NewDiamond(layer) end
    end,
    PlaceText = function(f)
        SetIndicatorFont(f, 18)
        CentreText(f, RING_CENTRE_Y - RING_RADIUS - 44)
        UnitAfterText(f)
    end,
    Render = function(f, layer, cur, r, g, b)
        local c = math.max(0, math.min(1, cur))
        for i, seg in ipairs(layer.segments) do
            -- how lit this segment is: 0 before you reach it, 1 once you're past it
            local lit = (cur <= 0) and 0 or math.max(0, math.min(1, c * RING_SEGMENTS - (i - 1)))
            if i == 1 and cur > 0 then lit = math.max(lit, 0.35) end -- always show a sliver
            seg.fill:SetVertexColor(r, g, b, lit)
            seg.glow:SetVertexColor(r, g, b, 0.5 * lit)
            seg.sheen:SetVertexColor(1, 1, 1, 0.35 * lit)
        end
    end,
    Tick = function(f, t, fill, color, label)
        local x, y = RingXY(fill, RING_RADIUS + 12)
        local lx, ly = RingXY(fill, RING_RADIUS + 36)
        ShowDiamond(f, t, fill, color, label, x, y, "CENTER", lx, ly)
    end,
}

----- Nameplate pips ------------------------------------------------------

local PIP_COUNT, PIP_SPACING, PIP_ROW_Y = 5, 24, -14
local PIP_LINE_Y, PIP_LINE_WIDTH = -30, 120

Styles.pips = {
    Ends = function()
        return -PIP_LINE_WIDTH / 2 - 12, PIP_LINE_Y, PIP_LINE_WIDTH / 2 + 12, PIP_LINE_Y
    end,
    width = 180, height = 56,
    Build = function(f, layer)
        layer.pips = {}
        for i = 1, PIP_COUNT do
            local t = layer:CreateTexture(nil, "ARTWORK")
            t:SetTexture(CHEVRON_PATH)
            t:SetSize(18, 18)
            t:SetPoint("CENTER", f, "TOP", (i - (PIP_COUNT + 1) / 2) * PIP_SPACING, PIP_ROW_Y)
            layer.pips[i] = t
        end
        local line = layer:CreateTexture(nil, "ARTWORK")
        line:SetColorTexture(TRACK_COLOR.r, TRACK_COLOR.g, TRACK_COLOR.b, 1)
        line:SetSize(PIP_LINE_WIDTH, 2)
        line:SetPoint("CENTER", f, "TOP", 0, PIP_LINE_Y)
        layer.ticks = {}
        for i = 1, MAX_TICKS do
            local t = NewTick(layer, 2, 8)
            t.label:SetFont(STANDARD_TEXT_FONT, 9, "OUTLINE")
            layer.ticks[i] = t
        end
    end,
    PlaceText = function(f)
        SetIndicatorFont(f, 12, "OUTLINE")
        f.text:ClearAllPoints()
        f.text:SetPoint("LEFT", f, "TOP", (PIP_COUNT / 2) * PIP_SPACING + 8, PIP_ROW_Y)
        UnitAfterText(f)
    end,
    Render = function(f, layer, cur, r, g, b)
        local lit = (cur <= 0) and 0 or math.max(1, math.min(PIP_COUNT, math.floor(cur * PIP_COUNT + 0.5)))
        for i = 1, PIP_COUNT do
            if i <= lit then
                layer.pips[i]:SetVertexColor(r, g, b)
            else
                layer.pips[i]:SetVertexColor(TRACK_COLOR.r, TRACK_COLOR.g, TRACK_COLOR.b)
            end
        end
    end,
    Tick = function(f, t, fill, color, label)
        t:ClearAllPoints()
        t:SetPoint("CENTER", f, "TOP", -PIP_LINE_WIDTH / 2 + fill * PIP_LINE_WIDTH, PIP_LINE_Y)
        if t.SetRotation then t:SetRotation(0) end
        ShowTickLabel(t, label, color, "TOP", t, "BOTTOM", 0, -2)
    end,
}

----- The shared frame -----------------------------------------------------

local function ActiveStyle() return Styles[db.indicator] or Styles.arc end

-- The on-screen indicator, or (with a parent) the preview in the options.
local function CreateIndicator(parent)
    local f = CreateFrame("Frame", nil, parent or UIParent)
    if not parent then
        f:SetFrameStrata("LOW")
        f:SetMovable(true)
        f:SetClampedToScreen(true)
        f:RegisterForDrag("LeftButton")
        f:EnableMouse(false)
    end
    f:SetAlpha(0)

    f.bg = f:CreateTexture(nil, "BACKGROUND")
    f.bg:SetAllPoints()
    f.bg:SetColorTexture(0, 0, 0, 0.45)
    f.bg:Hide()

    f.text = f:CreateFontString(nil, "OVERLAY")
    f.text:SetFont(STANDARD_TEXT_FONT, 12, "OUTLINE")
    f.unit = f:CreateFontString(nil, "OVERLAY") -- the small "yd" after the number
    f.unit:SetFont(STANDARD_TEXT_FONT, 11, "")
    f.unit:SetPoint("BOTTOMLEFT", f.text, "BOTTOMRIGHT", 2, 2)
    f.unit:Hide()
    f.prefix = f:CreateFontString(nil, "OVERLAY") -- the small "within" before the number
    f.prefix:SetFont(STANDARD_TEXT_FONT, 11, "")
    f.prefix:SetPoint("BOTTOMRIGHT", f.text, "BOTTOMLEFT", -4, 2)
    f.prefix:Hide()

    -- Each style draws into its own layer; only the chosen one is shown.
    f.layers = {}
    for _, key in ipairs(INDICATORS) do
        local layer = CreateFrame("Frame", nil, f)
        layer:SetAllPoints()
        layer:Hide()
        Styles[key].Build(f, layer)
        f.layers[key] = layer
    end

    -- Displayed values ease towards targets so the fill slides instead of jumping.
    f.cur, f.goal = 0, 0
    f.alpha, f.goalAlpha = 0, 0
    f.r, f.g, f.b = DEFAULT_COLOR.r, DEFAULT_COLOR.g, DEFAULT_COLOR.b
    f.goalR, f.goalG, f.goalB = f.r, f.g, f.b

    if not parent then
        f:SetScript("OnDragStart", function(self) self:StartMoving() end)
        f:SetScript("OnDragStop", function(self)
            self:StopMovingOrSizing()
            local point, _, relPoint, x, y = self:GetPoint()
            db.arcPos = { point, relPoint, x, y }
        end)
    end

    f:SetScript("OnUpdate", function(self, dt)
        local k = math.min(1, dt * 8)
        self.cur = Lerp(self.cur, self.goal, k)
        self.r = Lerp(self.r, self.goalR, k)
        self.g = Lerp(self.g, self.goalG, k)
        self.b = Lerp(self.b, self.goalB, k)
        self.alpha = Lerp(self.alpha, self.goalAlpha, math.min(1, dt * 6))
        if self.goalAlpha == 0 and self.alpha < 0.01 then
            -- Fully faded out: skip the redraw until there's a target again.
            self.alpha = 0
            self:SetAlpha(0)
            return
        end
        self:SetAlpha(self.alpha)
        ActiveStyle().Render(self, self.layers[db.indicator] or self.layers.arc, self.cur, self.r, self.g, self.b)
        -- the number is close to white so it reads over anything; the small words keep the colour
        self.text:SetTextColor(Lerp(self.r, 1, 0.85), Lerp(self.g, 1, 0.85), Lerp(self.b, 1, 0.85))
        local tr, tg, tb = Lerp(self.r, 1, 0.35), Lerp(self.g, 1, 0.35), Lerp(self.b, 1, 0.35)
        self.unit:SetTextColor(tr, tg, tb)
        self.prefix:SetTextColor(tr, tg, tb)
    end)

    return f
end

local function HideTicks(f, from)
    local layer = f.layers[db.indicator] or f.layers.arc
    for i = from, MAX_TICKS do
        layer.ticks[i]:Hide()
        layer.ticks[i].label:Hide()
    end
end

-- Show the chosen style's layer and size the frame to it.
local function ApplyIndicatorStyle(f)
    for key, layer in pairs(f.layers) do
        layer:SetShown(key == db.indicator)
    end
    local style = ActiveStyle()
    f:SetSize(style.width, style.height)
    style.PlaceText(f)
    f.label = nil -- lay the text out again for this style
    HideTicks(f, 1)
end

local function PlaceArc()
    local p = db.arcPos
    arc:ClearAllPoints()
    arc:SetPoint(p[1], UIParent, p[2], p[3], p[4])
    arc:SetScale(db.arcScale)
    arc.plate = nil
end

-- Nameplate style: sit under the target's nameplate when there is one,
-- otherwise use the saved position.
local function AnchorToNameplate()
    local plate
    if db.indicator == "pips" and not db.arcUnlocked and C_NamePlate and C_NamePlate.GetNamePlateForUnit then
        local ok, np = pcall(C_NamePlate.GetNamePlateForUnit, "target")
        if ok and np and not (np.IsForbidden and np:IsForbidden()) and np:IsVisible() then
            plate = np
        end
    end
    if plate then
        if arc.plate ~= plate then
            arc:ClearAllPoints()
            arc:SetPoint("TOP", plate, "BOTTOM", 0, 2)
            arc.plate = plate
        end
    elseif arc.plate then
        PlaceArc()
    end
end

-- Fill amount for a distance: empty at the far end of the bar, full at the near end.
local function RangeToFill(r, bar)
    return math.max(0.04, math.min(1, (bar.far - r) / (bar.far - bar.near)))
end

-- number is the big text; prefix ("within") and unit ("yd") are optional small words around it.
local function SetGoal(f, fill, color, number, prefix, unit)
    f.goal = fill
    f.goalR, f.goalG, f.goalB = color.r, color.g, color.b
    local label = (prefix and prefix .. " " or "") .. number .. (unit and " " .. unit or "")
    if f.label == label then return end
    f.label = label
    local style = ActiveStyle()
    if style.splitUnit then
        f.text:SetText(number)
        f.prefix:SetText(prefix or "")
        f.unit:SetText(unit or "")
    else
        f.text:SetText(label)
    end
    f.prefix:SetShown(style.splitUnit and prefix ~= nil or false)
    f.unit:SetShown(style.splitUnit and unit ~= nil or false)
    style.PlaceText(f)
end

local function ShowTick(f, i, fill, color, label)
    local layer = f.layers[db.indicator] or f.layers.arc
    local t = layer.ticks[i]
    t:SetVertexColor(color.r, color.g, color.b, 0.9)
    ActiveStyle().Tick(f, t, fill, color, label)
    t:Show()
end

-- Draw the notches: gold for the given spell ranges, cream for your own. Ones past
-- either end of the bar are left out.
local function DrawNotches(f, bar, ranges)
    local n = 0
    local function onBar(yards) return yards <= bar.far and yards >= bar.near end
    if db.autoNotches then
        for r in pairs(ranges) do
            if n >= MAX_TICKS - MAX_CUSTOM_NOTCHES then break end
            if onBar(r) then
                n = n + 1
                ShowTick(f, n, RangeToFill(r, bar), PARTIAL_COLOR, tostring(r))
            end
        end
    end
    for _, notch in ipairs(charDb.notches) do
        if notch.on and onBar(notch.yards) then
            n = n + 1
            local label = (notch.label and notch.label ~= "") and notch.label or tostring(notch.yards)
            ShowTick(f, n, RangeToFill(notch.yards, bar), CUSTOM_COLOR, label)
        end
    end
    HideTicks(f, n + 1)
end

-- The distances the bar covers: the player's own, or a little further than the
-- longest spell or notch.
local ownBar, autoBar = {}, { near = 0 }
local function Bar(ranges)
    if charDb.barOwn then
        ownBar.far, ownBar.near = charDb.barFar, charDb.barNear
        return ownBar
    end
    local longest = 40
    for r in pairs(ranges) do if r > longest then longest = r end end
    for _, notch in ipairs(charDb.notches) do
        if notch.on and notch.yards > longest then longest = notch.yards end
    end
    autoBar.far = longest * 1.2
    return autoBar
end

---------------------------------------------------------------------------
-- Estimated yards (beta): crossing calibration
--
-- The range library only gives a band (e.g. 20-25 yd). But the moment the band
-- changes, the distance is known exactly: it's the boundary just crossed. Two
-- crossings give the closing speed; between crossings the estimate moves at
-- that speed. It is always kept inside the current band, so it can never be
-- further out than the band itself.
---------------------------------------------------------------------------

local est = {}

local function ResetEstimate()
    wipe(est)
end

local function PlayerSpeed()
    if not GetUnitSpeed then return 0 end
    local ok, speed = pcall(GetUnitSpeed, "player")
    return (ok and type(speed) == "number") and speed or 0
end

-- Feed this tick's band; returns an estimated distance in yards, or nil if not sure yet.
local function EstimateDistance(minR, maxR)
    local now = GetTime()
    if not minR then
        ResetEstimate()
        return nil
    end

    if est.lastMin and (minR ~= est.lastMin or maxR ~= est.lastMax) then
        -- The band changed: work out which boundary was crossed.
        local crossed, dir
        if maxR and maxR <= est.lastMin then
            crossed, dir = maxR, -1           -- moved closer
        elseif est.lastMax and minR >= est.lastMax then
            crossed, dir = minR, 1            -- moved further away
        end
        if crossed then
            local since = est.crossTime and (now - est.crossTime)
            if since and since > 0.15 and since < 10 and (crossed - est.crossDist) * dir > 0 then
                est.rate = (crossed - est.crossDist) / since -- measured closing speed
            else
                -- First crossing: if you're moving, assume it's you; if you're standing
                -- still, the target must be moving, so assume normal run speed (7 yd/s).
                local speed = PlayerSpeed()
                est.rate = dir * ((speed > 0.5) and speed or 7)
            end
            est.speedAtCross = PlayerSpeed()
            est.crossTime, est.crossDist, est.value = now, crossed, crossed
            est.edgeTime = nil
        else
            est.value = nil -- the band jumped oddly (e.g. target teleported); wait for a clean crossing
        end
    elseif est.value and est.time then
        -- Between crossings: move the estimate along. If you were the one moving and
        -- have stopped (or slowed), scale the speed down with you.
        local rate = est.rate or 0
        if (est.speedAtCross or 0) > 0.5 then
            rate = rate * math.min(1, PlayerSpeed() / est.speedAtCross)
        end
        est.value = est.value + rate * (now - est.time)
    end
    est.lastMin, est.lastMax, est.time = minR, maxR, now

    if not est.value or not maxR then return nil end -- unknown, or an open-ended band like "40+"

    -- Never leave the band. Stuck at its edge for a while means the speed guess was wrong.
    if est.value <= minR or est.value >= maxR then
        est.value = math.max(minR, math.min(maxR, est.value))
        est.edgeTime = est.edgeTime or now
        if now - est.edgeTime > 0.5 then est.rate = 0 end
    else
        est.edgeTime = nil
    end
    return est.value
end

-- This tick's facts about the target, gathered once by SenseTarget.
local sense = { exists = false }

-- Ask the game a yes/no question; nil if it errors or hides the answer (as it can in instances).
local function Ask(fn, ...)
    if not fn then return nil end
    local ok, answer = pcall(fn, ...)
    if not ok or (issecretvalue and issecretvalue(answer)) then return nil end
    return answer == true or answer == 1
end

-- The real distance to a party or raid member. The game only measures those, and only
-- outside dungeons, raids and battlegrounds; everyone else gives nil.
local function ExactDistance()
    if not UnitDistanceSquared then return nil end
    local ok, yards = pcall(function()
        local squared, checked = UnitDistanceSquared("target")
        if issecretvalue and (issecretvalue(squared) or issecretvalue(checked)) then return nil end
        return checked and math.sqrt(squared) or nil
    end)
    return ok and yards or nil
end

local function SenseTarget()
    wipe(sense)
    sense.exists = UnitExists("target") and true or false
    if not sense.exists then return end

    if RangeLib then
        -- If the library ever fails (e.g. a client restriction it doesn't know about),
        -- fall back to the action bar spells rather than spamming errors.
        local ok, minR, maxR = pcall(RangeLib.GetRange, RangeLib, "target")
        if ok then sense.min, sense.max = minR, maxR end
    end
    sense.exact = ExactDistance()
    sense.hostile = Ask(UnitCanAttack, "player", "target") ~= false -- unknown counts as hostile

    -- Targets with nothing to measure for: yourself, and corpses (except friendly
    -- players, who someone may be about to resurrect).
    sense.skip = Ask(UnitIsUnit, "target", "player")
        or (Ask(UnitIsDeadOrGhost, "target")
            and not (Ask(UnitIsPlayer, "target") and Ask(UnitIsFriend, "player", "target")))
end

-- An open-ended or very wide band ("45-100") only really says "at least 45".
local function OpenEnded(minR, maxR) return not maxR or (minR >= 40 and maxR - minR > 10) end

-- What a set of range checks adds up to. ranges: range in yards -> reaches?
-- Returns the colour, how many ranges there are, the longest, the shortest that
-- reaches, and the longest that doesn't (short of that).
local function Judge(ranges, allClose)
    local longest, upper, count, anyIn = 0, nil, 0, false
    for r, inRange in pairs(ranges) do
        count = count + 1
        if r > longest then longest = r end
        if inRange then
            anyIn = true
            if not upper or r < upper then upper = r end
        end
    end
    -- Everything reaches, ignoring spells that are only out of range because you're
    -- too close (a minimum range, like Charge in melee): if a shorter-range spell
    -- reaches, a longer one saying "out of range" must be a minimum-range miss.
    local allIn = true
    local lower -- the closest spell that's still out of range
    for r, inRange in pairs(ranges) do
        if not inRange then
            if not (upper and upper < r) then allIn = false end
            if (not upper or r < upper) and (not lower or r > lower) then lower = r end
        end
    end

    local colors, color = Colors(), nil
    if count == 0 then
        color = NEUTRAL_COLOR -- nothing to judge by: just show the distance
    elseif allIn then
        color = colors.full
    elseif anyIn then
        color = colors.partial
    elseif allClose then
        color = CLOSE_COLOR -- everything you check has a minimum range, and you're inside it
    else
        color = colors.out
    end
    return color, count, longest, upper, lower
end

-- How to write a distance known to be between minR and maxB: number, prefix, middle.
local function WriteBand(minR, maxB)
    if OpenEnded(minR, maxB) then return minR .. "+", nil, minR + 5 end
    local middle = (minR + maxB) / 2
    if db.readout == "band" then return minR .. "-" .. maxB, nil, middle end
    return tostring(maxB), "within", middle
end

-- Turn this tick's range checks into fill, colour, text and notches.
local function UpdateArc()
    if not arc then return end
    if not db.enabled or not db.arcEnabled then
        arc:Hide()
        return
    end
    arc:Show()
    AnchorToNameplate()

    if db.arcUnlocked then
        arc.goalAlpha = 1
        SetGoal(arc, 0.55, PARTIAL_COLOR, "Drag to move")
        DrawNotches(arc, Bar(probes), probes)
        return
    end

    if db.show == "combat" and UnitAffectingCombat and not UnitAffectingCombat("player") then
        arc.goalAlpha = 0
        return
    end

    -- What the spells on your bars say: which reach, and the tightest band they give.
    local color, count, maxR, upper, lower = Judge(probes, sense.allClose)

    -- The library's estimate is usually much tighter (a few yards wide).
    local libMin, libMax = sense.min, sense.max
    local nothingToCheck = count == 0 and not sense.exact and (not libMin or not sense.hostile)

    if not sense.exists or sense.skip or nothingToCheck then
        if db.show ~= "always" then
            arc.goalAlpha = 0
        else
            -- Always-on: keep it on screen, empty, with your custom notches.
            arc.goalAlpha = 1
            SetGoal(arc, -0.05, IDLE_COLOR, sense.exists and "--" or "No target", nil, sense.exists and "yd" or nil)
            DrawNotches(arc, Bar(probes), probes)
        end
        return
    end
    arc.goalAlpha = 1

    -- Best guess at the distance, in yards, and how to write it.
    local distance, number, prefix
    local estimate = not sense.exact and db.readout == "estimate" and libMin and EstimateDistance(libMin, libMax)
    if sense.exact then
        distance = sense.exact
        number = tostring(math.floor(distance + 0.5)) -- a group member: the real distance
    elseif estimate then
        distance = estimate
        number = "~" .. math.floor(estimate + 0.5)
    else
        local minR, maxB = libMin, libMax
        if not minR then
            if upper then minR, maxB = lower or 0, upper else minR = maxR end
        end
        number, prefix, distance = WriteBand(minR, maxB)
    end

    local bar = Bar(probes)
    SetGoal(arc, RangeToFill(distance, bar), color, number, prefix, "yd")
    DrawNotches(arc, bar, probes)
end

-- Draw the options preview as if the target were this many yards away.
-- spells: list of { minR, maxR }.
local PREVIEW_BANDS = { 0, 5, 8, 10, 15, 20, 25, 28, 30, 35, 40, 45, 60, 80, 100 }
local previewRanges = {}
local function UpdatePreview(f, yards, spells)
    wipe(previewRanges)
    local anyFar = false
    for _, spell in ipairs(spells) do
        local minR, maxR = spell.minR, spell.maxR > 0 and spell.maxR or MELEE_RANGE
        local reaches = yards <= maxR and yards >= minR
        if yards > maxR then anyFar = true end
        local r = math.floor(maxR + 0.5)
        if previewRanges[r] == nil then previewRanges[r] = reaches else previewRanges[r] = previewRanges[r] and reaches end
    end
    local number, prefix
    if db.readout == "estimate" then
        number = "~" .. math.floor(yards + 0.5)
    else
        local minR, maxB = PREVIEW_BANDS[#PREVIEW_BANDS], nil
        for i = 1, #PREVIEW_BANDS - 1 do
            if yards >= PREVIEW_BANDS[i] and yards < PREVIEW_BANDS[i + 1] then minR, maxB = PREVIEW_BANDS[i], PREVIEW_BANDS[i + 1] end
        end
        number, prefix = WriteBand(minR, maxB)
    end
    local bar = Bar(previewRanges)
    f.goalAlpha = 1
    SetGoal(f, RangeToFill(yards, bar), (Judge(previewRanges, not anyFar)), number, prefix, "yd")
    DrawNotches(f, bar, previewRanges)

    -- The bar's two ends, so it's clear what the distance sliders move.
    if not f.maxText then
        f.maxText, f.minText = f:CreateFontString(nil, "OVERLAY"), f:CreateFontString(nil, "OVERLAY")
        for _, text in ipairs({ f.maxText, f.minText }) do
            text:SetFont(STANDARD_TEXT_FONT, 11, "OUTLINE")
            text:SetTextColor(1, 0.82, 0)
        end
    end
    local x1, y1, x2, y2 = ActiveStyle().Ends(f)
    f.maxText:ClearAllPoints()
    f.maxText:SetPoint("CENTER", f, "TOP", x1, y1)
    f.maxText:SetText(tostring(math.floor(bar.far + 0.5)))
    f.minText:ClearAllPoints()
    f.minText:SetPoint("CENTER", f, "TOP", x2, y2)
    f.minText:SetText(tostring(bar.near))
end

---------------------------------------------------------------------------
-- The range check tick
---------------------------------------------------------------------------

-- Out of range because you're too close? Returns the spell's minimum range if so.
-- near: the most the distance could be. The halfway point leaves room for slack
-- around either limit; an out-of-range spell with a target that near must be a
-- minimum-range miss.
local function TooClose(button, near)
    if not near then return nil end
    local _, _, minR, maxR = SpellDetails(ButtonSpellId(button))
    if not minR or not maxR or minR <= 0 then return nil end
    if near <= (minR + maxR) / 2 then return math.floor(minR + 0.5) end
    return nil
end

local function Unmark(button)
    if marked[button] then
        RestoreButton(button)
        marked[button] = nil
    end
end

local outOfRange = {} -- this tick's out-of-range buttons

local function Tick()
    wipe(probes)
    wipe(outOfRange)
    SenseTarget()

    if not sense.exists then -- nothing targeted: nothing can be out of range
        for button in pairs(marked) do RestoreButton(button) end
        wipe(marked)
        UpdateArc()
        return
    end

    local mark = db.style ~= "off"
    local markAll = charDb.spellMode ~= "chosen" or charDb.markAll
    for i = 1, #buttons do
        local button = buttons[i]
        local inRange = ButtonInRange(button)
        local counts = inRange ~= nil and ButtonCounts(button) -- one of the spells this character checks

        if inRange == false and (counts or markAll) then
            outOfRange[button] = true
        end
        if not mark or not outOfRange[button] then Unmark(button) end

        if counts and (ButtonNeedsRange(button) or (charDb.spellMode == "chosen" and ButtonChosen(button))) then
            local r = ButtonMaxRange(button)
            if r then
                r = (r > 0) and math.floor(r + 0.5) or MELEE_RANGE
                -- Within a range group "out of range" wins, so one odd "yes" can't override real "no"s.
                if probes[r] == nil then
                    probes[r] = inRange
                else
                    probes[r] = probes[r] and inRange
                end
            end
        end
    end

    -- The most the distance could be: measured, or the shortest spell that reaches.
    local near = sense.exact or sense.max
    for r, inRange in pairs(probes) do
        if inRange and (not near or r < near) then near = r end
    end

    local anyClose, anyFar = false, false
    for button in pairs(outOfRange) do
        local close = TooClose(button, near)
        if ButtonCounts(button) then
            if close then anyClose = true else anyFar = true end
        end
        if mark then
            local kind = close and db.markClose and close or "far"
            if marked[button] and marked[button] ~= kind then RestoreButton(button) end
            marked[button] = kind
            MarkButton(button) -- re-applied every tick as well as on the icon hooks, belt and braces
        end
    end
    sense.allClose = anyClose and not anyFar
    UpdateArc()
end

---------------------------------------------------------------------------
-- Setting changes
---------------------------------------------------------------------------

local function Refresh()
    if RC.panel then RC.panel.Refresh() end
    if arc then
        ApplyIndicatorStyle(arc)
        PlaceArc()
        arc:EnableMouse(db.arcUnlocked)
        if db.arcUnlocked then arc.bg:Show() else arc.bg:Hide() end
        UpdateArc()
    end
end

local function SetStyle(style)
    if style ~= db.style then
        ResetAll() -- clear the old style's marks first
        db.style = style
    end
    Refresh()
end

local function SetEnabled(on)
    db.enabled = on and true or false
    if not db.enabled then ResetAll() end
    Refresh()
end

-- which: "out", "partial" or "full". Changing a colour makes the set your own,
-- starting from the colours you can see.
local function SetOwnColor(which, r, g, b)
    if db.colorSet ~= "own" then
        local now = Colors()
        db.ownColors = { out = CopyColor(now.out), partial = CopyColor(now.partial), full = CopyColor(now.full) }
        db.colorSet = "own"
    end
    db.ownColors[which] = { r = r, g = g, b = b }
    Refresh() -- marked buttons pick the new colour up on the next tick
end

local function SetColorSet(key)
    if COLOR_SET_INFO[key] then db.colorSet = key end
    Refresh()
end

local function SetShow(key)
    if SHOW_INFO[key] then db.show = key end
    Refresh()
end

-- The bar's ends, in yards. Pushing one end into the other moves the other along.
local function SetBar(far, near)
    local movedNear = near ~= charDb.barNear
    far = math.max(BAR_FAR_MIN, math.min(BAR_FAR_MAX, math.floor(far + 0.5)))
    near = math.max(0, math.min(BAR_NEAR_MAX, math.floor(near + 0.5)))
    if far - near < BAR_SHORTEST then
        if movedNear then far = near + BAR_SHORTEST else near = math.max(0, far - BAR_SHORTEST) end
    end
    charDb.barFar, charDb.barNear, charDb.barOwn = far, near, true
    Refresh()
end

local function SetBarOwn(on)
    charDb.barOwn = on and true or false
    Refresh()
end

local function SetReadout(key)
    if READOUT_INFO[key] then db.readout = key end
    ResetEstimate()
    Refresh()
end

local function SetOption(key, on)
    db[key] = on and true or false
    Refresh()
end

-- One of the four styles, or "off".
local function SetIndicator(key)
    if INDICATOR_INFO[key] then
        db.indicator, db.arcEnabled = key, true
    elseif key == "off" then
        db.arcEnabled, db.arcUnlocked = false, false
    end
    Refresh()
end

local function SetArcScale(scale)
    db.arcScale = math.max(0.6, math.min(2, math.floor(scale * 20 + 0.5) / 20))
    Refresh()
end

local function SetUnlocked(on)
    db.arcUnlocked = on and true or false
    Refresh()
end

local function ResetArcPosition()
    db.arcPos = { unpack(DEFAULT_ARC_POS) }
    Refresh()
end

-- Returns an error message, or nil if the notch was added.
local function AddNotch(yards, label)
    yards = tonumber(yards)
    if not yards or yards < 1 or yards > 100 then
        return "Enter a distance from 1 to 100 yards."
    end
    if #charDb.notches >= MAX_CUSTOM_NOTCHES then
        return "You can have up to " .. MAX_CUSTOM_NOTCHES .. " custom notches."
    end
    table.insert(charDb.notches, { yards = math.floor(yards + 0.5), label = label or "", on = true })
    table.sort(charDb.notches, function(a, b) return a.yards > b.yards end)
    Refresh()
end

local function RemoveNotch(index)
    table.remove(charDb.notches, index)
    Refresh()
end

local function ToggleNotch(index, on)
    local notch = charDb.notches[index]
    if notch then notch.on = on and true or false end
    Refresh()
end

local function ResetToDefaults()
    -- Custom notches are left alone: they're the player's own data, not settings.
    ResetAll()
    db.enabled = true
    db.style = "tint"
    db.colorSet = "standard" -- your own colours are kept for if you switch back
    db.arcEnabled = true
    db.arcUnlocked = false
    db.arcScale = 1
    db.arcPos = { unpack(DEFAULT_ARC_POS) }
    db.autoNotches = true
    db.notchLabels = true
    db.indicator = "arc"
    db.show = "target"
    db.markClose = true
    db.readout = "within"
    charDb.barFar, charDb.barNear, charDb.barOwn = 40, 0, false
    Refresh()
end

-- Create the on-screen indicator (needs the settings, so not until they've loaded).
local function StartIndicator() arc = CreateIndicator() end

---------------------------------------------------------------------------
-- Shared with Options.lua and Events.lua
---------------------------------------------------------------------------

for name, value in pairs({
    AddNotch = AddNotch, ApplyIndicatorStyle = ApplyIndicatorStyle, ApplyOutOfRange = ApplyOutOfRange,
    BAR_FAR_MAX = BAR_FAR_MAX, BAR_FAR_MIN = BAR_FAR_MIN, BAR_NEAR_MAX = BAR_NEAR_MAX,
    ButtonChosen = ButtonChosen, ButtonInRange = ButtonInRange, ButtonNeedsRange = ButtonNeedsRange,
    ButtonPositionKey = ButtonPositionKey, buttons = buttons, ButtonSlot = ButtonSlot,
    ButtonSpellId = ButtonSpellId, ClearDecor = ClearDecor, COLOR_SET_INFO = COLOR_SET_INFO,
    COLOR_SETS = COLOR_SETS, Colors = Colors, CreateIndicator = CreateIndicator, ForgetSpells = ForgetSpells,
    ICON_PATH = ICON_PATH, INDICATOR_INFO = INDICATOR_INFO, INDICATORS = INDICATORS, IsLABButton = IsLABButton,
    LoadSettings = LoadSettings, MakeDecor = MakeDecor, marked = marked,
    MAX_CUSTOM_NOTCHES = MAX_CUSTOM_NOTCHES, PREVIEW_ICON = PREVIEW_ICON, READOUT_INFO = READOUT_INFO,
    READOUTS = READOUTS, Refresh = Refresh, RemoveNotch = RemoveNotch, ResetArcPosition = ResetArcPosition,
    ResetEstimate = ResetEstimate, ResetToDefaults = ResetToDefaults, ScanButtons = ScanButtons, sense = sense,
    SenseTarget = SenseTarget, SetArcScale = SetArcScale, SetBar = SetBar, SetBarOwn = SetBarOwn,
    SetColorSet = SetColorSet, SetEnabled = SetEnabled, SetIndicator = SetIndicator, SetOption = SetOption,
    SetOwnColor = SetOwnColor, SetReadout = SetReadout, SetShow = SetShow, SetStyle = SetStyle,
    SetUnlocked = SetUnlocked, SHOW_INFO = SHOW_INFO, SHOWS = SHOWS, SlotMacroSpells = SlotMacroSpells,
    SlotSpell = SlotSpell, SpellDetails = SpellDetails, SpellHasRangeFn = SpellHasRangeFn, SpellKey = SpellKey,
    StartIndicator = StartIndicator, STYLE_INFO = STYLE_INFO, STYLES = STYLES, Tick = Tick,
    ToggleNotch = ToggleNotch, UPDATE_INTERVAL = UPDATE_INTERVAL, UpdateArc = UpdateArc,
    UpdatePreview = UpdatePreview,
}) do RC[name] = value end
