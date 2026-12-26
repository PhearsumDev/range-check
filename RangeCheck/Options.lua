-- RangeCheck options: the panel in Esc > Options > AddOns, picking spells from your
-- bars, moving the indicator, and the one-time notice about the estimated distance.

local ADDON, RC = ...

local AddNotch = RC.AddNotch
local ApplyIndicatorStyle = RC.ApplyIndicatorStyle
local ApplyOutOfRange = RC.ApplyOutOfRange
local BAR_FAR_MAX = RC.BAR_FAR_MAX
local BAR_FAR_MIN = RC.BAR_FAR_MIN
local BAR_NEAR_MAX = RC.BAR_NEAR_MAX
local ButtonChosen = RC.ButtonChosen
local ButtonNeedsRange = RC.ButtonNeedsRange
local ButtonPositionKey = RC.ButtonPositionKey
local buttons = RC.buttons
local ButtonSlot = RC.ButtonSlot
local ButtonSpellId = RC.ButtonSpellId
local ClearDecor = RC.ClearDecor
local COLOR_SET_INFO = RC.COLOR_SET_INFO
local COLOR_SETS = RC.COLOR_SETS
local Colors = RC.Colors
local CreateIndicator = RC.CreateIndicator
local ICON_PATH = RC.ICON_PATH
local INDICATOR_INFO = RC.INDICATOR_INFO
local INDICATORS = RC.INDICATORS
local IsLABButton = RC.IsLABButton
local MakeDecor = RC.MakeDecor
local MAX_CUSTOM_NOTCHES = RC.MAX_CUSTOM_NOTCHES
local PREVIEW_ICON = RC.PREVIEW_ICON
local READOUT_INFO = RC.READOUT_INFO
local READOUTS = RC.READOUTS
local Refresh = RC.Refresh
local RemoveNotch = RC.RemoveNotch
local ResetArcPosition = RC.ResetArcPosition
local ResetToDefaults = RC.ResetToDefaults
local SetArcScale = RC.SetArcScale
local SetBar = RC.SetBar
local SetBarOwn = RC.SetBarOwn
local SetColorSet = RC.SetColorSet
local SetEnabled = RC.SetEnabled
local SetIndicator = RC.SetIndicator
local SetOption = RC.SetOption
local SetOwnColor = RC.SetOwnColor
local SetReadout = RC.SetReadout
local SetShow = RC.SetShow
local SetStyle = RC.SetStyle
local SetUnlocked = RC.SetUnlocked
local SHOW_INFO = RC.SHOW_INFO
local SHOWS = RC.SHOWS
local SlotMacroSpells = RC.SlotMacroSpells
local SpellDetails = RC.SpellDetails
local SpellHasRangeFn = RC.SpellHasRangeFn
local SpellKey = RC.SpellKey
local STYLE_INFO = RC.STYLE_INFO
local STYLES = RC.STYLES
local ToggleNotch = RC.ToggleNotch
local UpdatePreview = RC.UpdatePreview

local db, charDb -- the settings; filled in once the game has loaded them
local panel      -- the options panel

---------------------------------------------------------------------------
-- Options panel widgets, in the style most large addons use: Blizzard option
-- tabs over a bordered pane, with gold section titles.
---------------------------------------------------------------------------

local PANE_BACKDROP = {
    bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 16, edgeSize = 16,
    insets = { left = 3, right = 3, top = 5, bottom = 3 },
}
local BACKDROP_TEMPLATE = BackdropTemplateMixin and "BackdropTemplate" or nil

local function OpenColorPicker(r, g, b, onChange)
    local function changed()
        local nr, ng, nb = ColorPickerFrame:GetColorRGB()
        onChange(nr, ng, nb)
    end
    local function cancelled() onChange(r, g, b) end

    if ColorPickerFrame.SetupColorPickerAndShow then
        ColorPickerFrame:SetupColorPickerAndShow({
            r = r, g = g, b = b, hasOpacity = false,
            swatchFunc = changed, cancelFunc = cancelled,
        })
    else
        ColorPickerFrame:Hide()
        ColorPickerFrame.hasOpacity = false
        ColorPickerFrame.opacityFunc = nil
        ColorPickerFrame.func = changed
        ColorPickerFrame.cancelFunc = cancelled
        ColorPickerFrame.previousValues = { r, g, b }
        ColorPickerFrame:SetColorRGB(r, g, b)
        ShowUIPanel(ColorPickerFrame)
    end
end

local function MakeBorder(parent)
    local f = CreateFrame("Frame", nil, parent, BACKDROP_TEMPLATE)
    f:SetBackdrop(PANE_BACKDROP)
    f:SetBackdropColor(0.1, 0.1, 0.1, 0.5)
    f:SetBackdropBorderColor(0.4, 0.4, 0.4)
    return f
end


-- Gold section title.
local function MakeTitle(page, text, x, y)
    local t = page:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    t:SetPoint("TOPLEFT", x, y)
    t:SetText(text)
    return t
end

local function MakeNote(page, text, x, y, width)
    local t = page:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    t:SetPoint("TOPLEFT", x, y)
    t:SetWidth(width)
    t:SetJustifyH("LEFT")
    t:SetText(text)
    return t
end

-- Checkbox with a clickable label.
local function MakeCheck(page, text, x, y, onClick)
    local cb = CreateFrame("CheckButton", nil, page, "UICheckButtonTemplate")
    cb:SetSize(24, 24)
    cb:SetPoint("TOPLEFT", x, y)
    cb.label = cb:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    cb.label:SetPoint("LEFT", cb, "RIGHT", 2, 0)
    cb.label:SetText(text)
    cb:SetHitRectInsets(0, -(cb.label:GetStringWidth() + 8), 0, 0)
    cb:SetScript("OnClick", function(self) onClick(self:GetChecked() and true or false) end)
    return cb
end

local FLAT_BACKDROP = {
    bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 16, edgeSize = 12,
    insets = { left = 2, right = 2, top = 2, bottom = 2 },
}

-- Gold edge and warm background when chosen, plain when not.
local function PaintChoice(f, on)
    if on then
        f:SetBackdropColor(0.20, 0.15, 0.03, 0.9)
        f:SetBackdropBorderColor(1, 0.82, 0)
    else
        f:SetBackdropColor(0.05, 0.05, 0.05, 0.8)
        f:SetBackdropBorderColor(0.4, 0.4, 0.4)
    end
end

local function MakeChoice(page, text, w, h)
    local b = CreateFrame("Button", nil, page, BACKDROP_TEMPLATE)
    b:SetSize(w, h)
    b:SetBackdrop(FLAT_BACKDROP)
    b:SetHighlightTexture("Interface\\ChatFrame\\ChatFrameBackground", "ADD")
    local glow = b:GetHighlightTexture()
    if glow then -- a faint warm wash, inside the edge
        glow:ClearAllPoints()
        glow:SetPoint("TOPLEFT", 3, -3)
        glow:SetPoint("BOTTOMRIGHT", -3, 3)
        glow:SetVertexColor(1, 0.82, 0.3, 0.10)
    end
    b.label = b:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    b.label:SetText(text)
    return b
end

-- A row of picture tiles, one of which is chosen. draw(tile, key) adds the picture.
-- Returns a function that marks the chosen one.
local TILE_WIDTH, TILE_HEIGHT, TILE_GAP = 117, 84, 7
local function MakeTiles(page, x, y, keys, info, draw, onPick)
    local tiles = {}
    for i, key in ipairs(keys) do
        local tile = MakeChoice(page, info[key].label, TILE_WIDTH, TILE_HEIGHT)
        tile:SetPoint("TOPLEFT", x + (i - 1) * (TILE_WIDTH + TILE_GAP), y)
        tile.label:SetPoint("BOTTOM", 0, 7)
        draw(tile, key)
        tile:SetScript("OnClick", function() onPick(key) end)
        tile:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText(info[key].label)
            GameTooltip:AddLine(info[key].desc, 1, 1, 1, true)
            GameTooltip:Show()
        end)
        tile:SetScript("OnLeave", function() GameTooltip:Hide() end)
        tiles[key] = tile
    end
    return function(chosen)
        for key, tile in pairs(tiles) do PaintChoice(tile, key == chosen) end
    end
end

-- A joined-up row of text choices, one of which is chosen.
local function MakeSegments(page, x, y, keys, labels, onPick)
    local segments = {}
    for _, key in ipairs(keys) do
        local b = MakeChoice(page, labels[key], 60, 24)
        b:SetWidth(b.label:GetStringWidth() + 24)
        b.label:SetPoint("CENTER")
        b:SetPoint("TOPLEFT", x, y)
        x = x + b:GetWidth() - 2
        b:SetScript("OnClick", function() onPick(key) end)
        segments[key] = b
    end
    return function(chosen)
        for key, b in pairs(segments) do PaintChoice(b, key == chosen) end
    end
end

-- Slider with a caption that shows the value. Returns the slider; slider:Put(value)
-- moves it without calling onChange.
local function MakeSlider(page, x, y, width, low, high, step, caption, onChange)
    local text = page:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    text:SetPoint("TOPLEFT", x, y)

    local slider = CreateFrame("Slider", nil, page, BACKDROP_TEMPLATE)
    slider:SetOrientation("HORIZONTAL")
    slider:SetSize(width, 15)
    slider:SetPoint("TOPLEFT", x, y - 13)
    slider:SetHitRectInsets(0, 0, -6, -6)
    slider:SetBackdrop({
        bgFile = "Interface\\Buttons\\UI-SliderBar-Background", edgeFile = "Interface\\Buttons\\UI-SliderBar-Border",
        tile = true, tileSize = 8, edgeSize = 8, insets = { left = 3, right = 3, top = 6, bottom = 6 },
    })
    slider:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
    slider:SetMinMaxValues(low, high)
    slider:SetValueStep(step)
    if slider.SetObeyStepOnDrag then slider:SetObeyStepOnDrag(true) end

    local quiet = false
    slider:SetScript("OnValueChanged", function(_, value)
        value = math.floor(value / step + 0.5) * step
        text:SetText(caption(value))
        if not quiet and value ~= slider.last then
            slider.last = value
            onChange(value)
        end
    end)
    function slider:Put(value)
        quiet = true
        self.last = value
        self:SetValue(value)
        text:SetText(caption(value))
        quiet = false
    end
    slider.caption = text
    return slider
end

local function MakeButton(parent, text, width)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(width, 22)
    b:SetText(text)
    return b
end

local function MakeInput(parent, name, width, numeric)
    local e = CreateFrame("EditBox", name, parent, "InputBoxTemplate")
    e:SetSize(width, 20)
    e:SetAutoFocus(false)
    e:SetMaxLetters(numeric and 3 or 24)
    if numeric then e:SetNumeric(true) end
    e:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    return e
end

-- A fake action button, for the pictures on the Buttons tab.
local function MakeSampleButton(parent, size)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(size, size)

    local bg = f:CreateTexture(nil, "BACKGROUND")
    bg:SetPoint("TOPLEFT", -2, 2)
    bg:SetPoint("BOTTOMRIGHT", 2, -2)
    bg:SetColorTexture(0, 0, 0, 0.8)

    local icon = f:CreateTexture(nil, "ARTWORK")
    icon:SetAllPoints()
    icon:SetTexture(PREVIEW_ICON)
    icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    return MakeDecor(f, icon, size), f
end

-- Step out of the options window (to click bars or drag the indicator), and back.
local function HideOptions()
    for _, name in ipairs({ "SettingsPanel", "InterfaceOptionsFrame", "GameMenuFrame" }) do
        local frame = _G[name]
        if frame and frame:IsShown() then pcall(HideUIPanel, frame) end
    end
end

-- The small bar at the top of the screen while the options are out of the way.
-- Escape or Done finishes.
local function BuildDoneBar(name, message, onDone)
    local f = CreateFrame("Frame", name, UIParent, BACKDROP_TEMPLATE)
    f:SetSize(480, 70)
    f:SetPoint("TOP", 0, -110)
    f:SetFrameStrata("FULLSCREEN_DIALOG")
    f:SetBackdrop(PANE_BACKDROP)
    f:SetBackdropColor(0.05, 0.04, 0.03, 0.96)
    f:SetBackdropBorderColor(0.79, 0.64, 0.36)
    tinsert(UISpecialFrames, name) -- Escape finishes

    local logo = f:CreateTexture(nil, "ARTWORK")
    logo:SetSize(32, 32)
    logo:SetPoint("LEFT", 16, 0)
    logo:SetTexture(ICON_PATH)

    local text = f:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    text:SetPoint("LEFT", logo, "RIGHT", 12, 0)
    text:SetPoint("RIGHT", f, "RIGHT", -110, 0)
    text:SetJustifyH("LEFT")
    text:SetText(message .. " |cff9d9d9dEscape or Done to finish.|r")

    local done = MakeButton(f, "Done", 80)
    done:SetPoint("RIGHT", -16, 0)
    done:SetScript("OnClick", onDone)

    f:Hide() -- before OnHide is set: new frames start shown, and hiding this one means "done"
    f:SetScript("OnHide", onDone)
    return f
end

---------------------------------------------------------------------------
-- Moving the range indicator: the options step aside while you drag it.
---------------------------------------------------------------------------

local move = { active = false }

local function EndMoveMode(inCombat)
    if not move.active then return end
    move.active = false
    if move.bar:IsShown() then move.bar:Hide() end
    SetUnlocked(false)
    if not inCombat and RangeCheck_OpenOptions then RangeCheck_OpenOptions() end
end

local function StartMoveMode()
    HideOptions()
    move.active = true
    move.bar = move.bar or BuildDoneBar("RangeCheckMoveBar", "Drag the range indicator to where you want it.",
        function() EndMoveMode() end)
    move.bar:Show()
    SetUnlocked(true)
end

-- Blizzard options-style tab (the same textures AceGUI's TabGroup uses).
local function MakeTab(parent, text)
    local tab = CreateFrame("Button", nil, parent)
    tab:SetHeight(24)

    local function piece(file, layerKey, coordL, coordR, width)
        local t = tab:CreateTexture(nil, "BORDER")
        t:SetTexture("Interface\\OptionsFrame\\UI-OptionsFrame-" .. file)
        t:SetSize(width, 24)
        t:SetTexCoord(coordL, coordR, 0, 1)
        tab[layerKey] = t
        return t
    end

    -- Selected look (sits 3px lower so it joins the border below).
    local al = piece("ActiveTab", "activeLeft", 0, 0.15625, 20)
    al:SetPoint("BOTTOMLEFT", 0, -3)
    local am = piece("ActiveTab", "activeMiddle", 0.15625, 0.84375, 88)
    am:SetPoint("LEFT", al, "RIGHT")
    local ar = piece("ActiveTab", "activeRight", 0.84375, 1, 20)
    ar:SetPoint("LEFT", am, "RIGHT")

    -- Unselected look.
    local il = piece("InActiveTab", "inactiveLeft", 0, 0.15625, 20)
    il:SetPoint("TOPLEFT")
    local im = piece("InActiveTab", "inactiveMiddle", 0.15625, 0.84375, 88)
    im:SetPoint("LEFT", il, "RIGHT")
    local ir = piece("InActiveTab", "inactiveRight", 0.84375, 1, 20)
    ir:SetPoint("LEFT", im, "RIGHT")

    tab.text = tab:CreateFontString(nil, "ARTWORK")
    tab:SetFontString(tab.text)
    tab:SetNormalFontObject(GameFontNormalSmall)
    tab:SetHighlightFontObject(GameFontHighlightSmall)
    tab:SetDisabledFontObject(GameFontHighlightSmall)
    tab:SetText(text)

    tab:SetHighlightTexture("Interface\\PaperDollInfoFrame\\UI-Character-Tab-Highlight", "ADD")
    local hl = tab:GetHighlightTexture()
    if hl then
        hl:ClearAllPoints()
        hl:SetPoint("LEFT", tab, "LEFT", 10, -4)
        hl:SetPoint("RIGHT", tab, "RIGHT", -10, -4)
    end

    -- Size the tab to its text.
    local middle = math.max(tab.text:GetStringWidth() + 28, 60)
    am:SetWidth(middle)
    im:SetWidth(middle)
    tab:SetWidth(middle + 40)

    function tab:SetSelected(on)
        al:SetShown(on); am:SetShown(on); ar:SetShown(on)
        il:SetShown(not on); im:SetShown(not on); ir:SetShown(not on)
        self.text:ClearAllPoints()
        self.text:SetPoint("CENTER", self, "CENTER", 0, on and -2 or -3)
        if on then self:Disable() else self:Enable() end
    end
    return tab
end

---------------------------------------------------------------------------
-- Options panel tabs. Blizzard's options window doesn't scroll and leaves each
-- tab about 474 px of height and 610 of width; test/options.lua checks they fit.
---------------------------------------------------------------------------

local function BuildButtonsTab(page)
    MakeTitle(page, "Out of range looks like", 2, 0)
    local samples = {}
    local markStyle = MakeTiles(page, 0, -18, STYLES, STYLE_INFO, function(tile, key)
        local decor, f = MakeSampleButton(tile, 36)
        f:SetPoint("TOP", 0, -14)
        samples[key] = decor
    end, SetStyle)

    MakeTitle(page, "Colours", 2, -118)
    local markColors = MakeSegments(page, 0, -136, COLOR_SETS, COLOR_SET_INFO, SetColorSet)
    local swatches = {}
    for i, spec in ipairs({ { "out", "Out of range" }, { "partial", "Some reach" }, { "full", "All reach" } }) do
        local which, name = spec[1], spec[2]
        local swatch = CreateFrame("Button", nil, page)
        swatch:SetSize(20, 20)
        swatch:SetPoint("TOPLEFT", (i - 1) * 140 + 2, -170)
        swatch:SetHitRectInsets(0, -110, 0, 0)
        local edge = swatch:CreateTexture(nil, "BACKGROUND")
        edge:SetAllPoints()
        edge:SetColorTexture(0.8, 0.65, 0.35)
        swatch.fill = swatch:CreateTexture(nil, "ARTWORK")
        swatch.fill:SetPoint("TOPLEFT", 2, -2)
        swatch.fill:SetPoint("BOTTOMRIGHT", -2, 2)
        local label = swatch:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        label:SetPoint("LEFT", swatch, "RIGHT", 7, 0)
        label:SetText(name)
        swatch.which = which
        swatch:SetScript("OnClick", function()
            local c = Colors()[which]
            OpenColorPicker(c.r, c.g, c.b, function(r, g, b) SetOwnColor(which, r, g, b) end)
        end)
        swatches[which] = swatch
    end
    MakeNote(page, "Click a colour to change it. The first is used on your buttons, and all three on the range indicator.",
        2, -198, 600)

    MakeTitle(page, "Too close", 2, -232)
    local closeDecor, closeFrame = MakeSampleButton(page, 36)
    closeFrame:SetPoint("TOPLEFT", 4, -254)
    local markClose = MakeCheck(page, "Show \"too close\" in grey, with the range the spell needs", 52, -260,
        function(on) SetOption("markClose", on) end)
    MakeNote(page, "For spells with a minimum range, like Charge when you're in melee. Off, they count as out of range.",
        80, -284, 510)

    return function()
        markStyle(db.style)
        markColors(db.colorSet)
        for which, swatch in pairs(swatches) do
            local c = Colors()[which]
            swatch.fill:SetColorTexture(c.r, c.g, c.b)
        end
        for key, decor in pairs(samples) do
            ClearDecor(decor)
            ApplyOutOfRange(decor, 30, nil, key)
        end
        markClose:SetChecked(db.markClose)
        markClose:SetEnabled(db.style ~= "off")
        ClearDecor(closeDecor)
        ApplyOutOfRange(closeDecor, 25, db.markClose and 8 or nil)
    end
end

-- Pictures for the indicator tiles, cut from the same artwork the indicator uses.
-- Art coordinates are in the drawn size (half the texture's pixels).
local MEDIA = "Interface\\AddOns\\RangeCheck\\Media\\"
local function DrawIndicatorTile(tile, key)
    tile.tinted = {}
    local function art(file, w, h, l, r, t, b, x, y, tint, rotation)
        local tex = tile:CreateTexture(nil, "ARTWORK", nil, tint and 2 or 1)
        tex:SetTexture(MEDIA .. file)
        tex:SetSize(w, h)
        tex:SetTexCoord(l, r, t, b)
        tex:SetPoint("CENTER", tile, "TOP", x, y)
        if rotation and tex.SetRotation then tex:SetRotation(rotation) end
        if tint then tile.tinted[#tile.tinted + 1] = tex end
        return tex
    end
    if key == "arc" then
        art("arc_track", 96, 42, 0.16, 0.84, 0.24, 0.84, 0, -34)
        art("arc_fill", 48, 42, 0.16, 0.50, 0.24, 0.84, -24, -34, true)
    elseif key == "gauge" then
        art("gauge_track", 14, 54, 0.28, 0.72, 0.16, 0.84, 0, -34)
        art("gauge_fill", 14, 30, 0.28, 0.72, 0.46, 0.84, 0, -46, true)
    elseif key == "ring" then
        for i = 0, 4 do
            local rotation = -math.rad(i * 72)
            art("ring_track", 60, 60, 0, 1, 0, 1, 0, -34, false, rotation)
            if i < 3 then art("ring_fill", 60, 60, 0, 1, 0, 1, 0, -34, true, rotation) end
        end
    elseif key == "pips" then
        for i = 1, 5 do
            local pip = art("chevron", 15, 15, 0, 1, 0, 1, (i - 3) * 19, -34, i <= 3)
            if i > 3 then pip:SetVertexColor(0.23, 0.18, 0.13) end
        end
    else
        local dash = tile:CreateFontString(nil, "ARTWORK", "GameFontDisableLarge")
        dash:SetPoint("CENTER", tile, "TOP", 0, -34)
        dash:SetText("-")
    end
end

-- Where each style sits in the preview box, and how big it can be there.
local PREVIEW_WIDTH, PREVIEW_HEIGHT = 284, 212
local PREVIEW_FIT = {
    arc = { y = -40, most = 1.25 }, gauge = { y = 0, most = 0.82 },
    ring = { y = -6, most = 0.82 }, pips = { y = -66, most = 1.4 },
}

local SpellsOnBars -- defined below

local function BuildIndicatorTab(page)
    local keys, info = { "off" }, { off = { label = "Off", desc = "No range indicator" } }
    for _, key in ipairs(INDICATORS) do keys[#keys + 1] = key; info[key] = INDICATOR_INFO[key] end
    MakeTitle(page, "Style", 2, 0)
    local tiles = {}
    local markStyle = MakeTiles(page, 0, -18, keys, info, function(tile, key)
        DrawIndicatorTile(tile, key)
        tiles[key] = tile
    end, SetIndicator)

    -- Live preview: the real indicator, at whatever distance you slide to.
    MakeTitle(page, "Live preview", 2, -114)
    local box = CreateFrame("Frame", nil, page, BACKDROP_TEMPLATE)
    box:SetSize(PREVIEW_WIDTH, PREVIEW_HEIGHT)
    box:SetPoint("TOPLEFT", 0, -131)
    box:SetBackdrop(FLAT_BACKDROP)
    box:SetBackdropColor(0.13, 0.17, 0.11, 0.95)
    box:SetBackdropBorderColor(0.4, 0.4, 0.4)
    local preview = CreateIndicator(box)
    page.preview = preview
    local previewYards, previewSpells = 23, {}
    local function drawPreview() UpdatePreview(preview, previewYards, previewSpells) end
    -- Slides far to near, the same way the bar fills.
    local distance = MakeSlider(box, 12, -176, PREVIEW_WIDTH - 24, 0, 50, 1,
        function(value) return "Target at " .. (50 - value) .. " yd" end,
        function(value) previewYards = 50 - value; drawPreview() end)
    page.distance = distance

    -- Right-hand column
    local X, WIDTH = 304, 300
    MakeTitle(page, "Show it", X + 2, -114)
    local markShow = MakeSegments(page, X, -131, SHOWS, SHOW_INFO, SetShow)
    MakeTitle(page, "Distance as", X + 2, -164)
    local markReadout = MakeSegments(page, X, -181, READOUTS, READOUT_INFO, SetReadout)

    MakeTitle(page, "Bar distance", X + 2, -214)
    local markBar = MakeSegments(page, X, -231, { "auto", "own" }, { auto = "Automatic", own = "My own" },
        function(key) SetBarOwn(key == "own") end)
    local far = MakeSlider(page, X + 2, -262, 142, BAR_FAR_MIN, BAR_FAR_MAX, 5,
        function(value) return "Max distance: " .. value .. " yd" end,
        function(value) SetBar(value, charDb.barNear) end)
    local near = MakeSlider(page, X + 156, -262, 142, 0, BAR_NEAR_MAX, 1,
        function(value) return "Min distance: " .. value .. " yd" end,
        function(value) SetBar(charDb.barFar, value) end)
    local autoNote = MakeNote(page, "Runs from just past your longest spell to 0. Choose My own to set the max and min. Saved for this character.",
        X + 2, -264, WIDTH)

    local size = MakeSlider(page, X + 2, -298, 142, 60, 200, 5,
        function(value) return "Size " .. value .. "%" end,
        function(value) SetArcScale(value / 100) end)
    local moveButton = MakeButton(page, "Move it", 80)
    moveButton:SetPoint("TOPLEFT", X + 156, -307)
    moveButton:SetScript("OnClick", StartMoveMode)
    local resetButton = MakeButton(page, "Reset", 60)
    resetButton:SetPoint("LEFT", moveButton, "RIGHT", 2, 0)
    resetButton:SetScript("OnClick", ResetArcPosition)

    -- Notches
    MakeTitle(page, "Notches", 2, -356)
    local autoNotches = MakeCheck(page, "Ranges of my spells", 0, -372, function(on) SetOption("autoNotches", on) end)
    local notchLabels = MakeCheck(page, "Labels", 190, -372, function(on) SetOption("notchLabels", on) end)
    MakeNote(page, "Click one of yours to hide or show it.", 290, -378, 300)

    -- Your own notches, as chips: click to switch on or off, x to remove.
    local CHIP_WIDTH, CHIPS_PER_ROW = 148, 4
    local function place(f, slot)
        local column, row = (slot - 1) % CHIPS_PER_ROW, math.floor((slot - 1) / CHIPS_PER_ROW)
        f:ClearAllPoints()
        f:SetPoint("TOPLEFT", column * (CHIP_WIDTH + 5), -402 - row * 25)
    end
    local chips = {}
    for i = 1, MAX_CUSTOM_NOTCHES do
        local chip = MakeChoice(page, "", CHIP_WIDTH, 23)
        chip.label:SetPoint("LEFT", 9, 0)
        chip.label:SetPoint("RIGHT", -22, 0)
        chip.label:SetJustifyH("LEFT")
        chip.label:SetWordWrap(false)
        chip:SetScript("OnClick", function() ToggleNotch(i, not charDb.notches[i].on) end)
        chip.remove = CreateFrame("Button", nil, chip)
        chip.remove:SetSize(20, 21)
        chip.remove:SetPoint("RIGHT", -2, 0)
        chip.remove:SetNormalFontObject(GameFontNormalSmall)
        chip.remove:SetHighlightFontObject(GameFontHighlightSmall)
        chip.remove:SetText("x")
        chip.remove:SetScript("OnClick", function() RemoveNotch(i) end)
        place(chip, i)
        chips[i] = chip
    end

    -- Adding one: a small box over the notch area.
    local add = CreateFrame("Frame", nil, page, BACKDROP_TEMPLATE)
    add:SetSize(604, 84)
    add:SetPoint("TOPLEFT", 0, -372)
    add:SetFrameLevel(page:GetFrameLevel() + 20)
    add:EnableMouse(true)
    add:SetBackdrop(FLAT_BACKDROP)
    add:SetBackdropColor(0.08, 0.07, 0.05, 1)
    add:SetBackdropBorderColor(0.79, 0.64, 0.36)
    add:Hide()
    page.add = add
    local yardsTitle = MakeTitle(add, "Yards", 14, -12)
    MakeTitle(add, "Label (optional)", 86, -12)
    local yardsBox = MakeInput(add, "RangeCheckNotchYards", 44, true)
    yardsBox:SetPoint("TOPLEFT", 20, -30)
    local labelBox = MakeInput(add, "RangeCheckNotchLabel", 190, false)
    labelBox:SetPoint("TOPLEFT", 92, -30)
    local errorText = add:CreateFontString(nil, "ARTWORK", "GameFontRedSmall")
    errorText:SetPoint("TOPLEFT", 14, -60)
    local function closeAdd()
        yardsBox:SetText("")
        labelBox:SetText("")
        errorText:SetText("")
        yardsBox:ClearFocus()
        labelBox:ClearFocus()
        add:Hide()
    end
    local function submit()
        local err = AddNotch(yardsBox:GetText(), strtrim(labelBox:GetText() or ""))
        errorText:SetText(err or "")
        if not err then closeAdd() end
    end
    local confirm = MakeButton(add, "Add", 80)
    confirm:SetPoint("LEFT", labelBox, "RIGHT", 14, 0)
    confirm:SetScript("OnClick", submit)
    local cancel = MakeButton(add, "Cancel", 80)
    cancel:SetPoint("LEFT", confirm, "RIGHT", 6, 0)
    cancel:SetScript("OnClick", closeAdd)
    for _, box2 in ipairs({ yardsBox, labelBox }) do
        box2:SetScript("OnEnterPressed", submit)
        box2:SetScript("OnEscapePressed", closeAdd)
    end
    yardsBox:SetScript("OnTabPressed", function() labelBox:SetFocus() end)
    labelBox:SetScript("OnTabPressed", function() yardsBox:SetFocus() end)
    yardsBox:SetScript("OnTextChanged", function() errorText:SetText("") end)

    local addButton = MakeButton(page, "Add your own", 110)
    addButton:SetScript("OnClick", function()
        add:Show()
        yardsBox:SetFocus()
    end)

    return function()
        local on = db.arcEnabled
        markStyle(on and db.indicator or "off")
        local green = Colors().full
        for _, tile in pairs(tiles) do
            for _, tex in ipairs(tile.tinted) do tex:SetVertexColor(green.r, green.g, green.b) end
        end
        markShow(db.show)
        markReadout(db.readout)
        markBar(charDb.barOwn and "own" or "auto")
        far:Put(charDb.barFar)
        near:Put(charDb.barNear)
        for _, slider in ipairs({ far, near }) do
            slider:SetShown(charDb.barOwn)
            slider.caption:SetShown(charDb.barOwn)
        end
        autoNote:SetShown(not charDb.barOwn)
        size:Put(math.floor(db.arcScale * 100 + 0.5))
        moveButton:SetEnabled(on)
        autoNotches:SetChecked(db.autoNotches)
        notchLabels:SetChecked(db.notchLabels)

        local notches = charDb.notches
        for i, chip in ipairs(chips) do
            local notch = notches[i]
            chip:SetShown(notch ~= nil)
            if notch then
                chip.label:SetText(notch.yards .. " yd" .. (notch.label ~= "" and "  " .. notch.label or ""))
                chip.label:SetAlpha(notch.on and 1 or 0.4)
                PaintChoice(chip, notch.on)
            end
        end
        addButton:SetShown(#notches < MAX_CUSTOM_NOTCHES)
        if #notches < MAX_CUSTOM_NOTCHES then place(addButton, #notches + 1) end

        -- The spells the indicator would be judging; a typical set if there are none.
        wipe(previewSpells)
        for _, spell in ipairs(SpellsOnBars()) do
            if spell.maxR >= 0 and (charDb.spellMode ~= "chosen" or charDb.chosenSpells[spell.key]) then
                previewSpells[#previewSpells + 1] = spell
            end
        end
        if #previewSpells == 0 then
            for _, maxR in ipairs({ 0, 20, 30 }) do previewSpells[#previewSpells + 1] = { minR = 0, maxR = maxR } end
        end
        local fit = PREVIEW_FIT[db.indicator]
        ApplyIndicatorStyle(preview)
        local scale = math.min(db.arcScale, fit.most)
        preview:SetScale(scale)
        preview:ClearAllPoints()
        preview:SetPoint("TOP", box, "TOP", 0, fit.y / scale)
        preview:SetShown(on)
        distance:Put(50 - previewYards)
        drawPreview()
    end
end

---------------------------------------------------------------------------
-- Pick mode: click your action buttons to choose which spells count.
-- A clear overlay sits on top of each visible button and catches the click,
-- so nothing is cast. Out of combat only; entering combat ends it.
---------------------------------------------------------------------------

local pick = { active = false, overlays = {} }
local EndPickMode -- defined below

local function ButtonHasSomething(button)
    if IsLABButton(button) then return button._state_type ~= nil and button._state_type ~= "empty" end
    return button.action ~= nil and button.action ~= 0 and HasAction(button.action)
end

local function ButtonLabel(button)
    local name = SpellDetails(ButtonSpellId(button))
    if name then return name end
    local pos = ButtonPositionKey(button)
    local slot = pos and tonumber(pos:match("^slot:(%d+)$"))
    local text = slot and GetActionText and GetActionText(slot)
    return (text and text ~= "") and text or "this button"
end

-- Add or remove the button's spell (by name), or the button itself if it holds no spell.
local function ToggleButtonChoice(button)
    local name = SpellDetails(ButtonSpellId(button))
    local store, key
    if name then
        store, key = charDb.chosenSpells, SpellKey(name)
    else
        store, key = charDb.chosenSlots, ButtonPositionKey(button)
    end
    if not key then return end
    if store[key] then
        store[key] = nil
        print("|cffff4040RangeCheck|r: removed " .. ButtonLabel(button))
    else
        store[key] = true
        print("|cffff4040RangeCheck|r: added " .. ButtonLabel(button))
    end
end

local function UpdateOverlay(o)
    local chosen = ButtonChosen(o.target)
    o.tick:SetShown(chosen)
    if chosen then
        o.edge:SetVertexColor(1, 0.82, 0, 0.95)
        o.shade:SetColorTexture(0, 0, 0, 0.1)
    else
        o.edge:SetVertexColor(0.55, 0.55, 0.55, 0.6)
        o.shade:SetColorTexture(0, 0, 0, 0.45)
    end
end

local function UpdateAllOverlays()
    for _, o in ipairs(pick.overlays) do
        if o:IsShown() then UpdateOverlay(o) end
    end
end

local function GetOverlay(i)
    if pick.overlays[i] then return pick.overlays[i] end
    local o = CreateFrame("Button", nil, UIParent)
    o:SetFrameStrata("FULLSCREEN_DIALOG")
    o:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    o.shade = o:CreateTexture(nil, "BACKGROUND")
    o.shade:SetAllPoints()
    o.edge = o:CreateTexture(nil, "BORDER")
    o.edge:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
    o.edge:SetBlendMode("ADD")
    o.edge:SetPoint("CENTER")
    o.tick = o:CreateTexture(nil, "OVERLAY")
    o.tick:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
    o.tick:SetSize(24, 24)
    o.tick:SetPoint("TOPRIGHT", 6, 6)
    o:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    o:SetScript("OnClick", function(self)
        ToggleButtonChoice(self.target)
        UpdateAllOverlays()
        if GameTooltip:IsOwned(self) then self:GetScript("OnEnter")(self) end
    end)
    o:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(ButtonLabel(self.target))
        GameTooltip:AddLine(ButtonChosen(self.target) and "Click to stop range-checking this"
            or "Click to range-check this", 1, 1, 1)
        local macroSpells = SlotMacroSpells(ButtonSlot(self.target))
        if macroSpells and #macroSpells > 1 then
            GameTooltip:AddLine("This macro casts " .. #macroSpells .. " spells. Hold its modifier key to pick"
                .. " a different one, or tick them on the Spells tab.", 0.62, 0.62, 0.62, true)
        end
        GameTooltip:Show()
        self:RegisterEvent("MODIFIER_STATE_CHANGED")
    end)
    o:SetScript("OnLeave", function(self)
        self:UnregisterEvent("MODIFIER_STATE_CHANGED")
        GameTooltip:Hide()
    end)
    o:SetScript("OnEvent", function(self) -- a modifier changed which spell the macro casts
        UpdateOverlay(self)
        if GameTooltip:IsOwned(self) then self:GetScript("OnEnter")(self) end
    end)
    pick.overlays[i] = o
    return o
end

local function StartPickMode()
    if InCombatLockdown() then
        print("|cffff4040RangeCheck|r: you can't pick spells during combat.")
        return
    end
    if charDb.spellMode ~= "chosen" then
        charDb.spellMode = "chosen"
        print("|cffff4040RangeCheck|r: switched to \"Only spells I choose\".")
    end
    HideOptions()

    pick.active = true
    local n = 0
    for _, button in ipairs(buttons) do
        if button:IsVisible() and ButtonHasSomething(button) then
            n = n + 1
            local o = GetOverlay(n)
            o.target = button
            o:ClearAllPoints()
            o:SetAllPoints(button)
            local w = button:GetWidth()
            o.edge:SetSize(w * 1.75, w * 1.75)
            UpdateOverlay(o)
            o:Show()
        end
    end
    for i = n + 1, #pick.overlays do pick.overlays[i]:Hide() end

    pick.bar = pick.bar or BuildDoneBar("RangeCheckPickBar",
        "Click your action buttons to choose what RangeCheck checks.", function() if pick.active then EndPickMode() end end)
    pick.bar:Show()
    Refresh()
end

function EndPickMode(inCombat)
    if not pick.active then return end
    pick.active = false
    for _, o in ipairs(pick.overlays) do
        o:UnregisterEvent("MODIFIER_STATE_CHANGED")
        o:Hide()
    end
    GameTooltip:Hide()
    if pick.bar and pick.bar:IsShown() then pick.bar:Hide() end
    Refresh()
    local count = 0
    for _ in pairs(charDb.chosenSpells) do count = count + 1 end
    for _ in pairs(charDb.chosenSlots) do count = count + 1 end
    if inCombat then
        print("|cffff4040RangeCheck|r: picking stopped for combat. " .. count .. " chosen.")
    else
        print("|cffff4040RangeCheck|r: done picking, " .. count .. " chosen.")
        if RangeCheck_OpenOptions then RangeCheck_OpenOptions() end -- back to the Spells tab
    end
end

-- Every range-checked spell currently on your bars, one entry per spell name,
-- plus anything you've picked (even spells the game says have no range) and
-- picked buttons that hold no spell.
function SpellsOnBars()
    local list, seen = {}, {}
    local function add(name, icon, minR, maxR)
        local key = SpellKey(name)
        if key and not seen[key] then
            seen[key] = true
            list[#list + 1] = { key = key, name = name, icon = icon, minR = minR or 0, maxR = maxR or -1 }
        end
    end
    for _, button in ipairs(buttons) do
        local id = ButtonSpellId(button)
        local name, icon, minR, maxR = SpellDetails(id)
        local key = SpellKey(name)
        if key and (charDb.chosenSpells[key] or (maxR and ButtonNeedsRange(button))) then
            add(name, icon, minR, maxR)
        end
        -- A macro can cast more than one spell ([mod] lines and so on): list them all.
        local slot = ButtonSlot(button)
        local macroSpells = button:IsVisible() and SlotMacroSpells(slot)
        for _, other in ipairs(macroSpells or {}) do
            if other ~= id then
                local oName, oIcon, oMin, oMax = SpellDetails(other)
                local oKey = SpellKey(oName)
                local hasRange = false
                if SpellHasRangeFn then
                    local ok, has = pcall(SpellHasRangeFn, other)
                    hasRange = ok and (has == true or has == 1)
                end
                if oKey and (charDb.chosenSpells[oKey] or (oMax and (hasRange or oMax > 0))) then
                    add(oName, oIcon, oMin, oMax)
                end
            end
        end
        if not key and not (macroSpells and macroSpells[1]) then
            local pos = ButtonPositionKey(button)
            if pos and charDb.chosenSlots[pos] and not seen[pos] then
                seen[pos] = true
                local slot = tonumber(pos:match("^slot:(%d+)$"))
                local text = slot and GetActionText and GetActionText(slot)
                list[#list + 1] = { key = pos, isPosition = true, minR = 0, maxR = -1,
                    name = (text and text ~= "") and text or (slot and ("Action button " .. slot) or "Picked button"),
                    icon = slot and GetActionTexture and GetActionTexture(slot) or nil }
            end
        end
    end
    table.sort(list, function(a, b)
        if a.maxR ~= b.maxR then return a.maxR > b.maxR end
        return a.name < b.name
    end)
    return list
end

local function RangeText(entry)
    if entry.maxR < 0 then return "picked" end
    if entry.maxR == 0 then return "melee" end
    if entry.minR > 0 then return entry.minR .. "-" .. entry.maxR .. " yd" end
    return entry.maxR .. " yd"
end

local SPELL_ROWS, SPELL_COLUMNS = 9, 2 -- as many rows as fit in Blizzard's options window

local function BuildSpellsTab(page)
    MakeTitle(page, "Check", 2, 0)
    local markMode = MakeSegments(page, 0, -18, { "all", "chosen" },
        { all = "All spells", chosen = "Only spells I choose" }, function(key) charDb.spellMode = key; Refresh() end)
    local allNote = MakeNote(page, "Every spell on your bars that has a range is checked. If you only care about a few " ..
        "of them, which is common for melee, choose \"Only spells I choose\". Saved for this character.", 2, -56, 590)

    -- Everything below only shows when you're choosing.
    local chooser = CreateFrame("Frame", nil, page)
    chooser:SetAllPoints()
    page.chooser = chooser

    local pickButton = MakeButton(chooser, "Pick from my bars", 150)
    pickButton:SetPoint("TOPLEFT", 0, -54)
    pickButton:SetScript("OnClick", StartPickMode)
    MakeNote(chooser, "Click the buttons on your bars, or tick spells below.", 162, -59, 430)

    local markAll = MakeCheck(chooser, "Still mark every button (your choices only steer the range indicator)", 0, -84,
        function(on) charDb.markAll = on; Refresh() end)

    MakeTitle(chooser, "Spells on your bars", 2, -122)
    local countText = chooser:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    countText:SetPoint("TOPRIGHT", -6, -123)
    MakeNote(chooser, "Every rank counts, and so do the spells in your macros. Spells on stance or form bars " ..
        "appear when you switch to them.", 2, -140, 590)

    local empty = MakeNote(chooser, "No range-checked spells found on your bars.", 2, -172, 590)

    local perPage = SPELL_ROWS * SPELL_COLUMNS
    local pageIndex, entries = 1, {}
    local rows = {}
    for i = 1, perPage do
        local column, row = (i - 1) % SPELL_COLUMNS, math.floor((i - 1) / SPELL_COLUMNS)
        local cb = CreateFrame("CheckButton", nil, chooser, "UICheckButtonTemplate")
        cb:SetSize(24, 24)
        cb:SetPoint("TOPLEFT", column * 304, -170 - row * 27)
        cb:SetHitRectInsets(0, -260, 0, 0)

        cb.icon = cb:CreateTexture(nil, "ARTWORK")
        cb.icon:SetSize(19, 19)
        cb.icon:SetPoint("LEFT", cb, "RIGHT", 2, 0)
        cb.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)

        cb.label = cb:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        cb.label:SetPoint("LEFT", cb.icon, "RIGHT", 6, 0)
        cb.label:SetWidth(240)
        cb.label:SetJustifyH("LEFT")
        cb.label:SetWordWrap(false)

        cb:SetScript("OnClick", function(self)
            local entry = self.entry
            if not entry then return end
            local store = entry.isPosition and charDb.chosenSlots or charDb.chosenSpells
            store[entry.key] = self:GetChecked() and true or nil
            Refresh()
        end)
        rows[i] = cb
    end

    local prev = MakeButton(chooser, "<", 28)
    prev:SetPoint("TOPLEFT", 0, -422)
    local pageText = chooser:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    pageText:SetPoint("LEFT", prev, "RIGHT", 8, 0)
    local nextBtn = MakeButton(chooser, ">", 28)
    nextBtn:SetPoint("LEFT", pageText, "RIGHT", 8, 0)
    prev:SetScript("OnClick", function() pageIndex = pageIndex - 1; Refresh() end)
    nextBtn:SetScript("OnClick", function() pageIndex = pageIndex + 1; Refresh() end)

    return function()
        local choosing = charDb.spellMode == "chosen"
        markMode(charDb.spellMode)
        allNote:SetShown(not choosing)
        chooser:SetShown(choosing)
        if not choosing then return end
        markAll:SetChecked(charDb.markAll)

        entries = SpellsOnBars()
        local pages = math.max(1, math.ceil(#entries / perPage))
        pageIndex = math.max(1, math.min(pages, pageIndex))
        for i, cb in ipairs(rows) do
            local entry = entries[(pageIndex - 1) * perPage + i]
            cb.entry = entry
            cb:SetShown(entry ~= nil)
            if entry then
                cb.icon:SetTexture(entry.icon)
                cb.label:SetText(entry.name .. "  |cff9d9d9d" .. RangeText(entry) .. "|r")
                local store = entry.isPosition and charDb.chosenSlots or charDb.chosenSpells
                cb:SetChecked(store[entry.key] == true)
            end
        end
        empty:SetShown(#entries == 0)

        local multi = pages > 1
        prev:SetShown(multi)
        nextBtn:SetShown(multi)
        pageText:SetShown(multi)
        prev:SetEnabled(pageIndex > 1)
        nextBtn:SetEnabled(pageIndex < pages)
        pageText:SetText("Page " .. pageIndex .. " of " .. pages)

        local count = 0
        for _ in pairs(charDb.chosenSpells) do count = count + 1 end
        for _ in pairs(charDb.chosenSlots) do count = count + 1 end
        countText:SetText(count .. " chosen")
    end
end

local function BuildPanel()
    local p = CreateFrame("Frame")
    p.name = "RangeCheck"
    p:Hide()

    -- Header: name and tagline on the left, master switch on the right.
    local title = p:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText("RangeCheck")

    local sub = p:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6)
    sub:SetText("Marks spells that can't reach your target, and shows how far away it is.")

    local enable = CreateFrame("CheckButton", nil, p, "UICheckButtonTemplate")
    enable:SetSize(24, 24)
    enable:SetPoint("TOPRIGHT", p, "TOPRIGHT", -20, -14)
    local enableLabel = enable:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    enableLabel:SetPoint("RIGHT", enable, "LEFT", -2, 0)
    enableLabel:SetText("Enable RangeCheck")
    enable:SetHitRectInsets(-math.max(enableLabel:GetStringWidth() + 6, 130), 0, 0, 0)
    enable:SetScript("OnClick", function(self) SetEnabled(self:GetChecked()) end)

    -- Tab group: tabs sit on top of a bordered pane.
    local group = CreateFrame("Frame", nil, p)
    group:SetPoint("TOPLEFT", 12, -58)
    group:SetPoint("BOTTOMRIGHT", -12, 12)

    local border = MakeBorder(group)
    border:SetPoint("TOPLEFT", 1, -30) -- same offset AceGUI uses, so tabs sit on the line
    border:SetPoint("BOTTOMRIGHT", -1, 3)

    local content = CreateFrame("Frame", nil, border)
    content:SetPoint("TOPLEFT", 12, -12)
    content:SetPoint("BOTTOMRIGHT", -12, 12)

    local tabs, pages, refreshers = {}, {}, {}
    local tabNames = { "Buttons", "Range Indicator", "Spells" }
    local builders = { BuildButtonsTab, BuildIndicatorTab, BuildSpellsTab }
    p.pages = pages

    local function SelectTab(index)
        for i = 1, #tabs do
            tabs[i]:SetSelected(i == index)
            pages[i]:SetShown(i == index)
        end
        if refreshers[index] then refreshers[index]() end -- e.g. the spell list reflects your bars now
    end

    for i, name in ipairs(tabNames) do
        local tab = MakeTab(border, name)
        if i == 1 then
            tab:SetPoint("TOPLEFT", group, "TOPLEFT", 0, -7)
        else
            tab:SetPoint("LEFT", tabs[i - 1], "RIGHT", -10, 0)
        end
        tab:SetScript("OnClick", function() SelectTab(i) end)
        tabs[i] = tab

        local page = CreateFrame("Frame", nil, content)
        page:SetAllPoints()
        pages[i] = page
        refreshers[i] = builders[i](page)
    end

    function p.Refresh()
        enable:SetChecked(db.enabled)
        for _, run in ipairs(refreshers) do run() end
    end

    p:SetScript("OnShow", p.Refresh)
    SelectTab(1)

    -- Hooks for both the modern Settings panel and the old Interface Options panel.
    p.OnRefresh, p.refresh = p.Refresh, p.Refresh
    p.OnDefault, p.default = ResetToDefaults, ResetToDefaults
    p.OnCommit, p.okay, p.cancel = function() end, function() end, function() end

    return p
end

local category
local pendingOpen = false

local function RegisterPanel()
    db, charDb = RC.db, RC.charDb
    panel = BuildPanel()
    RC.panel = panel
    if Settings and Settings.RegisterCanvasLayoutCategory then
        category = Settings.RegisterCanvasLayoutCategory(panel, "RangeCheck")
        Settings.RegisterAddOnCategory(category)
    elseif InterfaceOptions_AddCategory then
        InterfaceOptions_AddCategory(panel)
    end
end

local function OpenPanel()
    if InCombatLockdown() then
        pendingOpen = true
        print("|cffff4040RangeCheck|r: options will open when you leave combat.")
        return
    end
    if category and Settings and Settings.OpenToCategory then
        Settings.OpenToCategory(category.GetID and category:GetID() or category.ID)
    elseif InterfaceOptionsFrame_OpenToCategory then
        -- Called twice: the old panel doesn't scroll to the addon on the first call.
        InterfaceOptionsFrame_OpenToCategory(panel)
        InterfaceOptionsFrame_OpenToCategory(panel)
    end
end

-- Used by the addon compartment button (## AddonCompartmentFunc in the .toc).
RangeCheck_OpenOptions = OpenPanel

---------------------------------------------------------------------------
-- One-time notice about the Estimated yards beta
---------------------------------------------------------------------------

local ESTIMATE_PATH = "Esc > Options > AddOns > RangeCheck > Range Indicator > Distance as > ~23 (beta)"
local notice
local noticePending = false

local function BuildNotice()
    local f = CreateFrame("Frame", "RangeCheckNotice", UIParent, BACKDROP_TEMPLATE)
    f:SetSize(440, 236)
    f:SetPoint("CENTER", 0, 140)
    f:SetFrameStrata("DIALOG")
    f:SetToplevel(true)
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:SetMovable(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:SetBackdrop(PANE_BACKDROP)
    f:SetBackdropColor(0.05, 0.04, 0.03, 0.96)
    f:SetBackdropBorderColor(0.79, 0.64, 0.36)
    tinsert(UISpecialFrames, "RangeCheckNotice") -- Escape closes it

    local logo = f:CreateTexture(nil, "ARTWORK")
    logo:SetSize(36, 36)
    logo:SetPoint("TOPLEFT", 18, -18)
    logo:SetTexture(ICON_PATH)

    local title = f:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("LEFT", logo, "RIGHT", 10, 6)
    title:SetText("RangeCheck")
    local subtitle = f:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    subtitle:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -3)
    subtitle:SetText("New beta feature: Estimated yards")

    local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -4, -4)

    local body = f:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    body:SetPoint("TOPLEFT", logo, "BOTTOMLEFT", 0, -14)
    body:SetPoint("RIGHT", f, "RIGHT", -20, 0)
    body:SetJustifyH("LEFT")
    body:SetSpacing(2)
    body:SetText("Shows your distance as a live number like ~23 yd instead of \"within 25 yd\", " ..
        "worked out as you move. It's a beta: usually within a yard or two of the truth.")

    local pathTitle = f:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    pathTitle:SetPoint("TOPLEFT", body, "BOTTOMLEFT", 0, -12)
    pathTitle:SetText("It's off for now. Turn it on or off any time in:")

    local path = f:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    path:SetPoint("TOPLEFT", pathTitle, "BOTTOMLEFT", 0, -4)
    path:SetPoint("RIGHT", f, "RIGHT", -20, 0)
    path:SetJustifyH("LEFT")
    path:SetText(ESTIMATE_PATH)

    local later = MakeButton(f, "Not now", 110)
    later:SetPoint("BOTTOMRIGHT", -18, 16)
    later:SetScript("OnClick", function() f:Hide() end)

    local enable = MakeButton(f, "Turn it on", 130)
    enable:SetPoint("RIGHT", later, "LEFT", -8, 0)
    enable:SetScript("OnClick", function()
        SetReadout("estimate")
        print("|cffff4040RangeCheck|r: Estimated yards (beta) is on. Turn it off in " .. ESTIMATE_PATH .. ".")
        f:Hide()
    end)

    f:Hide()
    return f
end

-- Shown once per account, a few seconds after logging in, and never mid-combat.
local function ShowNotice()
    if db.seenEstimateNotice then return end
    if InCombatLockdown() then
        noticePending = true
        return
    end
    notice = notice or BuildNotice()
    notice:Show()
    db.seenEstimateNotice = true
    noticePending = false
end

-- Things that had to wait for the end of combat.
local function AfterCombat()
    if noticePending then ShowNotice() end
    if pendingOpen then
        pendingOpen = false
        OpenPanel()
    end
end

-- Combat starting: put the overlays away and lock the indicator.
local function CombatStarted()
    EndPickMode(true)
    EndMoveMode(true)
end

RC.CombatStarted = CombatStarted
RC.RegisterPanel, RC.OpenPanel = RegisterPanel, OpenPanel
RC.ShowNotice, RC.AfterCombat = ShowNotice, AfterCombat
