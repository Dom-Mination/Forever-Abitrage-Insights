local _, addon = ...

local pricedSnapshot
local lowestAsks = {}

function addon.LowestScannedAsk(snapshot, itemID)
    if snapshot ~= pricedSnapshot then
        pricedSnapshot = snapshot
        lowestAsks = {}
    end
    local cached = lowestAsks[itemID]
    if cached ~= nil then return cached end

    local item = snapshot.items[itemID]
    local lowest
    if item then
        for quantity, prices in pairs(item.stacks) do
            for buyout in pairs(prices) do
                local unit = buyout / quantity
                if not lowest or unit < lowest then lowest = unit end
            end
        end
    end
    lowestAsks[itemID] = lowest
    return lowest
end

local coin = addon.FormatCopper

function addon.MatchingListingLow(snapshot, item)
    local market = snapshot and item and snapshot.items[item.id]
    if not market then return end
    if addon.HasComparableAuctionVariants(item.id) then return addon.LowestScannedAsk(snapshot, item.id) end
    local key = addon.AuctionVariantKey(item.link)
    if not key then return end
    if market.variantLows then return market.variantLows[key] end
    -- An older single-listing snapshot has an unambiguous link and price.
    if market.listings == 1 and key == addon.AuctionVariantKey(market.link) then
        return addon.LowestScannedAsk(snapshot, item.id)
    end
end

local function verdict(tooltip, snapshot, id, link, vendor, blocked, count)
    local ask = not blocked and addon.MatchingListingLow(snapshot, {id=id, link=link})
    local units = count or 1
    local caption, r, g, b = "Price unavailable", 0.8, 0.8, 0.8
    if blocked and vendor ~= nil then
        caption = vendor > 0 and "Vendor it" or "No resale value"
    elseif ask and vendor ~= nil then
        local net = addon.NetCopper(math.floor(ask * units), addon.Assumptions().commission)
        caption = net > vendor * units and "Auction it" or "Vendor it"
    end
    if caption == "Auction it" then r,g,b = 0.45,0.95,0.48 end
    if caption == "Vendor it" then r,g,b = 1,0.42,0.38 end
    tooltip:AddDoubleLine("If selling", caption, 1,0.82,0.52,r,g,b)
end

local function addPrice(tooltip, entry, isBag)
    local settings = addon.Assumptions()
    if settings.bagTooltips == false or not entry.itemID then return end
    local snapshot = addon.GetSnapshot()
    local lookup = C_Item and C_Item.GetItemInfo or GetItemInfo
    local vendor, binding
    if lookup then
        local price, _, _, bind = select(11, lookup(entry.hyperlink or entry.itemID))
        vendor, binding = addon.VendorPayout(entry.itemID, price, entry.hasNoValue), bind
    end
    local blocked = entry.isBound or binding == (Enum and Enum.ItemBind and Enum.ItemBind.OnAcquire or 1)
    verdict(tooltip, snapshot, entry.itemID, entry.hyperlink, vendor, blocked, entry.stackCount)
    if blocked then return true end
    local unit = snapshot and addon.LowestScannedAsk(snapshot, entry.itemID)
    if not unit then return true end
    local unitPrice = unit % 1 == 0 and coin(unit) or string.format("%.2fc", unit)
    tooltip:AddDoubleLine("Insights AH low / unit", unitPrice, 0.90, 0.76, 0.43, 1, 1, 1)
    if not addon.HasComparableAuctionVariants(entry.itemID) then
        tooltip:AddLine("Scanned by item ID; gear variants can have different prices.", 0.90, 0.76, 0.43)
        return true
    end
    if not isBag then
        if entry.stackCount and entry.stackCount > 1 then
            tooltip:AddDoubleLine(string.format("At scanned ask ×%d", entry.stackCount),
                coin(unit * entry.stackCount), 0.90, 0.76, 0.43, 1, 1, 1)
        end
        tooltip:AddLine(date("Scanned %m/%d %H:%M", snapshot.timestamp), 0.62, 0.62, 0.62)
        return true
    end

    local gross = math.floor(unit * entry.stackCount)
    local commission = settings.commission
    local net = addon.NetCopper(gross, commission)
    tooltip:AddDoubleLine(string.format("Stack net ×%d", entry.stackCount), coin(net),
        0.90, 0.76, 0.43, 1, 1, 1)

    if C_Item and C_Item.IsItemDataCachedByID and C_Item.IsItemDataCachedByID(entry.itemID) and C_Item.GetItemInfo then
        local vendor = addon.VendorPayout(entry.itemID, (select(11, C_Item.GetItemInfo(entry.hyperlink or entry.itemID))), entry.hasNoValue)
        if vendor and vendor > 0 then
            local delta = net - vendor * entry.stackCount
            local sign = delta < 0 and "−" or delta > 0 and "+" or ""
            local red, green = delta < 0 and 1 or 0.45, delta < 0 and 0.42 or 0.90
            tooltip:AddDoubleLine("vs vendor", sign .. coin(math.abs(delta)), 0.72, 0.72, 0.72, red, green, 0.45)
        end
    end
    tooltip:AddLine(date("Scanned %m/%d %H:%M • deposit excluded", snapshot.timestamp), 0.62, 0.62, 0.62)
    return true
end

local function addBagPrice(tooltip, bag, slot)
    if type(bag) ~= "number" or type(slot) ~= "number" or not C_Container then return end
    local entry = C_Container.GetContainerItemInfo(bag, slot)
    if not entry or not entry.stackCount or entry.stackCount < 1 then return end
    return addPrice(tooltip, entry, true)
end

local function recipeItem(tooltip, getter, args, data)
    local recipeID, slotID = args[1], args[2]
    local itemID = data and data.id
    local count
    local api = C_TradeSkillUI
    if api and api.GetRecipeSchematic and type(recipeID) == "number" then
        local schematic = api.GetRecipeSchematic(recipeID, false)
        if schematic then
            if getter == "GetRecipeReagentItem" then
                for _, slot in ipairs(schematic.reagentSlotSchematics or {}) do
                    if slot.dataSlotIndex == slotID then
                        local reagent = slot.reagents and slot.reagents[1]
                        if reagent and (itemID or #slot.reagents == 1) then
                            itemID = itemID or reagent.itemID
                            count = slot.quantityRequired
                        end
                        break
                    end
                end
            else
                itemID = itemID or schematic.outputItemID
                count = schematic.quantityMin
            end
        end
    end
    if itemID then return addPrice(tooltip, { itemID = itemID, stackCount = count }, false) end
end

local function isProfessionTooltip(tooltip)
    local profession = ProfessionsFrame
    if not profession or not tooltip.GetOwner then return false end
    local owner = tooltip:GetOwner()
    while owner do
        if owner == profession then return true end
        owner = owner.GetParent and owner:GetParent()
    end
    return false
end

local function addItemValues(tooltip, link, itemID, context, bound)
    local equipped = context == "equipped"
    if addon.Assumptions().bagTooltips == false then return end
    if link then
        local id = link:match("^item:(%d+)") or link:match("|Hitem:(%d+)")
        if not id then return end
        itemID = tonumber(id)
    end
    if not itemID then return end

    local lookup = C_Item and C_Item.GetItemInfo or GetItemInfo
    local vendor, bindType
    if lookup then
        local price, _, _, binding = select(11, lookup(link or itemID))
        vendor, bindType = addon.VendorPayout(itemID, price), binding
    end
    local onPickup = Enum and Enum.ItemBind and Enum.ItemBind.OnAcquire or 1
    local snapshot, unit
    if bound then
        tooltip:AddLine("Soulbound • Cannot be auctioned", 0.90, 0.76, 0.43)
    elseif bindType == onPickup then
        tooltip:AddLine("Bind on pickup • Cannot be auctioned", 0.90, 0.76, 0.43)
    elseif context == "loot" and bindType == nil then
        tooltip:AddLine("Loot binding unavailable", 0.90, 0.76, 0.43)
    elseif equipped and bound == nil then
        tooltip:AddLine("Equipped item binding unavailable", 0.90, 0.76, 0.43)
    else
        snapshot = addon.GetSnapshot()
        unit = snapshot and addon.LowestScannedAsk(snapshot, itemID)
        local ask = snapshot and "No listing in last scan" or "Scan the Auction House first"
        if unit then ask = unit % 1 == 0 and coin(unit) or string.format("%.2fc", unit) end
        tooltip:AddDoubleLine(equipped and "AH replacement / unit" or "Insights AH low / unit", ask, 0.90, 0.76, 0.43, 1, 1, 1)
    end
    verdict(tooltip, snapshot, itemID, link, vendor, bound or bindType == onPickup)
    tooltip:AddDoubleLine("Vendor sell / unit", vendor and coin(vendor) or "Unavailable",
        0.90, 0.76, 0.43, 1, 1, 1)
    if snapshot then
        local note = date("Scanned %m/%d %H:%M", snapshot.timestamp)
        if unit and not addon.HasComparableAuctionVariants(itemID) then note = note .. " • Gear variants share this AH low." end
        tooltip:AddLine(note, 0.62, 0.62, 0.62)
    end
    return true
end

local function addEquippedValues(tooltip, unit, slot, itemID)
    if unit ~= "player" or type(slot) ~= "number" then return end
    local link = GetInventoryItemLink and GetInventoryItemLink(unit, slot)
    if not link and not itemID then return end
    local bound
    if ItemLocation and ItemLocation.CreateFromEquipmentSlot and C_Item and C_Item.IsBound then
        local location = ItemLocation:CreateFromEquipmentSlot(slot)
        if location and location:IsValid() then bound = C_Item.IsBound(location) end
    end
    return addItemValues(tooltip, link, itemID, "equipped", bound)
end

local function addLootValues(tooltip, slot, itemID)
    if type(slot) ~= "number" or slot < 1 then return end
    local link = GetLootSlotLink and GetLootSlotLink(slot)
    return addItemValues(tooltip, link, itemID, "loot")
end

local itemType = Enum and Enum.TooltipDataType and Enum.TooltipDataType.Item
if TooltipDataProcessor and C_TooltipInfo and itemType then
    TooltipDataProcessor.AddTooltipPostCall(itemType, function(tooltip, data)
        if tooltip == ItemRefTooltip then
            local source = tooltip.processingInfo or tooltip.info
            if source and source.excludeLines then return end
            local link = source and source.getterName == "GetHyperlink" and source.getterArgs and source.getterArgs[1]
            if type(link) ~= "string" then
                link = nil
                if tooltip.GetItem then link = select(2, tooltip:GetItem()) end
            end
            addItemValues(tooltip, link, data and data.id)
            return
        end
        if tooltip ~= GameTooltip then return end
        local source = tooltip.info or tooltip.processingInfo
        if not source or not source.getterArgs or source.excludeLines then return end
        local getter, args = source.getterName, source.getterArgs
        if getter == "GetBagItem" then
            addBagPrice(tooltip, args[1], args[2])
        elseif getter == "GetLootItem" then
            addLootValues(tooltip, args[1], data and data.id)
        elseif getter == "GetInventoryItem" then
            addEquippedValues(tooltip, args[1], args[2], data and data.id)
        elseif getter == "GetRecipeReagentItem" or getter == "GetRecipeResultItem" then
            recipeItem(tooltip, getter, args, data)
        elseif getter == "GetHyperlink" and type(args[1]) == "string" then
            addItemValues(tooltip, args[1])
        elseif isProfessionTooltip(tooltip) then
            local itemID = data and data.id
            if not itemID and getter == "GetItemByID" then itemID = args[1] end
            if not itemID and getter == "GetHyperlink" and type(args[1]) == "string" then
                itemID = tonumber(args[1]:match("item:(%d+)"))
            end
            if itemID then addPrice(tooltip, { itemID = itemID }, false) end
        elseif getter == "GetItemByID" then
            addItemValues(tooltip, nil, args[1])
        elseif data and data.id then
            addItemValues(tooltip, nil, data.id)
        end
    end)
elseif GameTooltip then
    if GameTooltip.SetHyperlink then
        hooksecurefunc(GameTooltip, "SetHyperlink", function(tooltip, link)
            if addItemValues(tooltip, link) then tooltip:Show() end
        end)
    end
    if ItemRefTooltip and ItemRefTooltip.SetHyperlink then
        hooksecurefunc(ItemRefTooltip, "SetHyperlink", function(tooltip, link)
            if addItemValues(tooltip, link) then tooltip:Show() end
        end)
    end
    if GameTooltip.SetLootItem then
        hooksecurefunc(GameTooltip, "SetLootItem", function(tooltip, slot)
            if addLootValues(tooltip, slot) then tooltip:Show() end
        end)
    end
    if GameTooltip.SetInventoryItem then
        hooksecurefunc(GameTooltip, "SetInventoryItem", function(tooltip, unit, slot)
            if addEquippedValues(tooltip, unit, slot) then tooltip:Show() end
        end)
    end
    if GameTooltip.SetBagItem then
        hooksecurefunc(GameTooltip, "SetBagItem", function(tooltip, bag, slot)
            if addBagPrice(tooltip, bag, slot) then tooltip:Show() end
        end)
    end
    for _, method in ipairs({ "SetRecipeReagentItem", "SetRecipeResultItem" }) do
        if GameTooltip[method] then
            hooksecurefunc(GameTooltip, method, function(tooltip, recipeID, slotID)
                if recipeItem(tooltip, method:gsub("^Set", "Get"), { recipeID, slotID }) then tooltip:Show() end
            end)
        end
    end
end
