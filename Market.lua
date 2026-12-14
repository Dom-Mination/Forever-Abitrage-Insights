local _, addon = ...
local events = CreateFrame("Frame")
local open, active, message
local session = 0
local cooldown = 15 * 60
local responseTimeout = 45
local activity = {}

local function record(text)
    activity[#activity + 1] = date("%H:%M:%S") .. "  " .. text
end

function addon.ScanActivity(limit)
    return table.concat(activity, "\n", math.max(1, #activity - (limit or #activity) + 1))
end

function addon.MarketName()
    local realm = GetRealmName()
    return realm and realm ~= "" and realm or "Forever"
end

local function auctionHouseOpen()
    return open or (AuctionHouseFrame and AuctionHouseFrame:IsVisible())
end

function addon.Database()
    if type(ForeverArbitrageInsightsDB) ~= "table" then
        ForeverArbitrageInsightsDB = { version = 1 }
    end
    return ForeverArbitrageInsightsDB
end

local function usableName(name)
    return type(name) == "string" and name ~= "" and not name:match("^%s*%d+%s*$")
end

local function itemNames()
    local db = addon.Database()
    db.itemNames = db.itemNames or {}
    local locale = GetLocale()
    db.itemNames[locale] = db.itemNames[locale] or {}
    return db.itemNames[locale]
end

local function nameFromLink(link)
    return link and link:match("|h%[(.-)%]|h")
end

function addon.ResolveMarketItemName(itemID, snapshotName)
    if usableName(snapshotName) then return snapshotName end
    local names = itemNames()
    if names[itemID] then return names[itemID] end
    if not C_Item or not C_Item.IsItemDataCachedByID or not C_Item.IsItemDataCachedByID(itemID) then return end
    local lookup = C_Item.GetItemNameByID or C_Item.GetItemInfo
    local name = lookup and lookup(itemID)
    if usableName(name) then
        names[itemID] = name
        return name
    end
end

function addon.CachedMarketLink(itemID, name, link)
    if link then return link end
    if not itemID then return end
    local snapshot = addon.GetSnapshot()
    local item = snapshot and snapshot.items[itemID]
    if item and item.link then return item.link end
    if C_Item and C_Item.IsItemDataCachedByID and C_Item.IsItemDataCachedByID(itemID) and C_Item.GetItemInfo then
        local _, cached = C_Item.GetItemInfo(itemID)
        if cached then return cached end
    end
    name = addon.ResolveMarketItemName(itemID, name) or ("Item #" .. itemID)
    return string.format("|cffebcf82|Hitem:%d|h[%s]|h|r", itemID, name)
end

function addon.RememberBagItemNames()
    if not C_Container then return end
    local names = itemNames()
    for bag = 0, (NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4) do
        for slot = 1, C_Container.GetContainerNumSlots(bag) do
            local item = C_Container.GetContainerItemInfo(bag, slot)
            local name = item and nameFromLink(item.hyperlink)
            if item and item.itemID and usableName(name) then names[item.itemID] = name end
        end
    end
end

local function realmMarket()
    local db = addon.Database()
    db.markets = db.markets or {}
    local realm = addon.MarketName()
    -- Older saves could use an empty realm name on Forever.
    if not db.markets[realm] and realm == "Forever" then
        db.markets[realm] = db.markets[""]
        db.markets[""] = nil
    end
    db.markets[realm] = db.markets[realm] or {}
    return db.markets[realm]
end

function addon.GetSnapshot()
    return realmMarket().current
end

function addon.IsWatched(itemID)
    local watched = realmMarket().watched
    return watched and watched[itemID] or false
end

function addon.ToggleWatch(itemID)
    local market = realmMarket()
    market.watched = market.watched or {}
    if market.watched[itemID] then
        market.watched[itemID] = nil
        if market.liquidity then market.liquidity[itemID] = nil end
        return false
    end
    local watched = 0
    for _ in pairs(market.watched) do watched = watched + 1 end
    if watched >= 128 then return nil end
    market.watched[itemID] = true
    return true
end

function addon.WatchedItems()
    return realmMarket().watched or {}
end

function addon.LiquidityWatch(id)
    local market = realmMarket()
    return market.liquidity and market.liquidity[id]
end

local function sampleLiquidity(watch, item, timestamp)
    local points = watch.points
    local last = points[#points]
    if last and last.time == timestamp and last.price == watch.price then return end
    local at, below = 0, 0
    for size, prices in pairs(item and item.stacks or {}) do
        local target = size * watch.price
        for buyout, listings in pairs(prices) do
            if buyout == target then at = at + size * listings
            elseif buyout < target then below = below + size * listings end
        end
    end
    points[#points + 1] = {time=timestamp, price=watch.price, at=at, below=below}
    while #points > 100 or points[1].time < timestamp - 30*86400 do table.remove(points, 1) end
end

function addon.TrackLiquidity(id, price)
    if not id or not price or price < 1 or price % 1 ~= 0 then return end
    if not addon.IsWatched(id) and not addon.ToggleWatch(id) then return end
    local market = realmMarket()
    market.liquidity = market.liquidity or {}
    local watch = market.liquidity[id] or {points={}}
    market.liquidity[id] = watch
    watch.price = price
    if market.current then sampleLiquidity(watch, market.current.items[id], market.current.timestamp) end
    return watch
end

function addon.RecordLiquiditySale(id, undo)
    local watch = addon.LiquidityWatch(id)
    if not watch then return end
    watch.sales = watch.sales or {}
    if undo then
        for i = #watch.sales, 1, -1 do
            if watch.sales[i].price == watch.price then table.remove(watch.sales, i); return end
        end
    else
        watch.sales[#watch.sales + 1] = {time=time(), price=watch.price}
        if #watch.sales > 500 then table.remove(watch.sales, 1) end
    end
end

function addon.LiquidityResult(watch, cutoff)
    local previous, seen, intervals, drops, units = nil, 0, 0, 0, 0
    for _, point in ipairs(watch.points) do
        if point.time >= cutoff and point.price == watch.price then
            seen = seen + 1
            if previous and point.time > previous.time and previous.at > 0 then
                intervals = intervals + 1
                if point.at < previous.at then
                    drops = drops + 1
                    units = units + previous.at - point.at
                end
            end
            previous = point
        else
            previous = nil
        end
    end
    return seen, intervals, drops, units, previous
end

-- One observation per listed unit. A large stack has proportional weight.
function addon.AskSpread(tiers, units)
    if not tiers[1] or not units or units < 1 then return end
    local spread = {high=tiers[#tiers].buyout / tiers[#tiers].size}
    local seen, middleLow = 0, nil
    for _, tier in ipairs(tiers) do
        seen = seen + tier.size * tier.listings
        local price = tier.buyout / tier.size
        if seen * 4 >= units and not spread.q1 then spread.q1 = price end
        if seen * 2 >= units and not middleLow then middleLow = price end
        if seen * 2 > units and not spread.median then spread.median = (middleLow + price) / 2 end
        if seen * 4 >= units * 3 then spread.q3 = price; break end
    end
    return spread
end

function addon.RecentAsks(itemID, days)
    local points = {}
    local market = realmMarket()
    local cutoff = days and time() - days * 86400 or 0
    local seen = {}
    local function add(timestamp, low, units, spread)
        if timestamp < cutoff or seen[timestamp] then return end
        seen[timestamp] = true
        points[#points + 1] = { timestamp = timestamp, low = low, units = units, spread = spread }
    end
    for _, entry in ipairs(market.history or {}) do
        local item = entry.asks and entry.asks[itemID]
        if item and item.low then add(entry.timestamp, item.low, item[2], item.spread) end
    end
    if days then
        for _, record in pairs(market.watchedHistory and market.watchedHistory[itemID] or {}) do
            add(record.timestamp, record.low, record.units, record.spread)
        end
        table.sort(points, function(a, b) return a.timestamp < b.timestamp end)
    end
    return points
end

local function rememberWatchedHistory(market, scan)
    market.watchedHistory = market.watchedHistory or {}
    local day = math.floor(scan.requested / 86400)
    for id, records in pairs(market.watchedHistory) do
        for dateKey in pairs(records) do
            if dateKey < day - 30 then records[dateKey] = nil end
        end
        if not next(records) then market.watchedHistory[id] = nil end
    end
    for id in pairs(market.watched or {}) do
        local point = scan.asks[id]
        if point and point.low then
            market.watchedHistory[id] = market.watchedHistory[id] or {}
            market.watchedHistory[id][day] = { timestamp = scan.requested, low = point.low, units = point[2], spread = point.spread }
        end
    end
end

-- Keep one compact closing median per item and day beyond the detailed scan window.
local function saveDailyMedians(market, scan)
    local day = math.floor(scan.requested / 86400)
    market.dailyMedians = market.dailyMedians or {}
    for key in pairs(market.dailyMedians) do
        if key < day - 13 then market.dailyMedians[key] = nil end
    end
    local close = {}
    for id, ask in pairs(scan.asks) do
        if ask.spread then close[id] = ask.spread.median end
    end
    market.dailyMedians[day] = close
end

function addon.TrendDays(timestamp)
    local market, byDay = realmMarket(), {}
    local today = math.floor(timestamp / 86400)
    for _, entry in ipairs(market.history or {}) do
        local day = math.floor(entry.timestamp / 86400)
        if entry.asks and day >= today - 13 and day < today then
            byDay[day] = {asks=entry.asks}
        end
    end
    for day, prices in pairs(market.dailyMedians or {}) do
        if day >= today - 13 and day < today then byDay[day] = {prices=prices} end
    end
    local days = {}
    for day = today - 13, today - 1 do
        if byDay[day] then
            byDay[day].day = day
            days[#days + 1] = byDay[day]
        end
    end
    return days
end

function addon.FlipPriceHistory(snapshotTime)
    local history = {}
    for _, entry in ipairs(realmMarket().history or {}) do
        if entry.asks and entry.timestamp < snapshotTime and snapshotTime - entry.timestamp <= 72 * 3600 then
            history[#history + 1] = entry.asks
        end
    end
    return history
end

function addon.ScanStatus()
    if active then
        if active.total then
            return string.format("Reading listings: %d / %d checked, %d usable buyouts",
                active.index, active.total, active.accepted), false, active.index / active.total
        end
        return string.format("Waiting for Auction House response (%ds / %ds)",
            math.floor(math.min(responseTimeout, math.max(0, time() - active.requested))), responseTimeout), false
    end
    if not auctionHouseOpen() then return "Open the Auction House to scan.", false end
    if not C_AuctionHouse or not C_AuctionHouse.ReplicateItems
        or not C_AuctionHouse.GetNumReplicateItems or not C_AuctionHouse.GetReplicateItemInfo then
        return "Full-scan API unavailable on this client.", false
    end
    local market = realmMarket()
    local now = time()
    -- Only a confirmed AH response starts the local cooldown. Old saved
    -- attempt timestamps include canceled requests and are ignored.
    local lastResponse = market.lastResponse or (market.current and market.current.timestamp)
    local remaining = lastResponse and cooldown - (now - lastResponse) or 0
    if remaining > 0 then
        remaining = math.ceil(remaining)
        return string.format("%s  Next request in %d:%02d.", message or "Scan cooling down.", math.floor(remaining / 60), remaining % 60), false
    end
    return message or "Ready to scan.", true
end

local function notifyAutoScan(state)
    if active and active.automatic and DEFAULT_CHAT_FRAME then
        DEFAULT_CHAT_FRAME:AddMessage("|cffffd36aForever Arbitrage Insights:|r " .. state)
    end
end

local function finish(status, notification)
    notifyAutoScan(notification or "Scan errored. See the Scan tab.")
    active = nil
    message = status
    record(status)
end

function addon.ScanInProgress()
    return active ~= nil
end

function addon.CancelScan()
    if active then
        finish("Scan stopped. The previous snapshot is still available.", "Scan stopped.")
    end
end

local function cachedVendorPrice(id)
    if not C_Item or not C_Item.GetItemInfo or not C_Item.IsItemDataCachedByID
        or not C_Item.IsItemDataCachedByID(id) or not addon.HasComparableAuctionVariants(id) then return end
    return addon.VendorPayout(id, (select(11, C_Item.GetItemInfo(id))))
end

function addon.CommonVendorInfo(id)
    if not C_Item or not C_Item.GetItemInfo then return end
    local _, _, _, _, _, _, _, stack, _, _, sell = C_Item.GetItemInfo(id)
    return addon.VendorPayout(id, sell), stack
end

function addon.CommonVendorItems()
    local byID, prices = {}, {}
    local function payout(id)
        if prices[id] == nil then prices[id] = cachedVendorPrice(id) or false end
        return prices[id]
    end
    local function sight(id, stamp, purchase, name, vendor, price)
        local row = byID[id] or {id=id, scans=0, buys=0, last=0}
        byID[id] = row
        if purchase then row.buys = row.buys + 1 else row.scans = row.scans + 1 end
        if stamp >= row.last then
            row.vendor, row.price, row.source = vendor, price, purchase and "Paid" or "Scan"
        end
        row.last = math.max(row.last, stamp)
        row.name = name or row.name
    end
    for _, scan in ipairs(realmMarket().history or {}) do
        scan.vendorLows = scan.vendorLows or {}
        -- Older saves retain detailed asks for only their most recent scans.
        for id, ask in pairs(scan.asks or {}) do
            local vendor = payout(id)
            if not scan.vendorLows[id] and vendor and ask.low and ask.low < vendor then
                scan.vendorLows[id] = {low=ask.low, vendor=vendor, name=addon.ResolveMarketItemName(id)}
            end
        end
        for id, record in pairs(scan.vendorLows) do
            local vendor = payout(id) or addon.VendorPayout(id, record.vendor)
            if vendor and record.low < vendor then sight(id, scan.timestamp, false, record.name, vendor, record.low) end
        end
    end
    for _, entry in ipairs(addon.Database().tradePlans or {}) do
        local trade, id = entry.trade, entry.itemID
        if entry.route == "vendor" and entry.market == addon.MarketName() and trade and id then
            local vendor = payout(id) or addon.VendorPayout(id, entry.sale)
            if vendor and trade.cost < vendor * trade.quantity then
                sight(id, trade.timestamp, true, entry.name, vendor, trade.cost / trade.quantity)
            end
        end
    end
    local result = {}
    for id, row in pairs(byID) do
        if row.scans >= 2 or row.buys >= 2 then
            row.name = addon.ResolveMarketItemName(id, row.name) or ("Item #" .. id)
            -- Keep repeat candidates even when the latest ask is above payout.
            row.priceAt = row.last
            for _, scan in ipairs(realmMarket().history or {}) do
                local ask = scan.asks and scan.asks[id]
                if ask and ask.low and scan.timestamp >= row.priceAt then
                    row.price, row.priceAt, row.source = ask.low, scan.timestamp, "Scan"
                end
            end
            local vendor, stack = addon.CommonVendorInfo(id)
            row.nonStackable = stack == 1
            row.vendor = vendor or row.vendor
            if row.vendor > 0 then result[#result+1] = row end
        end
    end
    table.sort(result, function(a,b)
        if a.scans ~= b.scans then return a.scans > b.scans end
        if a.buys ~= b.buys then return a.buys > b.buys end
        if a.last ~= b.last then return a.last > b.last end
        return a.id < b.id
    end)
    return result
end

function addon.ScanHistory()
    return realmMarket().history or {}
end

function addon.StartScan(automatic)
    local _, ready = addon.ScanStatus()
    if not ready then return end
    local scan = { requested = time(), items = {}, ids = {}, accepted = 0, asks = {}, names = itemNames() }
    scan.automatic = automatic == true
    active = scan
    activity = {}
    record("Requesting a full Auction House scan.")
    notifyAutoScan("Scan started.")
    local ok, result = pcall(C_AuctionHouse.ReplicateItems)
    if active == scan and (not ok or result == false) then
        finish("The client rejected the scan request.")
        return
    end
    if active == scan and not scan.total then record("Request sent. Waiting for the Auction House.") end
    C_Timer.After(responseTimeout, function()
        if active == scan and not scan.total then
            finish("No response after 45 seconds. The server may still be on full-scan cooldown.")
        end
    end)
end

local readBatch
local function processBatch(scan)
    if active ~= scan then return end
    local stop = math.min(scan.index + 249, scan.total - 1)
    for index = scan.index, stop do
        local itemName, texture, count, _, _, _, _, _, _, buyout, _, _, _, _, _, _, itemID =
            C_AuctionHouse.GetReplicateItemInfo(index)
        if itemID and itemID > 0 and count and count > 0 and buyout and buyout > 0 then
            local item = scan.items[itemID]
            if not item then
                item = { units = 0, listings = 0, copper = 0, stacks = {}, icon = texture }
                if not addon.HasComparableAuctionVariants(itemID) then item.variantLows = {} end
                scan.items[itemID] = item
                scan.asks[itemID] = {0, 0}
                scan.ids[#scan.ids + 1] = itemID
            end
            if item.variantLows and C_AuctionHouse.GetReplicateItemLink then
                local link = C_AuctionHouse.GetReplicateItemLink(index)
                item.link = item.link or link
                local key = addon.AuctionVariantKey(link)
                local price = buyout / count
                if key then
                    item.variantAsks = item.variantAsks or {}
                    local asks = item.variantAsks[key] or {}
                    item.variantAsks[key] = asks
                    -- Equipment is posted individually. Count only single-item auctions for depth.
                    if count == 1 then asks[buyout] = (asks[buyout] or 0) + 1 end
                end
                if key and (not item.variantLows[key] or price < item.variantLows[key]) then
                    item.variantLows[key] = price
                end
            elseif not item.link and C_AuctionHouse.GetReplicateItemLink
                and (item.listings == 0 or (not item.name and item.listings < 3)) then
                item.link = C_AuctionHouse.GetReplicateItemLink(index)
            end
            if not item.name then
                if not usableName(itemName) then
                    itemName = nameFromLink(item.link)
                end
                if usableName(itemName) then
                    item.name = itemName
                    scan.names[itemID] = itemName
                else
                    item.name = addon.ResolveMarketItemName(itemID)
                end
            end
            item.icon = item.icon or texture
            item.units = item.units + count
            item.listings = item.listings + 1
            item.copper = item.copper + buyout
            local ask = scan.asks[itemID]
            ask[1], ask[2] = item.copper, item.units
            local low = buyout / count
            if not ask.low or low < ask.low then ask.low = low end
            local prices = item.stacks[count] or {}
            item.stacks[count] = prices
            prices[buyout] = (prices[buyout] or 0) + 1
            scan.accepted = scan.accepted + 1
        end
    end
    scan.index = stop + 1
    if scan.index < scan.total then
        C_Timer.After(0, function() readBatch(scan) end)
        return
    end
    if scan.accepted == 0 then
        finish(string.format("Checked %d records. No usable buyouts. Existing data kept.", scan.total))
        return
    end
    local first = scan.spreadIndex or 1
    local last = math.min(first + 149, #scan.ids)
    for index = first, last do
        local id = scan.ids[index]
        local item = scan.items[id]
        scan.vendorLows = scan.vendorLows or {}
        local vendor = cachedVendorPrice(id)
        if vendor and scan.asks[id].low < vendor then
            scan.vendorLows[id] = {low=scan.asks[id].low, vendor=vendor, name=item.name}
        end
        scan.asks[id].spread = addon.AskSpread(addon.PriceTiers(item), item.units)
    end
    if last < #scan.ids then
        scan.spreadIndex = last + 1
        C_Timer.After(0, function() readBatch(scan) end)
        return
    end
    local market = realmMarket()
    market.current = {
        timestamp = scan.requested, items = scan.items, ids = scan.ids,
        received = scan.total, accepted = scan.accepted,
    }
    market.history = market.history or {}
    table.insert(market.history, {
        timestamp = scan.requested, listings = scan.accepted, items = #scan.ids, asks = scan.asks, vendorLows = scan.vendorLows,
    })
    local expired = market.history[#market.history - 8]
    if expired then expired.asks = nil end
    if #market.history > 100 then table.remove(market.history, 1) end
    for id, watch in pairs(market.liquidity or {}) do
        sampleLiquidity(watch, scan.items[id], scan.requested)
    end
    saveDailyMedians(market, scan)
    rememberWatchedHistory(market, scan)
    finish(string.format("Scan complete. Cached %d buyout listings across %d items. Skipped %d records.",
        scan.accepted, #scan.ids, scan.total - scan.accepted), "Scan completed.")
    if addon.RefreshBackpackSum then addon.RefreshBackpackSum() end
    if addon.OnSnapshotChanged then C_Timer.After(0, addon.OnSnapshotChanged) end
end

readBatch = function(scan)
    if active ~= scan then return end
    local ok = pcall(processBatch, scan)
    if not ok and active == scan then
        finish("The client could not read the scan results. The previous snapshot is still available.")
    end
end

events:RegisterEvent("AUCTION_HOUSE_SHOW")
events:RegisterEvent("AUCTION_HOUSE_CLOSED")
events:RegisterEvent("REPLICATE_ITEM_LIST_UPDATE")
events:SetScript("OnEvent", function(_, event)
    if event == "AUCTION_HOUSE_SHOW" then
        open = true
        session = session + 1
        local visit = session
        C_Timer.After(0.75, function()
            if open and visit == session and addon.Assumptions().autoScan ~= false then addon.StartScan(true) end
        end)
    elseif event == "AUCTION_HOUSE_CLOSED" then
        open = false
        if active then finish("Scan canceled when the Auction House closed.", "Scan stopped.") end
    elseif active and not active.total then
        local ok, total = pcall(C_AuctionHouse.GetNumReplicateItems)
        if not ok or type(total) ~= "number" or total <= 0 then
            finish("The Auction House returned no listings. Previous snapshot kept.")
            return
        end
        realmMarket().lastResponse = active.requested
        active.total = total
        active.index = 0
        record(string.format("Server returned %d records. Reading listings.", total))
        readBatch(active)
    end
end)
