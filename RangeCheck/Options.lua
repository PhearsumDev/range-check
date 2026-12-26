-- RangeCheck options: the panel in Esc > Options > AddOns, picking spells from your
-- bars, and the one-time notice about the estimated distance.

local ADDON, RC = ...

local AddNotch = RC.AddNotch
local ApplyOutOfRange = RC.ApplyOutOfRange
local ButtonChosen = RC.ButtonChosen
local ButtonNeedsRange = RC.ButtonNeedsRange
local ButtonPositionKey = RC.ButtonPositionKey
local ButtonSlot = RC.ButtonSlot
local ButtonSpellId = RC.ButtonSpellId
local ChangeArcScale = RC.ChangeArcScale
local ClearDecor = RC.ClearDecor
local DEFAULT_COLOR = RC.DEFAULT_COLOR
local ICON_PATH = RC.ICON_PATH
local INDICATORS = RC.INDICATORS
local INDICATOR_INFO = RC.INDICATOR_INFO
local IsLABButton = RC.IsLABButton
local MAX_CUSTOM_NOTCHES = RC.MAX_CUSTOM_NOTCHES
local MakeDecor = RC.MakeDecor
local PREVIEW_ICON = RC.PREVIEW_ICON
local READOUTS = RC.READOUTS
local READOUT_INFO = RC.READOUT_INFO
local Refresh = RC.Refresh
local RemoveNotch = RC.RemoveNotch
local ResetArcPosition = RC.ResetArcPosition
local ResetToDefaults = RC.ResetToDefaults
local SAFE_OUT_COLOR = RC.SAFE_OUT_COLOR
local STYLES = RC.STYLES
local STYLE_INFO = RC.STYLE_INFO
local SetColor = RC.SetColor
local SetColorBlind = RC.SetColorBlind
local SetEnabled = RC.SetEnabled
local SetIndicator = RC.SetIndicator
local SetOption = RC.SetOption
local SetReadout = RC.SetReadout
local SetStyle = RC.SetStyle
local SlotMacroSpells = RC.SlotMacroSpells
local SpellDetails = RC.SpellDetails
local SpellHasRangeFn = RC.SpellHasRangeFn
local SpellKey = RC.SpellKey
local ToggleNotch = RC.ToggleNotch
local buttons = RC.buttons

local db, charDb -- the settings; filled in once the game has loaded them
local panel      -- the options panel

---------------------------------------------------------------------------
-- Options panel widgets
-- Styled after AceGUI (the library Questie and most large addons use for
-- their options), so RangeCheck looks at home next to them: Blizzard option
-- tabs, a centred heading with rules, and bordered groups with gold titles.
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

-- Centred gold heading with a rule either side ("──── Title ────").
local function MakeHeading(parent, text, anchor, y)
    local f = CreateFrame("Frame", nil, parent)
    f:SetHeight(18)
    f:SetPoint("TOPLEFT", anchor, "TOPLEFT", 0, y)
    f:SetPoint("TOPRIGHT", anchor, "TOPRIGHT", 0, y)

    local label = f:CreateFontString(nil, "BACKGROUND", "GameFontNormal")
    label:SetPoint("TOP")
    label:SetPoint("BOTTOM")
    label:SetText(text)

    for _, side in ipairs({ "left", "right" }) do
        local line = f:CreateTexture(nil, "BACKGROUND")
        line:SetHeight(8)
        line:SetTexture("Interface\\Tooltips\\UI-Tooltip-Border")
        line:SetTexCoord(0.81, 0.94, 0.5, 1)
        if side == "left" then
            line:SetPoint("LEFT", 3, 0)
            line:SetPoint("RIGHT", label, "LEFT", -5, 0)
        else
            line:SetPoint("RIGHT", -3, 0)
            line:SetPoint("LEFT", label, "RIGHT", 5, 0)
        end
    end
    return f
end

-- Bordered group with a gold title above it. Returns the outer frame and the
-- inner content frame. Text added through group:Fit() wraps to its column.
local function MakeGroup(parent, title, height, anchor, y)
    local g = CreateFrame("Frame", nil, parent)
    g:SetHeight(height)
    g:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, y)
    g:SetPoint("TOPRIGHT", anchor, "BOTTOMRIGHT", 0, y)

    local titleText = g:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    titleText:SetPoint("TOPLEFT", 14, 0)
    titleText:SetJustifyH("LEFT")
    titleText:SetText(title)

    local border = MakeBorder(g)
    border:SetPoint("TOPLEFT", 0, -17)
    border:SetPoint("BOTTOMRIGHT", -1, 3)

    local content = CreateFrame("Frame", nil, border)
    content:SetPoint("TOPLEFT", 10, -10)
    content:SetPoint("BOTTOMRIGHT", -10, 10)

    -- Keep wrapped text inside its column as the panel resizes.
    local fitted = {}
    function g:Fit(fs, span, extra)
        fitted[#fitted + 1] = { fs, span, extra or 0 }
        fs:SetJustifyH("LEFT")
    end
    content:SetScript("OnSizeChanged", function(_, w)
        for _, item in ipairs(fitted) do
            local width = (item[2] == "full") and w or (w / 2 - 12)
            item[1]:SetWidth(math.max(40, width + item[3]))
        end
    end)

    g.content = content
    return g, content
end

-- Position in a two-column group: column 1 = left half, 2 = right half.
local function PlaceInColumn(obj, content, column, y)
    if column == 2 then
        obj:SetPoint("TOPLEFT", content, "TOP", 6, y)
    else
        obj:SetPoint("TOPLEFT", content, "TOPLEFT", 0, y)
    end
end

-- Checkbox with a label and an optional description underneath, AceGUI style.
local function MakeCheck(group, text, desc, column, y)
    local content = group.content
    local cb = CreateFrame("CheckButton", nil, content, "UICheckButtonTemplate")
    cb:SetSize(24, 24)
    PlaceInColumn(cb, content, column, y)

    cb.label = cb:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    cb.label:SetPoint("LEFT", cb, "RIGHT", 2, 0)
    cb.label:SetText(text)
    cb:SetHitRectInsets(0, -math.max(cb.label:GetStringWidth() + 8, 120), 0, 0) -- label is clickable

    if desc then
        cb.desc = content:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        cb.desc:SetPoint("TOPLEFT", cb.label, "BOTTOMLEFT", 0, -2)
        cb.desc:SetJustifyV("TOP")
        cb.desc:SetText(desc)
        group:Fit(cb.desc, "column", -30)
    end
    return cb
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

-- A fake action button for the preview.
local function MakePreviewButton(parent, size, caption)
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

    local label = f:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    label:SetPoint("TOP", f, "BOTTOM", 0, -6)
    label:SetText(caption)

    return f, MakeDecor(f, icon, size)
end

---------------------------------------------------------------------------
-- Options panel tabs
---------------------------------------------------------------------------

local function BuildButtonsTab(page)
    local heading = MakeHeading(page, "Button Options", page, 0)

    -- Style: 2 x 2 grid of choices
    local styleGroup, styleContent = MakeGroup(page, "Out-of-range style", 164, heading, -8)
    local radios = {}
    for i, key in ipairs(STYLES) do
        local info = STYLE_INFO[key]
        local column = (i % 2 == 1) and 1 or 2
        local row = math.floor((i - 1) / 2)
        local cb = MakeCheck(styleGroup, info.label, info.desc, column, -row * 42)
        cb:SetScript("OnClick", function() SetStyle(key) end)
        radios[key] = cb
    end

    local markClose = MakeCheck(styleGroup, "Show \"too close\" separately",
        "Grey with the minimum range, e.g. 8+ on Charge in melee.", 1, -84)
    markClose:SetScript("OnClick", function(self) SetOption("markClose", self:GetChecked()) end)

    -- Colour
    local colorGroup, colorContent = MakeGroup(page, "Colour", 96, styleGroup, -6)

    local swatch = CreateFrame("Button", nil, colorContent)
    swatch:SetSize(22, 22)
    swatch:SetPoint("TOPLEFT", 2, -1)
    local swatchEdge = swatch:CreateTexture(nil, "BACKGROUND")
    swatchEdge:SetAllPoints()
    swatchEdge:SetColorTexture(0.8, 0.65, 0.35)
    local swatchFill = swatch:CreateTexture(nil, "ARTWORK")
    swatchFill:SetPoint("TOPLEFT", 2, -2)
    swatchFill:SetPoint("BOTTOMRIGHT", -2, 2)
    swatch:SetScript("OnClick", function()
        local c = db.color
        OpenColorPicker(c.r, c.g, c.b, SetColor)
    end)

    local swatchLabel = colorContent:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    swatchLabel:SetPoint("LEFT", swatch, "RIGHT", 8, 0)
    swatchLabel:SetText("Out-of-range colour")

    local resetColor = MakeButton(colorContent, "Reset", 80)
    resetColor:SetPoint("LEFT", swatchLabel, "RIGHT", 14, 0)
    resetColor:SetScript("OnClick", function()
        local c = db.colorBlind and SAFE_OUT_COLOR or DEFAULT_COLOR
        SetColor(c.r, c.g, c.b)
    end)

    local colorBlind = MakeCheck(colorGroup, "Colour-blind friendly", nil, 2, 0)
    colorBlind:SetScript("OnClick", function(self) SetColorBlind(self:GetChecked()) end)

    local colorDesc = colorContent:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    colorDesc:SetPoint("TOPLEFT", swatch, "BOTTOMLEFT", 0, -8)
    colorDesc:SetText("Click the swatch to change it. Used on buttons, and by the range indicator when nothing reaches. Colour-blind friendly swaps red, gold and green for orange, white and blue.")
    colorGroup:Fit(colorDesc, "full")

    -- Preview
    local previewGroup, previewContent = MakeGroup(page, "Preview", 104, colorGroup, -6)
    local inBtn, inDecor = MakePreviewButton(previewContent, 40, "In range")
    inBtn:SetPoint("TOPLEFT", 30, -4)
    local outBtn, outDecor = MakePreviewButton(previewContent, 40, "Out of range")
    outBtn:SetPoint("LEFT", inBtn, "RIGHT", 90, 0)

    local closeBtn, closeDecor = MakePreviewButton(previewContent, 40, "Too close")
    closeBtn:SetPoint("LEFT", outBtn, "RIGHT", 90, 0)

    return function()
        for key, cb in pairs(radios) do cb:SetChecked(db.style == key) end
        markClose:SetChecked(db.markClose)
        colorBlind:SetChecked(db.colorBlind)
        swatchFill:SetColorTexture(db.color.r, db.color.g, db.color.b)
        ClearDecor(inDecor)
        ClearDecor(outDecor)
        ClearDecor(closeDecor)
        ApplyOutOfRange(outDecor, 30)
        ApplyOutOfRange(closeDecor, 25, db.markClose and 8 or nil)
    end
end

local function BuildArcTab(page)
    local heading = MakeHeading(page, "Range Indicator Options", page, 0)

    -- Style: 2 x 2 grid of choices
    local styleGroup = MakeGroup(page, "Indicator style", 120, heading, -8)
    local styleRadios = {}
    for i, key in ipairs(INDICATORS) do
        local info = INDICATOR_INFO[key]
        local column = (i % 2 == 1) and 1 or 2
        local row = math.floor((i - 1) / 2)
        local cb = MakeCheck(styleGroup, info.label, info.desc, column, -row * 42)
        cb:SetScript("OnClick", function() SetIndicator(key) end)
        styleRadios[key] = cb
    end

    -- Display
    local displayGroup, displayContent = MakeGroup(page, "Display", 200, styleGroup, -6)

    local arcShow = MakeCheck(displayGroup, "Show range indicator",
        "Fills as you close in on your target and shows the distance in yards.", 1, 0)
    arcShow:SetScript("OnClick", function(self) SetOption("arcEnabled", self:GetChecked()) end)

    local arcUnlock = MakeCheck(displayGroup, "Unlock to move",
        "Shows it so you can drag it into place. Nameplate style uses this spot when nameplates are off.", 2, 0)
    arcUnlock:SetScript("OnClick", function(self) SetOption("arcUnlocked", self:GetChecked()) end)

    local targetOnly = MakeCheck(displayGroup, "Only show with a target",
        "Turn off to keep it on screen at all times, even with nothing targeted.", 1, -50)
    targetOnly:SetScript("OnClick", function(self) SetOption("targetOnly", self:GetChecked()) end)

    local combatOnly = MakeCheck(displayGroup, "Only show in combat",
        "Hides it whenever you're not fighting.", 2, -50)
    combatOnly:SetScript("OnClick", function(self) SetOption("combatOnly", self:GetChecked()) end)

    -- How the distance is written: three choices on one row
    local readoutLabel = displayContent:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    readoutLabel:SetPoint("TOPLEFT", 0, -108)
    readoutLabel:SetText("Distance as")
    local readouts = {}
    for i, key in ipairs(READOUTS) do
        local cb = MakeCheck(displayGroup, READOUT_INFO[key], nil, 1, 0)
        cb:ClearAllPoints()
        cb:SetPoint("TOPLEFT", 100 + (i - 1) * 130, -102)
        cb:SetHitRectInsets(0, -96, 0, 0)
        cb:SetScript("OnClick", function() SetReadout(key) end)
        readouts[key] = cb
    end

    local sizeLabel = displayContent:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    PlaceInColumn(sizeLabel, displayContent, 1, -140)
    sizeLabel:SetText("Size")

    local smaller = MakeButton(displayContent, "-", 26)
    smaller:SetPoint("LEFT", sizeLabel, "LEFT", 44, 0)
    smaller:SetScript("OnClick", function() ChangeArcScale(-0.1) end)

    local sizeValue = displayContent:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    sizeValue:SetPoint("LEFT", smaller, "RIGHT", 4, 0)
    sizeValue:SetWidth(50)

    local bigger = MakeButton(displayContent, "+", 26)
    bigger:SetPoint("LEFT", sizeValue, "RIGHT", 4, 0)
    bigger:SetScript("OnClick", function() ChangeArcScale(0.1) end)

    local resetPos = MakeButton(displayContent, "Reset position", 130)
    PlaceInColumn(resetPos, displayContent, 2, -134)
    resetPos:SetScript("OnClick", ResetArcPosition)

    -- Notches
    local notchGroup = MakeGroup(page, "Notches", 90, displayGroup, -6)

    local autoNotches = MakeCheck(notchGroup, "Mark spells on my bars",
        "Gold notches at the range of each spell on your action bars.", 1, 0)
    autoNotches:SetScript("OnClick", function(self) SetOption("autoNotches", self:GetChecked()) end)

    local notchLabels = MakeCheck(notchGroup, "Show notch labels",
        "Prints each notch's label or distance beside it.", 2, 0)
    notchLabels:SetScript("OnClick", function(self) SetOption("notchLabels", self:GetChecked()) end)

    return function()
        for key, cb in pairs(styleRadios) do cb:SetChecked(db.indicator == key) end
        arcShow:SetChecked(db.arcEnabled)
        arcUnlock:SetChecked(db.arcUnlocked)
        targetOnly:SetChecked(db.targetOnly)
        targetOnly:SetEnabled(db.arcEnabled)
        combatOnly:SetChecked(db.combatOnly)
        combatOnly:SetEnabled(db.arcEnabled)
        for key, cb in pairs(readouts) do
            cb:SetChecked(db.readout == key)
            cb:SetEnabled(db.arcEnabled)
        end
        arcUnlock:SetEnabled(db.arcEnabled)
        sizeValue:SetText(math.floor(db.arcScale * 100 + 0.5) .. "%")
        autoNotches:SetChecked(db.autoNotches)
        notchLabels:SetChecked(db.notchLabels)
    end
end

local function BuildNotchesTab(page)
    local heading = MakeHeading(page, "Custom Notches", page, 0)

    -- Add a notch
    local addGroup, addContent = MakeGroup(page, "Add a notch", 128, heading, -8)

    local addDesc = addContent:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    addDesc:SetPoint("TOPLEFT", 0, 0)
    addDesc:SetText("Mark distances that matter to you, like 20 yd for Fire Blast or 8 yd for a Hunter's dead zone. Cream notches on the range indicator are yours. Saved for this character only.")
    addGroup:Fit(addDesc, "full")

    local yardsTitle = addContent:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    yardsTitle:SetPoint("TOPLEFT", 0, -38)
    yardsTitle:SetText("Yards")

    local labelTitle = addContent:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    labelTitle:SetPoint("TOPLEFT", 72, -38)
    labelTitle:SetText("Label (optional)")

    local yardsBox = MakeInput(addContent, "RangeCheckNotchYards", 44, true)
    yardsBox:SetPoint("TOPLEFT", 6, -52)

    local labelBox = MakeInput(addContent, "RangeCheckNotchLabel", 200, false)
    labelBox:SetPoint("TOPLEFT", 78, -52)

    local addBtn = MakeButton(addContent, "Add", 80)
    addBtn:SetPoint("LEFT", labelBox, "RIGHT", 14, 0)

    local errorText = addContent:CreateFontString(nil, "ARTWORK", "GameFontRedSmall")
    errorText:SetPoint("LEFT", addBtn, "RIGHT", 12, 0)
    errorText:SetJustifyH("LEFT")

    local function submit()
        local err = AddNotch(yardsBox:GetText(), strtrim(labelBox:GetText() or ""))
        errorText:SetText(err or "")
        if not err then
            yardsBox:SetText("")
            labelBox:SetText("")
            yardsBox:ClearFocus()
            labelBox:ClearFocus()
        end
    end
    addBtn:SetScript("OnClick", submit)
    yardsBox:SetScript("OnEnterPressed", submit)
    labelBox:SetScript("OnEnterPressed", submit)
    yardsBox:SetScript("OnTabPressed", function() labelBox:SetFocus() end)
    labelBox:SetScript("OnTabPressed", function() yardsBox:SetFocus() end)
    yardsBox:SetScript("OnTextChanged", function() errorText:SetText("") end)

    -- Your notches
    local listGroup, listContent = MakeGroup(page, "Your notches", MAX_CUSTOM_NOTCHES * 26 + 40, addGroup, -6)

    local emptyText = listContent:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    emptyText:SetPoint("TOPLEFT", 2, -4)
    emptyText:SetText("No custom notches yet.")

    local rows = {}
    for i = 1, MAX_CUSTOM_NOTCHES do
        local row = CreateFrame("Frame", nil, listContent)
        row:SetHeight(26)
        row:SetPoint("TOPLEFT", 0, -(i - 1) * 26)
        row:SetPoint("TOPRIGHT", 0, -(i - 1) * 26)

        local stripe = row:CreateTexture(nil, "BACKGROUND")
        stripe:SetAllPoints()
        stripe:SetColorTexture(1, 1, 1, (i % 2 == 1) and 0.04 or 0)

        row.check = CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate")
        row.check:SetSize(22, 22)
        row.check:SetPoint("LEFT", 2, 0)
        row.check:SetScript("OnClick", function(self) ToggleNotch(i, self:GetChecked()) end)

        row.yards = row:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        row.yards:SetPoint("LEFT", row.check, "RIGHT", 6, 0)
        row.yards:SetWidth(54)
        row.yards:SetJustifyH("LEFT")

        row.remove = MakeButton(row, "Remove", 80)
        row.remove:SetPoint("RIGHT", -2, 0)
        row.remove:SetScript("OnClick", function() RemoveNotch(i) end)

        row.label = row:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        row.label:SetPoint("LEFT", row.yards, "RIGHT", 6, 0)
        row.label:SetPoint("RIGHT", row.remove, "LEFT", -10, 0)
        row.label:SetJustifyH("LEFT")
        row.label:SetWordWrap(false)

        rows[i] = row
    end

    return function()
        local notches = charDb.notches
        for i, row in ipairs(rows) do
            local notch = notches[i]
            if notch then
                row.check:SetChecked(notch.on)
                row.yards:SetText(notch.yards .. " yd")
                row.label:SetText(notch.label ~= "" and notch.label or "|cff808080(no label)|r")
                row:Show()
            else
                row:Hide()
            end
        end
        emptyText:SetShown(#notches == 0)
        addBtn:SetEnabled(#notches < MAX_CUSTOM_NOTCHES)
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

local function BuildPickBar()
    local f = CreateFrame("Frame", "RangeCheckPickBar", UIParent, BACKDROP_TEMPLATE)
    f:SetSize(480, 70)
    f:SetPoint("TOP", 0, -110)
    f:SetFrameStrata("FULLSCREEN_DIALOG")
    f:SetBackdrop(PANE_BACKDROP)
    f:SetBackdropColor(0.05, 0.04, 0.03, 0.96)
    f:SetBackdropBorderColor(0.79, 0.64, 0.36)
    tinsert(UISpecialFrames, "RangeCheckPickBar") -- Escape finishes

    local logo = f:CreateTexture(nil, "ARTWORK")
    logo:SetSize(32, 32)
    logo:SetPoint("LEFT", 16, 0)
    logo:SetTexture(ICON_PATH)

    local text = f:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    text:SetPoint("LEFT", logo, "RIGHT", 12, 0)
    text:SetPoint("RIGHT", f, "RIGHT", -110, 0)
    text:SetJustifyH("LEFT")
    text:SetText("Click your action buttons to choose what RangeCheck checks. |cff9d9d9dEscape or Done to finish.|r")

    local done = MakeButton(f, "Done", 80)
    done:SetPoint("RIGHT", -16, 0)
    done:SetScript("OnClick", function() EndPickMode() end)

    f:Hide() -- before OnHide is set: new frames start shown, and hiding this one ends picking
    f:SetScript("OnHide", function() if pick.active then EndPickMode() end end)
    return f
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
    -- Get the options window out of the way so the bars can be clicked.
    for _, name in ipairs({ "SettingsPanel", "InterfaceOptionsFrame", "GameMenuFrame" }) do
        local frame = _G[name]
        if frame and frame:IsShown() then pcall(HideUIPanel, frame) end
    end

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

    pick.bar = pick.bar or BuildPickBar()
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

local SPELL_ROWS, SPELL_COLUMNS = 7, 2 -- as many rows as fit in Blizzard's options window

-- Every range-checked spell currently on your bars, one entry per spell name,
-- plus anything you've picked (even spells the game says have no range) and
-- picked buttons that hold no spell.
local function SpellsOnBars()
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

local function BuildSpellsTab(page)
    local heading = MakeHeading(page, "Spell Options", page, 0)

    -- Mode
    local modeGroup, modeContent = MakeGroup(page, "Range checks apply to", 164, heading, -8)
    local allSpells = MakeCheck(modeGroup, "All spells",
        "Every range-checked spell on your bars. The default.", 1, 0)
    local chosenOnly = MakeCheck(modeGroup, "Only spells I choose",
        "Just the spells you tick below. Handy for melee. Saved for this character.", 2, 0)
    allSpells:SetScript("OnClick", function() charDb.spellMode = "all"; Refresh() end)
    chosenOnly:SetScript("OnClick", function() charDb.spellMode = "chosen"; Refresh() end)

    local pickButton = MakeButton(modeContent, "Pick from my bars", 170)
    PlaceInColumn(pickButton, modeContent, 1, -64)
    pickButton:SetScript("OnClick", StartPickMode)
    local pickNote = modeContent:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    pickNote:SetPoint("LEFT", pickButton, "RIGHT", 12, 0)
    pickNote:SetText("Click the buttons on your bars to add or remove them, or tick spells below.")
    modeGroup:Fit(pickNote, "full", -190)

    local markAll = MakeCheck(modeGroup, "Still mark every button (your choices only steer the range indicator)", nil, 1, -94)
    markAll:SetScript("OnClick", function(self)
        charDb.markAll = self:GetChecked() and true or false
        Refresh()
    end)

    -- The list
    local perPage = SPELL_ROWS * SPELL_COLUMNS
    local listGroup, listContent = MakeGroup(page, "Spells on your bars", SPELL_ROWS * 26 + 82, modeGroup, -6)

    local hint = listContent:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    hint:SetPoint("TOPLEFT", 0, 0)
    hint:SetJustifyV("TOP")
    listGroup:Fit(hint, "full")

    local empty = listContent:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    empty:SetPoint("TOPLEFT", 2, -34)
    empty:SetText("No range-checked spells found on your bars.")

    local pageIndex, entries = 1, {}
    local rows = {}
    for i = 1, perPage do
        local column = ((i - 1) % SPELL_COLUMNS) + 1
        local row = math.floor((i - 1) / SPELL_COLUMNS)
        local cb = CreateFrame("CheckButton", nil, listContent, "UICheckButtonTemplate")
        cb:SetSize(22, 22)
        PlaceInColumn(cb, listContent, column, -30 - row * 26)
        cb:SetHitRectInsets(0, -180, 0, 0)

        cb.icon = listContent:CreateTexture(nil, "ARTWORK")
        cb.icon:SetSize(18, 18)
        cb.icon:SetPoint("LEFT", cb, "RIGHT", 2, 0)
        cb.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)

        cb.label = listContent:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        cb.label:SetPoint("LEFT", cb.icon, "RIGHT", 6, 0)
        cb.label:SetWordWrap(false)
        listGroup:Fit(cb.label, "column", -56)

        cb:SetScript("OnClick", function(self)
            local entry = self.entry
            if not entry then return end
            local store = entry.isPosition and charDb.chosenSlots or charDb.chosenSpells
            store[entry.key] = self:GetChecked() and true or nil
            Refresh()
        end)
        rows[i] = cb
    end

    local prev = MakeButton(listContent, "<", 28)
    prev:SetPoint("BOTTOMLEFT", 0, 0)
    local pageText = listContent:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    pageText:SetPoint("LEFT", prev, "RIGHT", 8, 0)
    local nextBtn = MakeButton(listContent, ">", 28)
    nextBtn:SetPoint("LEFT", pageText, "RIGHT", 8, 0)
    prev:SetScript("OnClick", function() pageIndex = pageIndex - 1; Refresh() end)
    nextBtn:SetScript("OnClick", function() pageIndex = pageIndex + 1; Refresh() end)

    local countText = listContent:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    countText:SetPoint("BOTTOMRIGHT", 0, 6)

    return function()
        local choosing = charDb.spellMode == "chosen"
        allSpells:SetChecked(not choosing)
        chosenOnly:SetChecked(choosing)
        markAll:SetChecked(charDb.markAll)
        markAll:SetEnabled(choosing)

        if choosing then
            hint:SetText("Tick each spell you want range-checked. Spells are matched by name, so every rank counts. " ..
                "Spells on stance or form bars you're not using right now appear when you switch to them.")
        else
            hint:SetText("Switch to \"Only spells I choose\" above to pick spells one at a time.")
        end

        entries = SpellsOnBars()
        local pages = math.max(1, math.ceil(#entries / perPage))
        pageIndex = math.max(1, math.min(pages, pageIndex))
        for i, cb in ipairs(rows) do
            local entry = entries[(pageIndex - 1) * perPage + i]
            cb.entry = entry
            if entry then
                cb.icon:SetTexture(entry.icon)
                cb.icon:SetDesaturated(not choosing)
                cb.label:SetText(entry.name .. "  |cff9d9d9d" .. RangeText(entry) .. "|r")
                cb.label:SetTextColor(choosing and 1 or 0.5, choosing and 1 or 0.5, choosing and 1 or 0.5)
                local store = entry.isPosition and charDb.chosenSlots or charDb.chosenSpells
                cb:SetChecked(store[entry.key] == true)
                cb:SetEnabled(choosing)
                cb:Show()
                cb.icon:Show()
                cb.label:Show()
            else
                cb:Hide()
                cb.icon:Hide()
                cb.label:Hide()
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

        local chosenCount = 0
        for _ in pairs(charDb.chosenSpells) do chosenCount = chosenCount + 1 end
        for _ in pairs(charDb.chosenSlots) do chosenCount = chosenCount + 1 end
        countText:SetText(choosing and (chosenCount .. " chosen") or "")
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
    sub:SetText("Marks action buttons whose spell can't reach your current target.")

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
    local tabNames = { "Buttons", "Range Indicator", "Custom Notches", "Spells" }
    local builders = { BuildButtonsTab, BuildArcTab, BuildNotchesTab, BuildSpellsTab }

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

RC.RegisterPanel, RC.OpenPanel, RC.EndPickMode = RegisterPanel, OpenPanel, EndPickMode
RC.ShowNotice, RC.AfterCombat = ShowNotice, AfterCombat
