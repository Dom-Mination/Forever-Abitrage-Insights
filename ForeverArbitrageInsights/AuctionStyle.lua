local _, addon = ...

local function inset(parent, x, y, width, height)
    local panel = CreateFrame("Frame", nil, parent, "InsetFrameTemplate")
    panel:SetPoint("TOPLEFT", x, -y)
    panel:SetSize(width, height)
    return panel
end

-- A dark leather band and a single brass impression sit inside the native inset.
local function headerBand(panel, height, engraved)
    local leather = panel:CreateTexture(nil, "ARTWORK")
    leather:SetPoint("TOPLEFT", 4, -4)
    leather:SetPoint("TOPRIGHT", -4, -4)
    leather:SetHeight(height)
    leather:SetTexture("Interface\\DialogFrame\\UI-DialogBox-Background")
    leather:SetVertexColor(0.72, 0.55, 0.43)
    local light = panel:CreateTexture(nil, "ARTWORK", nil, 1)
    light:SetAllPoints(leather)
    light:SetTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
    light:SetVertexColor(0.64, 0.35, 0.16, 0.46)
    local lip = panel:CreateTexture(nil, "ARTWORK", nil, 2)
    lip:SetPoint("BOTTOMLEFT", leather)
    lip:SetPoint("BOTTOMRIGHT", leather)
    lip:SetHeight(1)
    lip:SetColorTexture(0.84, 0.66, 0.39, 0.48)
    if engraved then
        local stamp = panel:CreateTexture(nil, "ARTWORK", nil, 3)
        stamp:SetPoint("RIGHT", leather, "RIGHT", -5, 0)
        stamp:SetSize(76, 25)
        stamp:SetTexture("Interface\\AddOns\\ForeverArbitrageInsights\\Media\\Scales")
        stamp:SetAlpha(0.82)
    end
end

function addon.AuctionPanel(page, x, y, width, height, title)
    local panel = inset(page, x, y, width, height)
    headerBand(panel, 26, width >= 350)

    local caption = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    caption:SetPoint("TOPLEFT", 13, -10)
    caption:SetTextColor(1, 0.83, 0.52)
    caption:SetText(title)
    return panel
end

function addon.AuctionMetric(page, x, y, width, title, height)
    local panel = addon.AuctionPanel(page, x, y, width, height or 65, title)
    local value = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
    value:SetPoint("TOPLEFT", 13, -39)
    value:SetWidth(width - 26)
    value:SetJustifyH("LEFT")
    value:SetWordWrap(false)
    value:SetTextColor(1, 0.95, 0.83)
    value:SetText("—")
    return value, panel
end

function addon.AuctionList(page, top, bottom, columns, rowHeight, rowCount, width)
    local panel = inset(page, 18, top, width or 944, bottom - top)
    headerBand(panel, 24, false)

    for index = 2, #columns do
        local separator = panel:CreateTexture(nil, "OVERLAY")
        separator:SetPoint("TOPLEFT", columns[index] - 24, -5)
        separator:SetSize(1, 22)
        separator:SetColorTexture(0.58, 0.50, 0.38, 0.42)
    end

    for index = 2, rowCount, 2 do
        local stripe = panel:CreateTexture(nil, "ARTWORK")
        local y = -(28 + (index - 1) * rowHeight)
        stripe:SetPoint("TOPLEFT", 4, y)
        stripe:SetPoint("TOPRIGHT", -4, y)
        stripe:SetHeight(rowHeight)
        stripe:SetColorTexture(0.73, 0.64, 0.49, 0.055)
    end

    -- Keep the table coordinates relative to the page while drawing above its inset.
    local foreground = CreateFrame("Frame", nil, panel)
    foreground:SetAllPoints(page)
    return foreground, panel
end

function addon.CreateMoneyInput(parent, x, y)
    local fields = {}
    local sizes = { 57, 31, 31 }
    local suffixes = { "g", "s", "c" }
    local offset = x
    for index, suffix in ipairs(suffixes) do
        local box = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
        box:SetPoint("TOPLEFT", offset, -y)
        box:SetSize(sizes[index], 23)
        box:SetAutoFocus(false)
        box:SetNumeric(true)
        box:SetMaxLetters(index == 1 and 6 or 2)
        box:SetScript("OnEscapePressed", box.ClearFocus)
        box:SetScript("OnEnterPressed", box.ClearFocus)
        local unit = parent:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        unit:SetPoint("LEFT", box, "RIGHT", 1, 0)
        if index == 2 then unit:SetTextColor(0.85, 0.89, 0.96)
        elseif index == 3 then unit:SetTextColor(0.96, 0.67, 0.46) end
        unit:SetText(suffix)
        fields[index] = box
        offset = offset + sizes[index] + 18
    end
    local updating
    local control = {}
    function control:GetCopper()
        local values = {}
        for index, box in ipairs(fields) do
            local value = box:GetText()
            values[index] = value == "" and 0 or tonumber(value)
        end
        return addon.JoinCopper(values[1], values[2], values[3])
    end
    function control:SetCopper(value)
        updating = true
        local gold, silver, copper = addon.SplitCopper(value or 0)
        fields[1]:SetText(value and tostring(gold) or "")
        fields[2]:SetText(value and tostring(silver) or "")
        fields[3]:SetText(value and tostring(copper) or "")
        updating = false
    end
    function control:OnChange(callback)
        for _, box in ipairs(fields) do
            box:SetScript("OnTextChanged", function() if not updating then callback() end end)
        end
    end
    return control
end

function addon.ItemArtwork(parent, x, y, size)
    local edge = parent:CreateTexture(nil, "BORDER")
    edge:SetSize(size + 4, size + 4)
    edge:SetPoint("TOPLEFT", x - 2, -y + 2)
    edge:SetColorTexture(0.60, 0.43, 0.22, 0.85)
    local icon = parent:CreateTexture(nil, "ARTWORK")
    icon:SetSize(size, size)
    icon:SetPoint("TOPLEFT", x, -y)
    icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    local bevel = parent:CreateTexture(nil, "ARTWORK", nil, 1)
    bevel:SetPoint("CENTER", icon)
    bevel:SetSize(size * 1.55, size * 1.55)
    bevel:SetTexture("Interface\\Buttons\\UI-Quickslot2")
    return function(itemID, asset, show)
        local fallback = 134400
        local static = C_Item and C_Item.GetItemInfoInstant
        if not asset and static and itemID then asset = select(5, static(itemID)) end
        icon:SetTexture(asset or fallback)
        icon:SetShown(show == true)
        edge:SetShown(show == true)
        bevel:SetShown(show == true)
    end
end

function addon.CreateActionButton(parent)
    local button = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    -- Keep the client's sculpted button art, including its pressed and disabled states.
    button:SetNormalFontObject("GameFontNormal")
    button:SetHighlightFontObject("GameFontHighlight")
    return button
end
