local _, addon = ...
local footers, pending = {}, false
local discoveredCombined

local function isBackpack(bag)
    if bag == ContainerFrameCombinedBags or bag == discoveredCombined then return true end
    if bag.GetBagID then
        local id = bag:GetBagID()
        if id ~= nil then return id == 0 end
    end
    if bag == ContainerFrame1 then return true end
    return bag.GetID and bag:GetID() == 0
end

local function attach(bag)
    if not bag or footers[bag] then return end
    local footer = CreateFrame("Frame", nil, bag)
    footer:SetPoint("BOTTOMLEFT", bag, "BOTTOMLEFT", 18, 4)
    footer:SetSize(166, 18)
    footer:EnableMouse(false)
    local edge = footer:CreateTexture(nil, "BACKGROUND")
    edge:SetAllPoints()
    edge:SetColorTexture(0.55, 0.39, 0.14, 1)
    local fill = footer:CreateTexture(nil, "BORDER")
    fill:SetPoint("TOPLEFT", 1, -1)
    fill:SetPoint("BOTTOMRIGHT", -1, 1)
    fill:SetColorTexture(0.08, 0.065, 0.05, 1)
    footer.edge, footer.fill = edge, fill
    local label = footer:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    label:SetPoint("LEFT")
    label:SetJustifyH("LEFT")
    footer.value = label
    footer:Hide()
    footers[bag] = footer
    bag:HookScript("OnShow", function() addon.RefreshBackpackSum() end)
    bag:HookScript("OnSizeChanged", function() addon.RefreshBackpackSum() end)
    bag:HookScript("OnHide", function()
        if discoveredCombined == bag then discoveredCombined = nil end
    end)
end

local function update()
    pending = false
    attach(ContainerFrameCombinedBags)
    attach(ContainerFrame1)
    attach(discoveredCombined)
    local caption
    for bag, footer in pairs(footers) do
        if bag:IsVisible() and isBackpack(bag) then
            local name = bag:GetName()
            local money = bag.MoneyFrame or (name and _G[name .. "MoneyFrame"])
            footer:SetFrameLevel(math.max(bag:GetFrameLevel()+10, money and money:GetFrameLevel()+1 or 0))
            local bottom = bag:GetBottom()
            local combined = bag == ContainerFrameCombinedBags or bag == discoveredCombined
            footer:ClearAllPoints()
            footer.value:ClearAllPoints()
            footer.edge:SetShown(not combined)
            footer.fill:SetShown(not combined)
            if combined then
                local moneyY = money and money:IsVisible() and select(2, money:GetCenter())
                footer:SetSize(166, 18)
                footer:SetPoint("LEFT", bag, "BOTTOMLEFT", 18, moneyY and bottom and moneyY - bottom or 13)
                footer.value:SetPoint("LEFT")
            else
                -- Extend only our own frame. WoW owns bag stacking and the cash line.
                local width = math.max(166, bag:GetWidth() - 12)
                footer:SetSize(width, 22)
                if bottom and bottom >= 24 then
                    footer:SetPoint("TOP", bag, "BOTTOM", 0, -2)
                elseif (bag:GetLeft() or 0) >= width + 2 then
                    footer:SetPoint("BOTTOMRIGHT", bag, "BOTTOMLEFT", -2, 3)
                else
                    footer:SetPoint("BOTTOMLEFT", bag, "BOTTOMRIGHT", 2, 3)
                end
                footer.value:SetPoint("CENTER")
            end
            if not caption then
                local sum = addon.BackpackSaleEstimate()
                caption = "|cffffd681Bag sum|r  " .. (sum and addon.CardMoney(sum) or "—")
            end
            footer.value:SetText(caption)
            footer:Show()
        else
            footer:Hide()
        end
    end
end

function addon.RefreshBackpackSum()
    if pending then return end
    pending = true
    C_Timer.After(0, update)
end

local events = CreateFrame("Frame")
for _, event in ipairs({"PLAYER_LOGIN","ADDON_LOADED","BAG_OPEN","BAG_UPDATE_DELAYED","GET_ITEM_INFO_RECEIVED"}) do
    events:RegisterEvent(event)
end
local function findCombined(bag)
    if not bag:IsVisible() then return end
    local title = bag.TitleText or bag.TitleContainer and bag.TitleContainer.TitleText
    if title and title.GetText then
        local text = title:GetText()
        if text and (text == "Combined Backpack" or text == BAG_NAME_BACKPACK_COMBINED) then
            discoveredCombined = bag
        end
    end
end

events:SetScript("OnEvent", function(_, event)
    if event == "BAG_OPEN" and not discoveredCombined and not ContainerFrameCombinedBags then
        C_Timer.After(0, function()
            for _, frame in ipairs({UIParent:GetChildren()}) do findCombined(frame) end
            addon.RefreshBackpackSum()
        end)
    end
    addon.RefreshBackpackSum()
end)
