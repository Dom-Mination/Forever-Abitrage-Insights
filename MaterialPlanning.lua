local _, addon = ...

-- Compare complete purchase paths. Each branch carries its own ledger so an
-- intermediate cannot reuse a listing or units reserved by another reagent.
function addon.PlanCraftInputs(snapshot, recipes, merchants, target, crafts)
    local byOutput, tierCache = {}, {}
    for _, recipe in ipairs(recipes) do
        if recipe.output and recipe.yield and recipe.inputs and not recipe.issue then
            byOutput[recipe.output] = byOutput[recipe.output] or {}
            table.insert(byOutput[recipe.output], recipe)
        end
    end
    for _, choices in pairs(byOutput) do
        table.sort(choices, function(a, b) return a.id < b.id end)
    end

    local function copyMap(source)
        local result = {}
        for key, value in pairs(source) do result[key] = value end
        return result
    end

    local function branch(state)
        return { cost = state.cost, extras = copyMap(state.extras), used = copyMap(state.used),
            buys = copyMap(state.buys), steps = copyMap(state.steps) }
    end

    local function addPurchase(state, id, count, size, price, merchant)
        state.cost = state.cost + count * price
        state.buys[#state.buys + 1] = { id = id, count = count, size = size, price = price, merchant = merchant }
    end

    local function auction(state, id, needed)
        local item = snapshot.items[id]
        if not item then return end
        if not tierCache[id] then tierCache[id] = addon.PriceTiers(item) end
        local available = tierCache[id]
        local candidate = branch(state)
        local used = copyMap(state.used[id] or {})
        candidate.used[id] = used
        for index, tier in ipairs(available) do
            local count = math.min(tier.listings - (used[index] or 0), math.ceil(needed / tier.size))
            if count > 0 then
                used[index] = (used[index] or 0) + count
                addPurchase(candidate, id, count, tier.size, tier.buyout)
                needed = needed - count * tier.size
                if needed <= 0 then
                    candidate.extras[id] = -needed
                    return candidate
                end
            end
        end
    end

    local remainingExpansions = 150
    local acquire
    local function ingredients(state, recipe, quantity, depth, active)
        local ids = {}
        for itemID in pairs(recipe.inputs) do ids[#ids + 1] = itemID end
        table.sort(ids)
        for _, id in ipairs(ids) do
            state = acquire(state, id, recipe.inputs[id] * quantity, depth, active)
            if not state then return end
        end
        return state
    end

    acquire = function(previous, id, required, depth, active)
        local state = branch(previous)
        local use = math.min(state.extras[id] or 0, required)
        local needed = required - use
        state.extras[id] = (state.extras[id] or 0) - use
        if needed == 0 then return state end

        local best = auction(state, id, needed)
        local merchant = merchants[id]
        if merchant then
            local count = math.ceil(needed / merchant.size)
            local cost = count * merchant.copper
            if not best or state.cost + cost < best.cost then
                best = branch(state)
                addPurchase(best, id, count, merchant.size, merchant.copper, merchant)
                best.extras[id] = count * merchant.size - needed
            end
        end

        if depth < 3 and not active[id] then
            active[id] = true
            for _, recipe in ipairs(byOutput[id] or {}) do
                if remainingExpansions <= 0 then break end
                remainingExpansions = remainingExpansions - 1
                local batches = math.ceil(needed / recipe.yield)
                local candidate = ingredients(branch(state), recipe, batches, depth + 1, active)
                if candidate and (not best or candidate.cost < best.cost) then
                    candidate.steps[#candidate.steps + 1] = { name = recipe.name, crafts = batches, output = id }
                    candidate.extras[id] = (candidate.extras[id] or 0) + batches * recipe.yield - needed
                    best = candidate
                end
            end
            active[id] = nil
        end
        return best
    end

    local active = {}
    if target.output then active[target.output] = true end
    local state = ingredients({ cost = 0, extras = {}, used = {}, buys = {}, steps = {} }, target, crafts, 0, active)
    if not state or #state.steps == 0 then return end

    local purchases, groups = {}, {}
    for _, buy in ipairs(state.buys) do
        local item, merchant = snapshot.items[buy.id], buy.merchant
        local key = tostring(buy.id) .. (merchant and ":vendor" or ":ah")
        local entry = groups[key]
        if not entry then
            entry = { id = buy.id, name = addon.ResolveMarketItemName(buy.id,
                merchant and merchant.name or item and item.name) or ("Item #" .. buy.id),
                link = item and item.link, merchant = merchant and merchant.merchant,
                timestamp = merchant and merchant.timestamp or snapshot.timestamp,
                plan = {}, purchased = 0, needed = 0 }
            groups[key] = entry
            purchases[#purchases + 1] = entry
        end
        entry.plan[#entry.plan + 1] = { count = buy.count, size = buy.size, price = buy.price }
        entry.purchased = entry.purchased + buy.count * buy.size
        -- Raw demand can span sources. Report planned purchases per source.
        entry.needed = entry.purchased
    end
    table.sort(purchases, function(a, b)
        if a.name == b.name then return (a.merchant or "") < (b.merchant or "") end
        return a.name < b.name
    end)
    return state.cost, purchases, state.steps
end
