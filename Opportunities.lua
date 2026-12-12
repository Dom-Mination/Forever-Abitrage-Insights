local _, addon = ...

function addon.PriceTiers(item)
    local tiers = {}
    for size, prices in pairs(item.stacks) do
        for buyout, listings in pairs(prices) do
            tiers[#tiers + 1] = { size = size, buyout = buyout, listings = listings }
        end
    end
    table.sort(tiers, function(a, b)
        local left, right = a.buyout * b.size, b.buyout * a.size
        if left == right then return a.size < b.size end
        return left < right
    end)
    return tiers
end

function addon.WholeStackCost(tiers, required, plan)
    local cost, units = 0, 0
    for _, tier in ipairs(tiers) do
        local stacks = math.min(tier.listings, math.ceil((required - units) / tier.size))
        if plan then plan[#plan + 1] = { count = stacks, size = tier.size, price = tier.buyout } end
        cost = cost + stacks * tier.buyout
        units = units + stacks * tier.size
        if units >= required then return cost, units end
    end
end

function addon.Assumptions()
    local db = addon.Database()
    db.assumptions = db.assumptions or { quantity = 20, commission = 5, minimumROI = 0 }
    return db.assumptions
end

function addon.InvestmentBudget(assumptions)
    return math.min(GetMoney(), assumptions.budget and assumptions.budget > 0 and assumptions.budget or math.huge)
end

-- Compare consecutive sightings only. Missing items break the chain because a
-- disappearance can also mean expiry, cancellation, or an incomplete scan.
function addon.BatchMarket(snapshot, history, id, sale, quantity, currentLow)
    local current = snapshot.items[id]
    local seen, supported, drops, previous = 0, 0, 0, nil
    local function observe(units, low)
        if units and low then
            seen = seen + 1
            if low >= sale then
                supported = supported + 1
                if previous and previous - units >= quantity then drops = drops + 1 end
            end
        end
        previous = low and low >= sale and units or nil
    end
    for _, asks in ipairs(history) do
        local point = asks[id]
        observe(point and point[2], point and point.low)
    end
    observe(current and current.units, currentLow)
    local rank, label = 1, "Watch"
    if snapshot.timestamp and time() - snapshot.timestamp > 86400 then
        label = "Rescan"
    elseif seen < 3 then
        label = "Gather scans"
    elseif supported * 2 <= seen then
        label = "Price risk"
    elseif drops >= 2 then
        rank, label = 2, "Supported"
    end
    return { rank = rank, label = label, detail = string.format(
        "%s • Ask met target in %d/%d sightings. Supply fell by %d+ units %d times at that price or higher.",
        label, supported, seen, quantity, drops) }
end

function addon.CraftingQuotes(snapshot, assumptions, recipes, budget, merchants)
    merchants = merchants or {}
    local quotes, cache = {}, {}
    if not snapshot then
        for _, recipe in ipairs(recipes) do
            quotes[#quotes + 1] = { name = recipe.name, profession = recipe.profession, issue = "Scan needed" }
        end
        return quotes
    end
    local history = addon.FlipPriceHistory and addon.FlipPriceHistory(snapshot.timestamp) or {}
    local function tiers(itemID)
        if not cache[itemID] then cache[itemID] = addon.PriceTiers(snapshot.items[itemID]) end
        return cache[itemID]
    end
    for _, recipe in ipairs(recipes) do
        local quote = { name = recipe.name, output = recipe.output, timestamp = snapshot.timestamp,
            profession = recipe.profession, purchases = {}, issue = recipe.issue, recipe = recipe }
        quotes[#quotes + 1] = quote
        if not quote.issue and recipe.output and not addon.HasComparableAuctionVariants(recipe.output) then
            quote.issue = "Gear variants share a price"
        end
        local output = snapshot.items[recipe.output]
        local crafts = assumptions.quantity
        for id, count in pairs(recipe.inputs or {}) do
            local input = snapshot.items[id]
            if not merchants[id] then crafts = math.min(crafts, input and math.floor(input.units / count) or 0) end
        end
        if not quote.issue and crafts == 0 then quote.issue = "Reagents missing on AH" end
        if not quote.issue then
            local function costFor(amount, purchases)
                local total = 0
                for id, count in pairs(recipe.inputs) do
                    local required = amount * count
                    local stock, merchant = snapshot.items[id], merchants[id]
                    local cost, purchased
                    if stock and stock.units >= required then
                        cost, purchased = addon.WholeStackCost(tiers(id), required)
                    end
                    local bundles = merchant and math.ceil(required / merchant.size)
                    local vendorCost = bundles and bundles * merchant.copper
                    local useVendor = vendorCost and (not cost or vendorCost < cost)
                    if useVendor then cost, purchased = vendorCost, bundles * merchant.size end
                    total = total + cost
                    if purchases then
                        local plan
                        if useVendor then
                            plan = { { count = bundles, size = merchant.size, price = merchant.copper } }
                        else
                            plan = {}
                            addon.WholeStackCost(tiers(id), required, plan)
                        end
                        purchases[#purchases + 1] = {
                            name = addon.ResolveMarketItemName(id, useVendor and merchant.name or stock and stock.name)
                                or ("Item #" .. id),
                            id = id, plan = plan, needed = required, purchased = purchased,
                            merchant = useVendor and merchant.merchant or nil,
                            timestamp = useVendor and merchant.timestamp or snapshot.timestamp,
                            link = stock and stock.link,
                        }
                    end
                end
                return total
            end
            local low, high = 0, crafts
            while low < high do
                local middle = math.floor((low + high + 1) / 2)
                if costFor(middle) <= budget then low = middle else high = middle - 1 end
            end
            if low == 0 then
                quote.issue = "Over budget"
            elseif not output then
                quote.investment = costFor(1)
                quote.issue = recipe.output and "No AH asking price" or "No sellable item output"
            else
                local best = tiers(recipe.output)[1]
                quote.sale = math.floor(best.buyout / best.size * (1 - (assumptions.priceRisk or 0) / 100))
                local function projectedProfit(crafts)
                    local revenue = addon.NetCopper(crafts * recipe.yield * quote.sale, assumptions.commission)
                    return revenue - costFor(crafts)
                end
                local chosen, profit = low, projectedProfit(low)
                local trial = 1
                while not assumptions.exactQuantity and trial < low do
                    local candidate = projectedProfit(trial)
                    if candidate > profit then chosen, profit = trial, candidate end
                    trial = trial * 2
                end
                local capital = costFor(chosen, quote.purchases)
                table.sort(quote.purchases, function(a, b) return a.name < b.name end)
                quote.outputName = addon.ResolveMarketItemName(recipe.output, output.name)
                quote.outputLink = output.link
                quote.evidence = {
                    kind = "crafting", low = best.buyout / best.size, lowSize = best.size,
                    lowPrice = best.buyout, listings = output.listings, units = output.units,
                    priceRisk = assumptions.priceRisk or 0,
                }
                quote.crafts = chosen
                quote.quantity = chosen * recipe.yield
                quote.market = addon.BatchMarket(snapshot, history, recipe.output, quote.sale, quote.quantity, quote.evidence.low)
                quote.purchase = capital / quote.quantity
                quote.commission = assumptions.commission
                quote.result = addon.Project(quote.purchase, quote.sale, quote.quantity, quote.commission, capital)
            end
        end
    end
    return quotes
end

local function resaleSupport(tiers, first, ask, purchaseUnits)
    local listings, units = 0, 0
    for index = first, #tiers do
        local tier = tiers[index]
        if tier.buyout / tier.size > ask * 1.10 then break end
        listings = listings + tier.listings
        units = units + tier.size * tier.listings
        if purchaseUnits and listings >= 3 and units >= purchaseUnits then return listings, units end
    end
    if not purchaseUnits and listings >= 3 then return listings, units end
end

local function historicalResaleCeiling(history, itemID)
    local prices = {}
    for _, asks in ipairs(history) do
        local item = asks[itemID]
        if item and item.low and item.low > 0 then prices[#prices + 1] = item.low end
    end
    if #prices < 2 then return end
    table.sort(prices)
    return prices[math.floor((#prices + 1) / 2)], #prices
end

-- Listing depth describes competing supply. For a large spread, require actual
-- logged sales covering the proposed lot at its modeled net proceeds.
local function recentSoldUnits(id, ask, commission, bagSales)
    local cutoff = time() - 72 * 3600
    local watch = addon.LiquidityWatch and addon.LiquidityWatch(id)
    local logged, receipts = 0, 0
    for _, sale in ipairs(watch and watch.sales or {}) do
        if sale.time >= cutoff and sale.price >= ask then logged = logged + 1 end
    end
    for _, sale in ipairs(bagSales[id] or {}) do
        if sale.units and sale.units > 0 and sale.timestamp >= cutoff
            and sale.copper >= addon.NetCopper(ask * sale.units, commission) then
            receipts = receipts + sale.units
        end
    end
    -- A player can enter the same sale in both journals.
    return math.max(logged, receipts)
end

local function flipQuote(snapshot, id, assumptions, budget, ceiling, observations, tiers, bagSales)
    local item = snapshot.items[id]
    local capital, units = 0, 0
    local best
    for index = 1, #tiers - 1 do
        local tier, nextTier = tiers[index], tiers[index + 1]
        units = units + tier.size * tier.listings
        if units > assumptions.quantity then break end
        capital = capital + tier.buyout * tier.listings
        if capital > budget then break end
        local nextPrice = nextTier.buyout / nextTier.size
        local average = capital / units
        local sale = math.floor(math.min(nextPrice, ceiling, average * 2) * (1 - (assumptions.priceRisk or 0) / 100))
        if nextPrice > tier.buyout / tier.size and sale > average then
            -- Far-away asks cannot establish depth at the modeled sale price.
            local participation = assumptions.participation or 100
            local requiredSupply = math.ceil(units * 100 / participation)
            local supportListings, supportUnits = resaleSupport(tiers, index + 1, sale, requiredSupply)
            local sold
            if supportListings and nextPrice >= average * 1.20 then
                sold = recentSoldUnits(id, sale, assumptions.commission, bagSales)
            end
            if supportListings and (not sold or sold >= units) then
                local result = addon.Project(average, sale, units, assumptions.commission, capital)
                if result.profit > 0 and result.profit >= (assumptions.minimumProfit or 0)
                    and result.roi >= assumptions.minimumROI
                    and (not best or result.profit > best.result.profit) then
                    local name = addon.ResolveMarketItemName(id, item.name)
                    best = {
                        name = name or ("Item #" .. id),
                        timestamp = snapshot.timestamp, purchase = average, output = id, outputName = name,
                        tiers = tiers, buyThrough = index,
                        supportListings = supportListings, supportUnits = supportUnits,
                        historicalCeiling = ceiling, observations = observations,
                        outputLink = item.link,
                        evidence = {
                            kind = "flip", soldUnits = sold, nextAsk = nextPrice, averageCost = average,
                            listingCount = supportListings, listedUnits = supportUnits,
                            historyCap = ceiling, observations = observations, priceRisk = assumptions.priceRisk or 0,
                        },
                        sale = sale, quantity = units, commission = assumptions.commission, result = result,
                    }
                end
            end
        end
    end
    return best
end

local function undercutQuote(item, id, timestamp, tiers, assumptions, budget, includeOverLimit, bagSales, discovery)
    local units, cost, best = 0, 0, nil
    for index = 1, #tiers - 1 do
        local tier = tiers[index]
        units = units + tier.size * tier.listings
        cost = cost + tier.buyout * tier.listings
        if cost > budget or (units > assumptions.quantity and not includeOverLimit) then break end
        local nextTier = tiers[index + 1]
        local target = nextTier.buyout / nextTier.size
        if target >= 1.20 * tier.buyout / tier.size then
            local listings, supply = 0, 0
            for j = index + 1, #tiers do
                local nearby = tiers[j]
                if nearby.buyout / nearby.size > target * 1.05 then break end
                listings = listings + nearby.listings
                supply = supply + nearby.size * nearby.listings
            end
            local required = math.max(2 * units, units * 100 / (assumptions.participation or 100))
            if listings >= 2 and supply >= required then
                local sale = math.floor(target * (1 - (assumptions.priceRisk or 0) / 100))
                local result = addon.Project(cost / units, sale, units, assumptions.commission, cost)
                local over = units > assumptions.quantity
                local sold = recentSoldUnits(id, sale, assumptions.commission, bagSales)
                if (discovery or sold >= units) and result.profit > 0 and result.profit >= (assumptions.minimumProfit or 0)
                    and result.roi >= assumptions.minimumROI and (not best or
                    (best.overLimit == over and result.profit > best.result.profit)) then
                    local name = addon.ResolveMarketItemName(id, item.name) or ("Item #" .. id)
                    best = {name=name .. " (Undercut)", outputName=name, output=id, outputLink=item.link,
                        timestamp=timestamp, tiers=tiers, buyThrough=index, result=result, sale=sale,
                        quantity=units, purchase=cost/units, commission=assumptions.commission, overLimit=over,
                        evidence={kind="undercut", soldUnits=sold, nextAsk=target, listedUnits=supply, listingCount=listings}}
                end
            end
        end
    end
    return best
end

local function describeFlipDepth(quote, sales)
    local evidence = quote.evidence
    if evidence.soldUnits == nil then
        evidence.soldUnits = recentSoldUnits(quote.output, quote.sale, quote.commission, sales)
    end
    local nearby = 0
    for index = quote.buyThrough + 1, #quote.tiers do
        local tier = quote.tiers[index]
        if tier.buyout / tier.size > quote.sale * 1.10 then break end
        nearby = nearby + tier.size * tier.listings
    end
    evidence.competingUnits = nearby
end

function addon.DiscountCandidate(item, id, timestamp, tiers, band, assumptions, budget, sales)
    local low = tiers[1].buyout / tiers[1].size
    if band.q1 < low * 1.2 then return end
    local quote = undercutQuote(item, id, timestamp, tiers, assumptions, budget, true, sales, true)
    if quote and quote.evidence.nextAsk <= band.q1 * 1.05 then
        describeFlipDepth(quote, sales)
        quote.band, quote.low = band, low
        return quote
    end
end

function addon.DowntrendCandidate(item, id, timestamp, tiers, band, days, settings, budget)
    local points, prices = {}, {}
    for _, day in ipairs(days) do
        local ask = day.asks and day.asks[id]
        local price = day.prices and day.prices[id] or ask and ask.spread and ask.spread.median
        if price then
            points[#points+1] = {value=price, timestamp=day.day * 86400}
            prices[#prices+1] = price
        end
    end
    local count = #points
    if count < 2 or points[count-1].value <= points[count].value or points[count].value <= band.median then return end
    table.sort(prices)
    local reference = (prices[math.floor((count+1)/2)] + prices[math.ceil((count+1)/2)]) / 2
    if band.median > reference * 0.9 then return end
    local tier = tiers[1]
    local lots = math.min(tier.listings, math.floor(budget / tier.buyout), math.floor(settings.quantity / tier.size),
        math.floor(item.units * (settings.participation or 100) / 100 / tier.size))
    if lots < 1 then return end
    local target = math.floor(reference * (1 - (settings.priceRisk or 0)/100))
    local units, cost = lots*tier.size, lots*tier.buyout
    local result = addon.Project(cost/units, target, units, settings.commission, cost)
    if result.profit <= 0 or result.profit < (settings.minimumProfit or 0) or result.roi < settings.minimumROI then return end
    points[#points+1] = {value=band.median, timestamp=timestamp}
    return {name=addon.ResolveMarketItemName(id,item.name) or ("Item #" .. id), output=id, outputLink=item.link,
        timestamp=timestamp, sale=target, quantity=units, purchase=cost/units, result=result, recovery=true,
        commission=settings.commission, points=points, rangeLow=prices[1], rangeHigh=prices[count], drop=1-band.median/reference}
end

function addon.FlippingQuotes(snapshot, assumptions, budget, history, includeOverLimit, bagSales)
    bagSales = bagSales or (addon.RecentBagSales and addon.RecentBagSales()) or {}
    local quotes = {}
    if not snapshot then return quotes end
    for _, id in ipairs(snapshot.ids) do
        if addon.HasComparableAuctionVariants(id) then
            local item = snapshot.items[id]
            local tiers = addon.PriceTiers(item)
            local gap = undercutQuote(item, id, snapshot.timestamp, tiers, assumptions, budget, includeOverLimit, bagSales)
            local ceiling, observations = historicalResaleCeiling(history or {}, id)
            local regular = ceiling and flipQuote(snapshot, id, assumptions, budget, ceiling, observations, tiers, bagSales)
            if gap then
                describeFlipDepth(gap, bagSales)
                quotes[#quotes + 1] = gap
            end
            if regular and (not gap or regular.buyThrough ~= gap.buyThrough or gap.overLimit) then
                describeFlipDepth(regular, bagSales)
                quotes[#quotes + 1] = regular
            end
        end
    end
    return quotes
end

function addon.VendorQuotes(snapshot, assumptions, budget)
    local quotes = {}
    local itemInfo = C_Item and C_Item.GetItemInfo
    if not itemInfo or not C_Item.IsItemDataCachedByID then return quotes end
    for _, id in ipairs(snapshot.ids) do
        local name, vendor, maxStack
        if C_Item.IsItemDataCachedByID(id) then
            local infoName, _, _, _, _, _, _, stackSize, _, _, sell = itemInfo(id)
            maxStack = stackSize
            name, vendor = infoName, addon.VendorPayout(id, sell)
        end
        if vendor and vendor > 0 and addon.HasComparableAuctionVariants(id) then
            local item = snapshot.items[id]
            local tiers = addon.PriceTiers(item)
            local spend, units, plan = 0, 0, {}
            for _, tier in ipairs(tiers) do
                if tier.buyout >= vendor * tier.size then break end
                local count = math.min(tier.listings, math.floor((budget - spend) / tier.buyout),
                    math.floor((assumptions.quantity - units) / tier.size))
                if count > 0 then
                    plan[#plan + 1] = { count = count, size = tier.size, price = tier.buyout }
                    spend = spend + count * tier.buyout
                    units = units + count * tier.size
                end
            end
            if units > 0 then
                local result = addon.Project(spend / units, vendor, units, 0, spend)
                if result.roi >= assumptions.minimumROI and result.profit >= (assumptions.minimumProfit or 0) then
                    name = addon.ResolveMarketItemName(id, name or item.name)
                    quotes[#quotes + 1] = {
                        name = name and (name .. " (Vendor)") or ("Item #" .. id .. " (Vendor)"),
                        outputName = name, output = id, vendor = true, nonStackable = maxStack == 1,
                        timestamp = snapshot.timestamp, purchase = spend / units, sale = vendor, outputLink = item.link,
                        evidence = { kind = "vendor", unitValue = vendor },
                        quantity = units, commission = 0, result = result,
                        purchases = { { name = name or ("Item #" .. id), id = id, plan = plan,
                            needed = units, purchased = units } },
                    }
                end
            end
        end
    end
    return quotes
end

local function meetsLimits(result, assumptions)
    return result.profit > 0 and result.profit >= (assumptions.minimumProfit or 0)
        and result.roi >= assumptions.minimumROI
end

function addon.RecoveryQuotes(snapshot, assumptions, budget, history)
    local quotes = {}
    if not snapshot or #history < 3 then return quotes end
    for _, id in ipairs(snapshot.ids) do
        local reference, observations = historicalResaleCeiling(history, id)
        local item = snapshot.items[id]
        if observations and observations >= 3 and item.listings >= 3 and addon.HasComparableAuctionVariants(id) then
            local target = math.floor(reference * (1 - math.max(10, assumptions.priceRisk or 0) / 100))
            local maximum = math.min(assumptions.quantity,
                math.floor(item.units * (assumptions.participation or 100) / 100))
            local spend, units, plan = 0, 0, {}
            for _, tier in ipairs(addon.PriceTiers(item)) do
                local price = tier.buyout / tier.size
                if price >= target * (1 - assumptions.commission / 100) then break end
                local count = math.min(tier.listings, math.floor((maximum - units) / tier.size),
                    math.floor((budget - spend) / tier.buyout))
                if count > 0 then
                    spend = spend + count * tier.buyout
                    units = units + count * tier.size
                    plan[#plan + 1] = { count = count, size = tier.size, price = tier.buyout }
                end
            end
            if units > 0 and target <= 2 * spend / units then
                local result = addon.Project(spend / units, target, units, assumptions.commission, spend)
                if meetsLimits(result, assumptions) then
                    local name = addon.ResolveMarketItemName(id, item.name) or ("Item #" .. id)
                    quotes[#quotes + 1] = {
                        name = name .. " (Recovery)", outputName = name, output = id, outputLink = item.link,
                        timestamp = snapshot.timestamp, purchase = spend / units, sale = target,
                        quantity = units, commission = assumptions.commission, result = result, recovery = true,
                        evidence = { kind = "recovery", reference = reference, observations = observations },
                        purchases = { { id = id, name = name, link = item.link, plan = plan,
                            needed = units, purchased = units } },
                    }
                end
            end
        end
    end
    return quotes
end

function addon.MerchantResaleQuotes(snapshot, assumptions, budget, history, merchants)
    local quotes = {}
    if not snapshot then return quotes end
    for id, merchant in pairs(merchants) do
        local item = snapshot.items[id]
        local reference, observations = historicalResaleCeiling(history, id)
        if item and reference and addon.HasComparableAuctionVariants(id) then
            local tiers = addon.PriceTiers(item)
            local unitCost = merchant.copper / merchant.size
            local target = math.floor(math.min(reference, unitCost * 2, tiers[1].buyout / tiers[1].size)
                * (1 - (assumptions.priceRisk or 0) / 100))
            local listingCount, support = resaleSupport(tiers, 1, target)
            if listingCount and target > unitCost then
                local bundles = math.min(math.floor(budget / merchant.copper),
                    math.floor(assumptions.quantity / merchant.size),
                    math.floor(support * (assumptions.participation or 100) / 100 / merchant.size))
                if bundles > 0 then
                    local spend, units = bundles * merchant.copper, bundles * merchant.size
                    local result = addon.Project(unitCost, target, units, assumptions.commission, spend)
                    if meetsLimits(result, assumptions) then
                        local name = addon.ResolveMarketItemName(id, item.name or merchant.name) or ("Item #" .. id)
                        quotes[#quotes + 1] = {
                            name = name .. " (NPC stock)", outputName = name, output = id, outputLink = item.link,
                            timestamp = snapshot.timestamp, purchase = unitCost, sale = target,
                            quantity = units, commission = assumptions.commission, result = result, merchantResale = true,
                            evidence = { kind = "merchantResale", merchant = merchant.merchant, reference = reference,
                                observations = observations, listedUnits = support },
                            purchases = { { id = id, name = name, link = item.link, merchant = merchant.merchant,
                                timestamp = merchant.timestamp, needed = units, purchased = units,
                                plan = { { count = bundles, size = merchant.size, price = merchant.copper } } } },
                        }
                    end
                end
            end
        end
    end
    return quotes
end
