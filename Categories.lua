local _, addon = ...

addon.MarketCategories = { "All", "Metal & stone", "Herbs", "Leather", "Cloth", "Food & fish",
    "Enchanting", "Other materials", "Consumables", "Gear", "Recipes", "Other" }
local materialTypes = {
    [5] = "Cloth", [6] = "Leather", [7] = "Metal & stone",
    [8] = "Food & fish", [9] = "Herbs", [12] = "Enchanting",
}

-- Forever merchants refuse Blinding Powder even when item data returns a price.
function addon.VendorPayout(id, price, hasNoValue)
    if id == 5530 or hasNoValue then return 0 end
    return price
end

function addon.MarketCategory(itemID)
    if not itemID or not C_Item or not C_Item.GetItemInfoInstant then return "Other" end
    local _, _, _, _, _, class, subclass = C_Item.GetItemInfoInstant(itemID)
    if class == 7 then return materialTypes[subclass] or "Other materials" end
    if class == 0 then return "Consumables" end
    if class == 2 or class == 4 then return "Gear" end
    if class == 9 then return "Recipes" end
    return "Other"
end

function addon.NextMarketCategory(current)
    for index, category in ipairs(addon.MarketCategories) do
        if category == current then return addon.MarketCategories[index + 1] or "All" end
    end
    return "All"
end

function addon.HasComparableAuctionVariants(itemID)
    -- A scan aggregates by item ID. Equipment suffixes share IDs, so that
    -- aggregate cannot establish a like-for-like acquisition and resale.
    return addon.MarketCategory(itemID) ~= "Gear"
end

function addon.AuctionVariantKey(link)
    if not link then return end
    local payload = link:match("|H(item:[^|]+)|h") or link:match("^(item:.*)$")
    if not payload then return end
    -- Plain copies can differ only by their instance ID. Preserve random suffix
    -- seeds and every price-relevant modifier when matching equipment.
    local fields = {}
    for value in (payload .. ":"):gmatch("(.-):") do fields[#fields + 1] = value end
    if #fields >= 9 and (tonumber(fields[8]) or 0) == 0 then fields[9] = "" end
    return table.concat(fields, ":")
end
