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

local coinIcons = {}
for _, metal in ipairs({"Gold", "Silver", "Copper"}) do
    coinIcons[metal] = "|TInterface\\MoneyFrame\\UI-" .. metal .. "Icon:12:12:1:0|t"
end

function addon.CardMoney(value)
    local amount = math.abs(value)
    local gold, silver, copper = addon.SplitCopper(amount)
    local parts = {}
    if gold > 0 then parts[#parts + 1] = gold .. coinIcons.Gold end
    if silver > 0 then parts[#parts + 1] = silver .. coinIcons.Silver end
    local remainder = copper + amount % 1
    if remainder > 0 or #parts == 0 then
        local digits = remainder % 1 == 0 and tostring(copper) or string.format("%.2f", remainder)
        parts[#parts + 1] = digits .. coinIcons.Copper
    end
    return (value < 0 and "−" or "") .. table.concat(parts, "  ")
end

function addon.PayoutDifference(gain, formatMoney, compact)
    if gain == nil then return "—" end
    if gain == 0 then return "Same payout" end
    local winner = gain > 0 and "AH" or "Vendor"
    local amount = formatMoney(math.abs(gain))
    if compact then return winner .. " +" .. amount end
    return winner .. " pays " .. amount .. " more"
end

local coin = addon.CardMoney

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

function addon.ShouldAuctionAt(ask, vendor, units)
    if not ask or vendor == nil then return false end
    local net = addon.NetCopper(math.floor(ask * units), addon.Assumptions().commission)
    return net > vendor * units
end

function addon.CardSection(tooltip, title)
    tooltip:AddLine(" ")
    tooltip:AddLine(title, 1, 0.82, 0.47)
end

function addon.CardValue(tooltip, label, value)
    tooltip:AddDoubleLine(label, value, 0.76, 0.79, 0.82, 1, 1, 1)
end

local function verdict(tooltip, snapshot, id, link, vendor, blocked, count)
    local ask = not blocked and addon.MatchingListingLow(snapshot, {id=id, link=link})
    local units = count or 1
    local caption, r, g, b = "Price unavailable", 0.8, 0.8, 0.8
    if blocked and vendor ~= nil then
        caption = vendor > 0 and "Vendor it" or "No resale value"
    elseif ask and vendor ~= nil then
        caption = addon.ShouldAuctionAt(ask, vendor, units) and "Auction it" or "Vendor it"
    end
    if caption == "Auction it" then r,g,b = 0.45,0.95,0.48 end
    if caption == "Vendor it" then r,g,b = 1,0.42,0.38 end
    tooltip:AddDoubleLine("Auction Insights", caption, 1,0.82,0.52,r,g,b)
end

local function addPrice(tooltip, entry, isBag, context)
    local settings = addon.Assumptions()
    if settings.bagTooltips == false or not entry.itemID then return end
    local id, link, count = entry.itemID, entry.hyperlink, entry.stackCount
    local lookup = C_Item and C_Item.GetItemInfo or GetItemInfo
    local vendor, binding
    if lookup then
        local price, _, _, bind = select(11, lookup(link or id))
        vendor, binding = addon.VendorPayout(id, price, entry.hasNoValue), bind
    end
    local pickup = binding == (Enum and Enum.ItemBind and Enum.ItemBind.OnAcquire or 1)
    local blocked = entry.isBound or pickup
    local unknownBinding = (context == "equipped" and entry.isBound == nil) or (context == "loot" and binding == nil)
    local snapshot = not blocked and not unknownBinding and addon.GetSnapshot()
    tooltip:AddLine(" ")
    verdict(tooltip, snapshot, id, link, vendor, blocked, count)
    local unit = snapshot and addon.LowestScannedAsk(snapshot, id)
    if not blocked and not unknownBinding then
        local ask = snapshot and "No listing in last scan" or "Scan the Auction House first"
        if unit then ask = coin(unit) end
        addon.CardValue(tooltip, context == "equipped" and "AH replacement / unit" or "AH low / unit", ask)
    end
    addon.CardValue(tooltip, "Vendor / unit", vendor and coin(vendor) or "Unavailable")
    if blocked or unknownBinding then
        tooltip:AddLine(entry.isBound and "Soulbound" or pickup and "Bind on pickup" or "Binding unknown", 0.76, 0.79, 0.82)
    elseif unit and not addon.HasComparableAuctionVariants(id) then
        tooltip:AddLine("Gear with different stats can have different prices.", 0.76, 0.79, 0.82, true)
    elseif unit and count and isBag then
        local net = addon.NetCopper(math.floor(unit * count), settings.commission)
        addon.CardValue(tooltip, string.format("After AH cut (%d items)", count), coin(net))
        if vendor and vendor > 0 then
            local gain = net - vendor * count
            addon.CardValue(tooltip, "If auction sells", addon.PayoutDifference(gain, coin))
        end
    elseif unit and count and count > 1 then
        addon.CardValue(tooltip, string.format("At scanned ask (%d items)", count), coin(unit * count))
    end
    if snapshot then
        tooltip:AddLine(date("Scanned %m/%d %H:%M", snapshot.timestamp) .. (isBag and "   •   Before deposits" or ""), 0.67, 0.69, 0.72)
    end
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
    if addon.Assumptions().bagTooltips == false then return end
    if link then
        local id = link:match("^item:(%d+)") or link:match("|Hitem:(%d+)")
        if not id then return end
        itemID = tonumber(id)
    end
    if not itemID then return end

    return addPrice(tooltip, {itemID=itemID, hyperlink=link, isBound=bound}, false, context)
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
            addItemValues(tooltip, link)
        end)
    end
    if ItemRefTooltip and ItemRefTooltip.SetHyperlink then
        hooksecurefunc(ItemRefTooltip, "SetHyperlink", function(tooltip, link)
            addItemValues(tooltip, link)
        end)
    end
    if GameTooltip.SetLootItem then
        hooksecurefunc(GameTooltip, "SetLootItem", function(tooltip, slot)
            addLootValues(tooltip, slot)
        end)
    end
    if GameTooltip.SetInventoryItem then
        hooksecurefunc(GameTooltip, "SetInventoryItem", function(tooltip, unit, slot)
            addEquippedValues(tooltip, unit, slot)
        end)
    end
    if GameTooltip.SetBagItem then
        hooksecurefunc(GameTooltip, "SetBagItem", function(tooltip, bag, slot)
            addBagPrice(tooltip, bag, slot)
        end)
    end
    for _, method in ipairs({ "SetRecipeReagentItem", "SetRecipeResultItem" }) do
        if GameTooltip[method] then
            hooksecurefunc(GameTooltip, method, function(tooltip, recipeID, slotID)
                recipeItem(tooltip, method:gsub("^Set", "Get"), { recipeID, slotID })
            end)
        end
    end
end
