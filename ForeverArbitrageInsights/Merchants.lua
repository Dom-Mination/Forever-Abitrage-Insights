local _, addon = ...
local events = CreateFrame("Frame")
local visiting = false

local function characterPrices()
    local db = addon.Database()
    db.merchantPrices = db.merchantPrices or {}
    local guid = UnitGUID("player")
    if not guid then return {} end
    db.merchantPrices[guid] = db.merchantPrices[guid] or {}
    return db.merchantPrices[guid]
end

function addon.MerchantPrices()
    local activeBuild = select(2, GetBuildInfo())
    local prices = {}
    local cutoff = time() - 7 * 86400
    for id, item in pairs(characterPrices()) do
        if item.build == activeBuild and item.timestamp >= cutoff then prices[id] = item end
    end
    return prices
end

local function readMerchant()
    if not visiting or not GetMerchantNumItems or not GetMerchantItemLink
        or not C_MerchantFrame or not C_MerchantFrame.GetItemInfo then return end
    local prices = characterPrices()
    local build = select(2, GetBuildInfo())
    local merchant = UnitName("npc") or "Merchant"
    local timestamp = time()
    for index = 1, GetMerchantNumItems() do
        local item = C_MerchantFrame.GetItemInfo(index)
        if item and item.isPurchasable ~= false and not item.hasExtendedCost and item.numAvailable == -1
            and item.price and item.price > 0 and item.stackCount and item.stackCount > 0 then
            local link = GetMerchantItemLink(index)
            local id = link and tonumber(link:match("|Hitem:(%d+)"))
            if id then
                prices[id] = {
                    name = item.name, merchant = merchant, size = item.stackCount, copper = item.price,
                    build = build, timestamp = timestamp,
                }
            end
        end
    end
end

-- Compare buyback contents across one visit. Items bought back before leaving
-- disappear from the difference. The player confirms attribution to their lot.
local function buybacks()
    if not GetNumBuybackItems or not GetBuybackItemInfo or not GetBuybackItemLink then return end
    local counts = {}
    for slot = 1, GetNumBuybackItems() do
        local link = GetBuybackItemLink(slot)
        local id = link and tonumber(link:match("item:(%d+)"))
        local _, _, copper, units = GetBuybackItemInfo(slot)
        if id and copper and units and units > 0 then
            local key = table.concat({id,units,copper},":")
            local row = counts[key] or {id=id,units=units,copper=copper,count=0}
            row.count = row.count+1
            counts[key]=row
        end
    end
    return counts
end

local opening, latest
local function collectReceipts()
    if not opening or not latest then return end
    local totals = {}
    for key,row in pairs(latest) do
        local added = row.count-(opening[key] and opening[key].count or 0)
        if added > 0 then
            local total=totals[row.id] or {units=0,copper=0}
            total.units,total.copper=total.units+row.units*added,total.copper+row.copper*added
            totals[row.id]=total
        end
    end
    local candidates={}
    for _,entry in ipairs(addon.Database().tradePlans or {}) do
        if totals[entry.itemID] and entry.route=="vendor" and entry.character==UnitGUID("player")
            and entry.market==addon.MarketName() and addon.TradeBalance(entry.trade)>0 then
            if candidates[entry.itemID] == nil then candidates[entry.itemID]=entry else candidates[entry.itemID]=false end
        end
    end
    for id,total in pairs(totals) do
        local entry=candidates[id]
        if entry then
            local old=entry.vendorReceipt
            if old then total.units,total.copper=total.units+old.units,total.copper+old.copper end
            if total.units<=addon.TradeBalance(entry.trade) then entry.vendorReceipt=total end
        end
    end
end

events:RegisterEvent("MERCHANT_SHOW")
events:RegisterEvent("MERCHANT_UPDATE")
events:RegisterEvent("MERCHANT_CLOSED")
events:SetScript("OnEvent", function(_, event)
    if event == "MERCHANT_SHOW" then
        opening = buybacks()
        latest = opening
        visiting = true
        readMerchant()
    elseif event == "MERCHANT_CLOSED" then
        collectReceipts()
        opening, latest = nil, nil
        visiting = false
    else
        if visiting then latest=buybacks() end
        readMerchant()
    end
end)
