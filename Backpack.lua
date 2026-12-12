local _, addon = ...
local footers, pending = {}, false
local discoveredCombined

local function isBackpack(bag)
    if bag == ContainerFrameCombinedBags or bag == discoveredCombined then return true end
    if bag.GetBagID and bag:GetBagID() == 0 then return true end
    if bag == ContainerFrame1 then return true end
    return bag.GetID and bag:GetID() == 0
end

local function attach(bag)
    if not bag or footers[bag] then return end
    local footer = CreateFrame("Frame", nil, bag)
    footer:SetPoint("BOTTOMLEFT", bag, "BOTTOMLEFT", 18, 4)
    footer:SetSize(166, 18)
    footer:EnableMouse(false)
    local label = footer:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    label:SetPoint("LEFT")
    label:SetJustifyH("LEFT")
    footer.value = label
    footer:Hide()
    footers[bag] = footer
    bag:HookScript("OnShow", function() addon.RefreshBackpackSum() end)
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
            local moneyY = money and money:IsVisible() and select(2, money:GetCenter())
            footer:ClearAllPoints()
            footer:SetPoint("LEFT", bag, "BOTTOMLEFT", 18, moneyY and bottom and moneyY - bottom or 13)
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
