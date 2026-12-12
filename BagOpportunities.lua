local _, addon = ...
local money = addon.FormatCopper

function addon.ReadBagAssets()
    local inventory = {}
    if not C_Container then return inventory end
    for bag = 0, (NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4) do
        for slot = 1, C_Container.GetContainerNumSlots(bag) do
            local item = C_Container.GetContainerItemInfo(bag, slot)
            if item and item.itemID and item.stackCount and item.stackCount > 0 and not item.isLocked then
                local id = item.itemID
                local entry = inventory[id]
                if not entry then
                    local link = item.hyperlink
                    local name = link and link:match("|h%[(.-)%]|h")
                    local vendor
                    if C_Item and C_Item.IsItemDataCachedByID and C_Item.IsItemDataCachedByID(id) and C_Item.GetItemInfo then
                        vendor = addon.VendorPayout(id, (select(11, C_Item.GetItemInfo(link or id))), item.hasNoValue)
                    end
                    entry = { id = id, name = addon.ResolveMarketItemName(id, name) or ("Item #" .. id),
                        link = link, icon = item.iconFileID, units = 0, tradable = 0, vendor = vendor }
                    inventory[id] = entry
                end
                entry.units = entry.units + item.stackCount
                if not item.isBound then entry.tradable = entry.tradable + item.stackCount end
            end
        end
    end
    return inventory
end

local function bagSaleValue(item, ah)
    local vendor = item.vendor and item.vendor * item.units
    local afterAH = ah and (item.tradable == item.units and ah
        or (item.vendor and ah + item.vendor * (item.units - item.tradable)))
    return math.max(afterAH or 0, vendor or 0), vendor, afterAH
end

local function auctionPayout(low, discount, units, commission)
    return addon.NetCopper(math.floor(low * discount) * units, commission)
end

function addon.BackpackSaleEstimate()
    local snapshot, settings = addon.GetSnapshot(), addon.Assumptions()
    local discount = 1 - (settings.priceRisk or 0) / 100
    local total, occupied = 0, false
    for id, item in pairs(addon.ReadBagAssets()) do
        occupied = true
        local low = snapshot and item.tradable > 0 and addon.HasComparableAuctionVariants(id)
            and addon.LowestScannedAsk(snapshot, id)
        local ah = low and auctionPayout(low, discount, item.tradable, settings.commission)
        total = total + bagSaleValue(item, ah)
    end
    if total > 0 or not occupied then return total end
end

function addon.BagOpportunities(inventory, snapshot, recipes, assumptions, budget, merchants)
    local sales, crafts, prices = {}, {}, {}
    local market = snapshot and snapshot.items or {}
    local history = snapshot and addon.FlipPriceHistory and addon.FlipPriceHistory(snapshot.timestamp) or {}
    local personal = addon.RecentBagSales and addon.RecentBagSales() or {}
    local commission = assumptions.commission
    local discount = 1 - (assumptions.priceRisk or 0) / 100
    merchants = merchants or {}

    local function tiers(id)
        if not prices[id] then prices[id] = market[id] and addon.PriceTiers(market[id]) or {} end
        return prices[id]
    end

    local function auctionValue(id, units)
        if units <= 0 or not addon.HasComparableAuctionVariants(id) then return end
        local tier = tiers(id)[1]
        if tier then return auctionPayout(tier.buyout / tier.size, discount, units, commission) end
    end

    local function rawValue(id, owned, units)
        if units == 0 then return 0, 0, 0, 0 end
        local sellable = math.min(owned.tradable, units)
        local npc = owned.vendor
        local house = auctionValue(id, sellable)
        if not house and npc == nil then return end
        if sellable < units and npc == nil then return end
        local atAH = house and house > (npc or 0) * sellable and sellable or 0
        local rawAH = atAH > 0 and house or 0
        local rawVendor = (npc or 0) * (units - atAH)
        return rawAH + rawVendor, atAH, rawAH, rawVendor
    end

    for id, item in pairs(inventory) do
        local ah = auctionValue(id, item.tradable)
        local value, vendor, afterAH = bagSaleValue(item, ah)
        if value > 0 then
            sales[#sales + 1] = { id = id, name = item.name, link = item.link, icon = item.icon, units = item.units,
                spend = 0, payout = value, ah = afterAH, vendor = vendor,
                ahUnits = afterAH and afterAH > (vendor or 0) and item.tradable or 0,
                ahPayout = ah,
                action = afterAH and afterAH > (vendor or 0) and "Sell at AH" or "Vendor",
                gain = afterAH and vendor and math.max(0, afterAH - vendor) or nil }
        end
    end

    local function materialCost(id, unowned)
        local stacks = {}
        local cost, units = addon.WholeStackCost(tiers(id), unowned, stacks)
        local merchant = merchants[id]
        if merchant then
            local bundles = math.ceil(unowned / merchant.size)
            local npc = bundles * merchant.copper
            if not cost or npc < cost then return npc, bundles * merchant.size, merchant.merchant end
        end
        return cost, units
    end

    local function quoteRecipe(recipe, count)
        local spend, value, fromBags, needed, consumed = 0, 0, 0, {}, {}
        for id, perCraft in pairs(recipe.inputs) do
            local required = count * perCraft
            local item = inventory[id]
            local owned = item and math.min(item.units, required) or 0
            if owned > 0 then
                -- Use bound units first. Measure the raw sale value actually displaced.
                local full = rawValue(id, item, item.units)
                local remainder = rawValue(id, item, item.units - owned)
                if full == nil or remainder == nil then return end
                local alternative = full - remainder
                fromBags = fromBags + owned
                value = value + alternative
                consumed[id] = owned
            end
            if required > owned then
                local cost, purchased, merchant = materialCost(id, required - owned)
                if not cost then return end
                spend = spend + cost
                if spend > budget then return end
                local snapItem = market[id]
                needed[#needed + 1] = { id = id, count = required - owned, purchased = purchased,
                    cost = cost, merchant = merchant, name = item and item.name or
                        addon.ResolveMarketItemName(id, snapItem and snapItem.name) or ("Item #" .. id) }
            end
        end
        if fromBags == 0 then return end
        local output = market[recipe.output]
        local units = count * recipe.yield
        local revenue = auctionValue(recipe.output, units)
        if not revenue or revenue <= spend + value then return end
        table.sort(needed, function(a, b) return a.name < b.name end)
        return { id = recipe.output, name = recipe.name, outputName = addon.ResolveMarketItemName(recipe.output, output.name),
            link = output.link, icon = output.icon, action = "Craft & sell", count = count, units = units,
            payout = revenue, spend = spend, raw = value, gain = revenue - spend - value,
            unitAsk = math.floor(tiers(recipe.output)[1].buyout / tiers(recipe.output)[1].size * discount),
            needs = needed, consumed = consumed }
    end

    for _, recipe in ipairs(recipes) do
        if recipe.output and recipe.yield and recipe.yield > 0 and not recipe.issue
            and market[recipe.output] and recipe.inputs and next(recipe.inputs) then
            local touchesBags = false
            for id in pairs(recipe.inputs) do if inventory[id] then touchesBags = true; break end end
            if touchesBags then
                local cap = math.min(assumptions.quantity or 20, 100)
                local best
                for count = 1, cap do
                    local quote = quoteRecipe(recipe, count)
                    if quote then
                        local tier = tiers(recipe.output)[1]
                        quote.market = addon.BatchMarket(snapshot, history, recipe.output, quote.unitAsk, quote.units, tier.buyout / tier.size)
                        if quote.market.label ~= "Rescan" and personal[recipe.output] then
                            local sold = 0
                            for _, event in ipairs(personal[recipe.output]) do
                                if event.copper >= addon.NetCopper(event.units * quote.unitAsk, commission) then
                                    sold = sold + event.units
                                end
                            end
                            if sold >= quote.units then
                                quote.market = { rank = 3, label = "Personal sales", detail = string.format(
                                    "Your receipts show %d units sold in the last 72 hours at or above the forecast net price.", sold) }
                            end
                        end
                        if not best or quote.market.rank > best.market.rank
                            or (quote.market.rank == best.market.rank and quote.gain > best.gain) then best = quote end
                    end
                end
                if best then crafts[#crafts + 1] = best end
            end
        end
    end
    table.sort(sales, function(a, b) return a.payout == b.payout and a.name < b.name or a.payout > b.payout end)
    table.sort(crafts, function(a, b)
        if a.market.rank ~= b.market.rank then return a.market.rank > b.market.rank end
        if a.gain ~= b.gain then return a.gain > b.gain end
        return a.name < b.name
    end)
    local totals = { raw = 0, craft = 0, spend = 0, craftedPayout = 0, remainingPayout = 0, count = 0 }
    local salesByID, reserved, consumed = {}, {}, {}
    for _, row in ipairs(sales) do
        salesByID[row.id] = row
        totals.raw = totals.raw + row.payout
    end
    for _, craft in ipairs(crafts) do
        local eligible = craft.market.rank >= 2 and totals.spend + craft.spend <= budget
        local displaced, remainingValues, touched = 0, {}, {}
        for id, used in pairs(craft.consumed) do
            touched[id] = true
            if reserved[id] then eligible = false end
            local item, row = inventory[id], salesByID[id]
            local remaining = item.units - used
            local remainingValue = remaining > 0 and rawValue(id, item, remaining) or 0
            remainingValues[id] = remainingValue or 0
            displaced = displaced + math.max(0, (row and row.payout or 0) - remainingValues[id])
        end
        for _, need in ipairs(craft.needs) do
            touched[need.id] = true
            if reserved[need.id] then eligible = false end
        end
        local gain = craft.payout - craft.spend - displaced
        if eligible and gain > 0 and gain >= (assumptions.minimumProfit or 0) then
            craft.recommended = true
            craft.gain, craft.raw = gain, displaced
            totals.spend = totals.spend + craft.spend
            totals.craftedPayout = totals.craftedPayout + craft.payout
            totals.count = totals.count + 1
            for id in pairs(touched) do reserved[id] = true end
            for id, used in pairs(craft.consumed) do
                consumed[id] = used
                local row = salesByID[id]
                if row then
                    row.forCraft = used
                    row.craftName = craft.name
                    row.remainingPayout = remainingValues[id]
                end
            end
        end
    end
    for _, row in ipairs(sales) do
        totals.remainingPayout = totals.remainingPayout + (row.remainingPayout or row.payout)
    end
    totals.craft = totals.craftedPayout + totals.remainingPayout - totals.spend
    totals.gain = totals.craft - totals.raw
    local plan = {}
    for _, craft in ipairs(crafts) do
        if craft.recommended then
            for _, need in ipairs(craft.needs) do
                plan[#plan + 1] = { action = "Buy", name = need.name, id = need.id,
                    units = need.purchased, needed = need.count, copper = need.cost, merchant = need.merchant,
                    craftName = craft.name, craftCount = craft.count, craftSpend = craft.spend,
                    rawValue = craft.raw, craftPayout = craft.payout, craftGain = craft.gain }
            end
            plan[#plan + 1] = { action = "Craft", name = craft.name, id = craft.id,
                units = craft.count, outputUnits = craft.units }
            plan[#plan + 1] = { action = "Sell at AH", name = craft.outputName or craft.name, id = craft.id,
                link = craft.link, units = craft.units, copper = craft.payout, unitAsk = craft.unitAsk }
        end
    end
    for _, row in ipairs(sales) do
        local item = inventory[row.id]
        local remaining = row.units - (consumed[row.id] or 0)
        local _, ahUnits, ahPayout, vendorPayout = rawValue(row.id, item, remaining)
        if not row.forCraft then
            ahUnits = row.ahUnits
            ahPayout = ahUnits > 0 and row.ahPayout or 0
            vendorPayout = row.payout - ahPayout
        end
        if ahUnits and ahUnits > 0 then
            local tier = tiers(row.id)[1]
            plan[#plan + 1] = { action = "Sell at AH", name = row.name, id = row.id, link = row.link,
                units = ahUnits, copper = ahPayout, unitAsk = math.floor(tier.buyout / tier.size * discount) }
        end
        if vendorPayout and vendorPayout > 0 then
            plan[#plan + 1] = { action = "Vendor", name = row.name, id = row.id, link = row.link,
                units = remaining - (ahUnits or 0), copper = vendorPayout }
        end
    end
    totals.plan = plan
    return sales, crafts, totals
end

function addon.BuildBagOpportunities(page)
    local function label(parent, x, y, caption, font)
        local text = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlight")
        text:SetPoint("TOPLEFT", x, -y)
        text:SetText(caption or "")
        return text
    end
    local function button(parent, x, y, width, caption, action)
        local control = addon.CreateActionButton(parent)
        control:SetPoint("TOPLEFT", x, -y)
        control:SetSize(width, 23)
        control:SetText(caption)
        control:SetScript("OnClick", action)
        return control
    end

    local bagCard = addon.AuctionMetric(page, 18, 18, 300, "Bag sum · Sell as-is")
    local craftCard = addon.AuctionMetric(page, 339, 18, 301, "Bag sum · Craft + sell after costs")
    local gainCard = addon.AuctionMetric(page, 662, 18, 300, "Extra from recommended crafts")
    local columns = { 28, 333, 470, 597, 727, 862 }
    local tableBody, tablePanel = addon.AuctionList(page, 127, 354, columns, 31, 6)
    local headers = { "Item or recipe", "Move", "New spend", "Expected payout", "Extra gain", "" }
    for index, caption in ipairs(headers) do label(tableBody, columns[index], 135, caption, "GameFontNormal") end

    local detail = addon.AuctionPanel(page, 18, 395, 944, 122, "Selected move")
    local summary = label(detail, 14, 39, "")
    local ingredient = label(detail, 14, 65, "", "GameFontHighlightSmall")
    local guidance = label(detail, 14, 83, "", "GameFontHighlightSmall")
    guidance:SetWidth(480)
    guidance:SetJustifyH("LEFT")
    local rows, sales, crafts = {}, {}, {}
    local active, offset, selected, needIndex = "craft", 0, nil, 1
    local mode, previous, following, nextReagent, market, itemLink
    local stamp = label(page, 205, 101, "", "GameFontHighlightSmall")
    local pageText = label(page, 254, 370, "", "GameFontHighlightSmall")
    local planPanel = addon.AuctionPanel(page, 18, 127, 944, 390, "Full bag plan")
    local steps, planRows, planOffset = {}, {}, 0
    local planPrevious, planNext, planToggle, planNotice
    local viewingPlan = false
    local planPosition = label(planPanel, 252, 354, "", "GameFontHighlightSmall")
    local planHint = label(planPanel, 14, 38, "Click Why by a purchase to see which craft pays for it.", "GameFontHighlightSmall")
    planHint:SetWidth(915)
    local function drawPlan()
        for index, row in ipairs(planRows) do
            local number = planOffset + index
            local step = steps[number]
            row.step = step
            row.frame:SetShown(step ~= nil)
            if step then
                row.art(step.id, nil, true)
                row.name:SetText(step.name)
                row.reason:SetText(step.craftName and ("For " .. step.craftName .. "  •  +" .. money(step.craftGain) .. " for the batch") or "")
                row.name:ClearAllPoints()
                row.name:SetPoint("TOPLEFT", 32, step.craftName and -1 or -8)
                row.action:SetText(string.format("%d. %s ×%d", number, step.action, step.units))
                local value = step.copper and money(step.copper)
                row.value:SetText(step.merchant and (value .. "  •  " .. step.merchant)
                    or (step.unitAsk and (money(step.unitAsk) .. " / unit  •  " .. value .. " net")
                    or value or (step.outputUnits .. " made")))
                row.mark:SetText(step.checked and "Undo" or "Done")
                row.why:SetShown(step.craftName ~= nil)
            end
        end
        planPrevious:SetEnabled(planOffset > 0)
        planNext:SetEnabled(planOffset + #planRows < #steps)
        planPosition:SetText(#steps > 0 and string.format("%d–%d of %d steps", planOffset + 1,
            math.min(planOffset + #planRows, #steps), #steps) or "No actions could be priced.")
    end
    for index = 1, 8 do
        local frame = CreateFrame("Frame", nil, planPanel)
        frame:SetPoint("TOPLEFT", 14, -(64 + (index - 1) * 33))
        frame:SetSize(913, 30)
        local row = {frame = frame, art = addon.ItemArtwork(frame, 4, 5, 20)}
        row.name = label(frame, 32, 8)
        row.name:SetWidth(275)
        row.name:SetWordWrap(false)
        row.reason = label(frame, 32, 16, "", "GameFontHighlightSmall")
        row.reason:SetWidth(275)
        row.reason:SetWordWrap(false)
        row.action = label(frame, 321, 8, "", "GameFontNormal")
        row.value = label(frame, 543, 8, "", "GameFontHighlightSmall")
        row.value:SetWidth(181)
        row.value:SetWordWrap(false)
        row.why = button(frame, 741, 3, 62, "Why?", function()
            local step = row.step
            if not step or not step.craftName then return end
            planHint:SetText(string.format("%d needed for %s ×%d. Batch: %s AH proceeds − %s total buys − %s raw sale value = %s extra.",
                step.needed, step.craftName, step.craftCount, money(step.craftPayout), money(step.craftSpend),
                money(step.rawValue), money(step.craftGain)))
        end)
        row.mark = button(frame, 811, 3, 89, "Done", function()
            row.step.checked = not row.step.checked
            drawPlan()
        end)
        planRows[index] = row
        frame:Hide()
    end
    planPrevious = button(planPanel, 14, 346, 106, "Previous", function()
        planOffset = planOffset - #planRows
        drawPlan()
    end)
    planNext = button(planPanel, 130, 346, 106, "Next", function()
        planOffset = planOffset + #planRows
        drawPlan()
    end)
    planNotice = label(planPanel, 488, 354, "", "GameFontHighlightSmall")
    planPanel:Hide()

    local function selectMove(move)
        selected, needIndex = move, 1
    end

    local function drawDetail()
        local entry = selected
        local needs = entry and entry.needs
        local need = needs and needs[needIndex]
        market:SetEnabled(entry ~= nil)
        itemLink:SetEnabled(entry ~= nil)
        nextReagent:SetEnabled(needs ~= nil and #needs > 1)
        if not entry then
            summary:SetText("Review a row for the costs and alternatives.")
            ingredient:SetText("")
            guidance:SetText("")
        elseif needs then
            summary:SetText(string.format("%s ×%d  •  %s payout  −  %s to buy  −  %s bag value  =  %s extra",
                entry.name, entry.count, money(entry.payout), money(entry.spend), money(entry.raw), money(entry.gain)))
            ingredient:SetText(need and string.format("%d/%d  •  %s  •  %d missing / %d to buy  •  %s%s",
                needIndex, #needs, need.name, need.count, need.purchased, money(need.cost),
                need.merchant and (" at " .. need.merchant) or " from Auction House") or "You already have every reagent.")
            guidance:SetText(entry.market.detail)
        else
            summary:SetText(string.format("%s ×%d  •  AH after cut: %s  •  Vendor total: %s",
                entry.name, entry.units, entry.ah and money(entry.ah) or "unknown",
                entry.vendor and money(entry.vendor) or "unknown"))
            ingredient:SetText(entry.forCraft and string.format("Reserve %d for %s  •  Sell %d remaining for %s",
                entry.forCraft, entry.craftName, entry.units - entry.forCraft, money(entry.remainingPayout))
                or ("Suggested move: " .. entry.action))
            guidance:SetText("AH estimates use the cached asking price and assume all eligible units sell.")
        end
        market:SetText(need and not need.merchant and "Find missing reagent" or "Open live market")
    end

    local function render()
        local items = active == "craft" and crafts or sales
        mode:SetText(active == "craft" and "View bag sales" or "View craft gains")
        previous:SetEnabled(offset > 0)
        following:SetEnabled(offset + #rows < #items)
        pageText:SetText(#items > 0 and string.format("%d–%d of %d", offset + 1, math.min(offset + #rows, #items), #items)
            or (active == "craft" and "No profitable crafts using priced bag materials." or "No bag items have a usable price."))
        for index, row in ipairs(rows) do
            local entry = items[offset + index]
            row.entry = entry
            row.frame:SetShown(entry ~= nil)
            if entry then
                row.art(entry.id, entry.icon, true)
                row.name:SetText(entry.name)
                if entry.needs then
                    row.move:SetText(entry.recommended and "Craft" or entry.market.label)
                elseif entry.forCraft then
                    row.move:SetText(entry.forCraft == entry.units and "Use for craft" or "Sell remainder")
                else
                    row.move:SetText(entry.action)
                end
                row.spend:SetText(money(entry.spend))
                row.payout:SetText(money(entry.remainingPayout or entry.payout))
                row.gain:SetText(entry.gain and money(entry.gain) or "—")
            end
        end
        drawDetail()
    end

    for index = 1, 6 do
        local frame = CreateFrame("Frame", nil, tableBody)
        frame:SetPoint("TOPLEFT", 28, -(157 + (index - 1) * 31))
        frame:SetSize(920, 29)
        local row = { frame = frame, art = addon.ItemArtwork(frame, 0, 2, 20) }
        row.name = label(frame, 29, 6)
        row.name:SetWidth(266)
        row.name:SetWordWrap(false)
        row.move = label(frame, columns[2] - 28, 6)
        row.spend = label(frame, columns[3] - 28, 6)
        row.payout = label(frame, columns[4] - 28, 6)
        row.gain = label(frame, columns[5] - 28, 6)
        row.gain:SetTextColor(0.53, 0.87, 0.65)
        button(frame, columns[6] - 32, 1, 90, "Review", function() selectMove(row.entry); drawDetail() end)
        rows[index] = row
    end

    mode = button(page, 28, 94, 159, "View bag sales", function()
        active = active == "craft" and "sale" or "craft"
        offset = 0
        selectMove(nil)
        render()
    end)
    previous = button(page, 28, 362, 99, "Previous", function() offset = offset - #rows; render() end)
    following = button(page, 138, 362, 99, "Next", function() offset = offset + #rows; render() end)
    planToggle = button(page, 650, 94, 149, "Full plan", function()
        viewingPlan = not viewingPlan
        planToggle:SetText(viewingPlan and "Back to comparisons" or "Full plan")
        planPanel:SetShown(viewingPlan)
        tablePanel:SetShown(not viewingPlan)
        detail:SetShown(not viewingPlan)
        previous:SetShown(not viewingPlan)
        following:SetShown(not viewingPlan)
        pageText:SetShown(not viewingPlan)
        mode:SetEnabled(not viewingPlan)
        if viewingPlan then drawPlan() else render() end
    end)
    nextReagent = button(detail, 507, 76, 121, "Next reagent", function()
        needIndex = needIndex % #selected.needs + 1
        drawDetail()
    end)
    market = button(detail, 638, 76, 164, "Open live market", function()
        if not selected then return end
        local need = selected.needs and selected.needs[needIndex]
        if need and need.merchant then need = nil end
        local opened, message
        if addon.OpenLiveBuy then
            local name = selected.needs and selected.outputName or selected.name
            if selected.needs and not selected.outputName then name = nil end
            opened, message = addon.OpenLiveBuy(need and need.id or selected.id,
                need and need.name or name, false, true)
        end
        if opened then addon.HideTools()
        else guidance:SetText(message or "Open the Auction House to search live listings.") end
    end)
    itemLink = button(detail, 812, 76, 116, "Item link", function()
        local need = selected and selected.needs and selected.needs[needIndex]
        if selected then addon.ShowMarketItemLink(need or selected) end
    end)

    local function refresh()
        local snapshot, assumptions = addon.GetSnapshot(), addon.Assumptions()
        local totals
        sales, crafts, totals = addon.BagOpportunities(addon.ReadBagAssets(), snapshot, addon.KnownRecipes(),
            assumptions, addon.InvestmentBudget(assumptions), addon.MerchantPrices())
        steps, planOffset = totals.plan, 0
        planNotice:SetText(money(totals.spend) .. " to buy  •  " .. money(totals.craft) .. " net modeled")
        planHint:SetText("Click Why by a purchase to see which craft pays for it.")
        bagCard:SetText(#sales > 0 and money(totals.raw) or "—")
        craftCard:SetText((totals.count > 0 or #sales > 0) and money(totals.craft) or "—")
        gainCard:SetText(totals.count > 0 and ("+" .. money(totals.gain) .. "  •  " .. totals.count .. " batches") or "No better craft")
        stamp:SetText(snapshot and (date("Scan %m/%d %H:%M", snapshot.timestamp)
            .. "  •  " .. money(totals.spend) .. " to buy  •  " .. money(totals.remainingPayout) .. " from remaining items")
            or "Vendor values only until you scan the Auction House.")
        if active == "craft" and #crafts == 0 and #sales > 0 then active = "sale" end
        offset = 0
        selectMove(nil)
        render()
        if viewingPlan then drawPlan() end
    end

    local refreshPending
    page:RegisterEvent("BAG_UPDATE_DELAYED")
    page:SetScript("OnEvent", function(self)
        if viewingPlan then
            planHint:SetText("Bags changed. This checklist is held steady. Refresh bags to replan.")
            return
        end
        if not self:IsVisible() or refreshPending then return end
        refreshPending = true
        C_Timer.After(0, function()
            refreshPending = false
            if self:IsVisible() then refresh() end
        end)
    end)
    page:SetScript("OnShow", function()
        if viewingPlan and #steps > 0 then drawPlan() else refresh() end
    end)
    button(page, 814, 94, 128, "Refresh bags", refresh)
end
