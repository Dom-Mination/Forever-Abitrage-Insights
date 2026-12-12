local _, addon = ...

local function label(frame, x, y, caption, font)
    local text = frame:CreateFontString(nil, "OVERLAY", font or "GameFontHighlight")
    text:SetPoint("TOPLEFT", x, -y)
    text:SetText(caption)
    return text
end

local function button(frame, x, y, width, caption, action)
    local control = addon.CreateActionButton(frame)
    control:SetPoint("TOPLEFT", x, -y)
    control:SetSize(width, 24)
    control:SetText(caption)
    control:SetScript("OnClick", action)
    return control
end

local function input(frame, x, y, width, max)
    local box = CreateFrame("EditBox", nil, frame, "InputBoxTemplate")
    box:SetPoint("TOPLEFT", x, -y)
    box:SetSize(width, 23)
    box:SetAutoFocus(false)
    box:SetMaxLetters(max)
    box:SetScript("OnEscapePressed", box.ClearFocus)
    box:SetScript("OnEnterPressed", box.ClearFocus)
    return box
end

local money = addon.FormatCopper

local function bagLocation(bag, slot)
    return ItemLocation and ItemLocation:CreateFromBagAndSlot(bag, slot)
end

local function depositFor(item, location, duration, units)
    local api = C_AuctionHouse
    if not api or not location or not location:IsValid() or not api.GetItemCommodityStatus then return end
    local status = api.GetItemCommodityStatus(location)
    local kinds = Enum and Enum.ItemCommodityStatus
    if not kinds then return end
    if status == kinds.Commodity and api.CalculateCommodityDeposit then
        return api.CalculateCommodityDeposit(item.id, duration, units)
    end
    if status == kinds.Item and api.CalculateItemDeposit then
        return api.CalculateItemDeposit(location, duration, units)
    end
end

function addon.EstimateListingDeposit(itemID, itemLink, duration, units)
    if not AuctionHouseFrame or not AuctionHouseFrame:IsVisible() or not C_Container then return end
    for bag = 0, (NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4) do
        for slot = 1, C_Container.GetContainerNumSlots(bag) do
            local item = C_Container.GetContainerItemInfo(bag, slot)
            if item and item.itemID == itemID and not item.isBound
                and (not itemLink or item.hyperlink == itemLink) then
                local deposit = depositFor({ id = itemID }, bagLocation(bag, slot), duration, units)
                if type(deposit) == "number" and deposit >= 0 then return deposit end
            end
        end
    end
end

local function canSell(location, info)
    if not location or not location:IsValid() or not info or info.isLocked or info.isBound then return false end
    if C_AuctionHouse and C_AuctionHouse.IsSellItemValid then
        return C_AuctionHouse.IsSellItemValid(location, false)
    end
    return true
end

local listingLow = addon.MatchingListingLow

local function inventory(blocked)
    local items, groups = {}, {}
    if not C_Container then return items end
    for bag = 0, (NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4) do
        for slot = 1, C_Container.GetContainerNumSlots(bag) do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            local slotKey = bag .. ":" .. slot
            local old = blocked[slotKey]
            local guid = info and C_Item and C_Item.GetItemGUID and C_Item.GetItemGUID(bagLocation(bag, slot))
            if old and (not info or old.link ~= info.hyperlink or old.count ~= info.stackCount or old.guid ~= guid) then
                blocked[slotKey] = nil
            end
            if info and not blocked[slotKey] and canSell(bagLocation(bag, slot), info) then
                local key = addon.AuctionVariantKey(info.hyperlink) or slotKey
                local item = groups[key]
                if not item then
                    item = {key=key, bag=bag, slot=slot, id=info.itemID, link=info.hyperlink,
                        name=info.hyperlink and info.hyperlink:match("%[(.-)%]") or ("Item #" .. info.itemID),
                        hasNoValue=info.hasNoValue, quality=info.quality, count=info.stackCount, icon=info.iconFileID, guid=guid, total=0, stacks=0}
                    groups[key] = item
                    items[#items + 1] = item
                end
                item.total = item.total + info.stackCount
                item.stacks = item.stacks + 1
            end
        end
    end
    table.sort(items, function(a, b)
        if a.name ~= b.name then return a.name < b.name end
        if a.bag ~= b.bag then return a.bag < b.bag end
        return a.slot < b.slot
    end)
    return items
end

local function vendorUnitPrice(item)
    local lookup = C_Item and C_Item.GetItemInfo or GetItemInfo
    if lookup then return addon.VendorPayout(item.id, (select(11, lookup(item.link or item.id))), item.hasNoValue) end
end

-- A trial ask is a posting default only. Never feed it back into scan history.
local gearMarkup = {[0]=1.25, [1]=1.5, [2]=2, [3]=4, [4]=8}
local function listingQuote(snapshot, item)
    if not item then return end
    local observed = listingLow(snapshot, item)
    if observed and observed > 0 then return observed end
    local gear = not addon.HasComparableAuctionVariants(item.id)
    if gear and snapshot and snapshot.items[item.id] then
        local related = addon.LowestScannedAsk(snapshot, item.id)
        if related and related > 0 then
            return related, "Lowest ask for another or unspecified variant"
        end
    end
    local lookup = C_Item and C_Item.GetItemInfo or GetItemInfo
    local quality, vendor = item.quality, 0
    if lookup then
        local _, _, cachedQuality, _, _, _, _, _, _, _, value = lookup(item.link or item.id)
        quality, vendor = cachedQuality or quality, addon.VendorPayout(item.id, value, item.hasNoValue) or 0
    end
    local multiplier = gear and (gearMarkup[math.min(quality or 1, 4)] or 1.5) or 1.5
    if vendor > 0 then
        return math.ceil(vendor * multiplier), string.format("Vendor value x %g", multiplier)
    end
    -- With no vendor anchor use one silver, scaled by the same quality factor for gear.
    return math.ceil(100 * (gear and multiplier or 1)), "Starter price without a vendor or market quote"
end

-- Consider only the next price above a single cheap listing with little stock.
local function higherAsk(tiers, low)
    if not tiers or not low then return end
    local cheaperUnits, cheapListings, support = 0, 0, 0
    local nextUnit
    for _, tier in ipairs(tiers) do
        local unit = tier.buyout / tier.size
        if unit == low then
            cheaperUnits = cheaperUnits + tier.size * tier.listings
            cheapListings = cheapListings + tier.listings
        elseif not nextUnit or unit == nextUnit then
            nextUnit = unit
            support = support + tier.listings
        else
            break
        end
    end
    if cheapListings == 1 and cheaperUnits <= 5 and support >= 2
        and math.floor(nextUnit) >= low * 1.10 then
        return math.floor(nextUnit), cheaperUnits, support
    end
end

local function thresholdText(gain, deposit)
    if estimateBasis and validPrice and (gain == nil or gain > 0) then
            verdict:SetText("Trial listing")
            verdict:SetTextColor(1, 0.82, 0.52)
        elseif gain == nil then return "—" end
    if gain == 0 then return "Ties vendor" end
    if gain < 0 then return "Vendor wins" end
    return deposit and string.format("%.1f%%", deposit / (gain + deposit) * 100) or "—"
end

function addon.BuildSellingPage(page, auction, browse)
    local bags = addon.AuctionPanel(page, 18, 27, 380, 477, "Items in your bags")
    local quote = addon.AuctionPanel(page, 408, 27, 554, 477, "Listing preview")
    label(bags, 14, 49, "Search bags")
    local search = input(bags, 105, 42, 255, 80)
    local position = label(bags, 115, 448, "")
    local card = CreateFrame("Button", nil, quote)
    card:SetPoint("TOPLEFT", 16, -42)
    card:SetSize(58, 58)
    card:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square")
    local cardIcon = card:CreateTexture(nil, "ARTWORK")
    cardIcon:SetAllPoints()
    local title = label(quote, 89, 45, "Select an item", "GameFontNormalLarge")
    title:SetWidth(295)
    title:SetJustifyH("LEFT")
    title:SetWordWrap(false)
    local verdict = label(quote, 390, 44, "", "GameFontNormalLarge")
    verdict:SetWidth(148)
    verdict:SetJustifyH("RIGHT")
    verdict:SetWordWrap(false)
    local snapshotLabel = label(quote, 89, 76, "")
    local depths = {}
    for index = 1, 2 do depths[index] = label(quote, 16, 95 + index * 20, "") end
    label(quote, 16, 168, "Units")
    local quantity = input(quote, 67, 161, 55, 5)
    quantity:SetNumeric(true)
    label(quote, 148, 168, "Price / unit")
    local price = addon.CreateMoneyInput(quote, 241, 161)
    local vendorLine = addon.AuctionMetric(quote, 15, 196, 256, "Vendor proceeds")
    local proceeds = addon.AuctionMetric(quote, 284, 196, 255, "AH proceeds after cut")
    local headers = { "Duration", "Deposit", "Better payout\nif sold", "After one expiry", "Break-even\nchance" }
    local columns = { 16, 92, 198, 315, 432 }
    local comparisons = {}
    local function comparisonCell(column, y, caption, font)
        local cell = label(quote, columns[column], y, caption, font)
        local nextEdge = columns[column + 1] or 548
        cell:SetWidth(nextEdge - columns[column] - 8)
        cell:SetJustifyH("LEFT")
        cell:SetWordWrap(false)
        return cell
    end
    for column, caption in ipairs(headers) do
        local heading = comparisonCell(column, 266, caption, "GameFontNormalSmall")
        heading:SetHeight(29)
        heading:SetJustifyV("BOTTOM")
    end
    local durations = { "2 hr", "8 hr", "24 hr" }
    local duration = addon.Database().sellDuration
    if not durations[duration] then duration = 2 end
    local durationButtons, renderEstimate = {}
    local selectedBand = quote:CreateTexture(nil, "ARTWORK")
    selectedBand:SetSize(530, 22)
    selectedBand:SetColorTexture(0.73, 0.54, 0.25, 0.22)
    for index, caption in ipairs(durations) do
        local y = 277 + index * 24
        local choice = CreateFrame("CheckButton", nil, quote, "UIRadioButtonTemplate")
        choice:SetSize(18, 18)
        choice:SetPoint("TOPLEFT", columns[1], -(y - 2))
        choice:SetHitRectInsets(-4, -42, -3, -3)
        local name = label(quote, columns[1] + 21, y, caption)
        choice:SetFontString(name)
        choice:SetText(caption)
        name:ClearAllPoints()
        name:SetPoint("LEFT", choice, "RIGHT", 3, 0)
        durationButtons[index] = choice
        choice:SetScript("OnClick", function()
            duration = index
            addon.Database().sellDuration = index
            renderEstimate()
        end)
        local row = {}
        for column = 2, #columns do row[column] = comparisonCell(column, y, "—") end
        comparisons[index] = row
    end
    local hint = label(quote, 16, 391, "")
    hint:SetWidth(520)
    hint:SetJustifyH("LEFT")
    local selected, filtered, items, offset = nil, {}, {}, 0
    local pricedOnly, auctionOnly = false, false
    local lowest, estimateBasis, higher, useHigher
    local openSell, marketButton, useLowest, sell, posting
    local blocked, continuation = {}, nil
    local refresh, render
    local postStatus = label(quote, 16, 459, "", "GameFontHighlightSmall")
    postStatus:SetWidth(522)
    postStatus:SetJustifyH("LEFT")

    renderEstimate = function()
        local units, unitPrice = tonumber(quantity:GetText()), price:GetCopper()
        local validUnits = selected and units and units % 1 == 0 and units >= 1 and units <= selected.count
        local validPrice = unitPrice and unitPrice >= 1
        local vendorUnit = selected and vendorUnitPrice(selected)
        local vendor = validUnits and vendorUnit and vendorUnit * units
        local net
        local location = validUnits and bagLocation(selected.bag, selected.slot)
        if validUnits and validPrice then
            local gross = units * unitPrice
            net = addon.NetCopper(gross, addon.Assumptions().commission)
            proceeds:SetText(money(net) .. "  •  " .. money(gross) .. " gross")
        else
            proceeds:SetText(selected and "Enter price and quantity" or "—")
        end
        if vendor and vendorUnit > 0 then
            vendorLine:SetText(money(vendor) .. "  •  " .. money(vendorUnit) .. " / unit")
        elseif selected then
            vendorLine:SetText(vendorUnit == 0 and "No vendor gold" or "Vendor value unavailable")
        else
            vendorLine:SetText("—")
        end
        local gain = net and vendor and net - vendor
        if gain == nil then
            verdict:SetText("")
        elseif gain > 0 then
            verdict:SetText("Auction it")
            verdict:SetTextColor(0.45, 0.95, 0.48)
        else
            verdict:SetText("Vendor it")
            verdict:SetTextColor(1, 0.42, 0.38)
        end
        for index, row in ipairs(comparisons) do
            local deposit = location and depositFor(selected, location, index, units)
            row[2]:SetText(deposit and money(deposit) or "—")
            row[3]:SetText(addon.PayoutDifference(gain, money, true))
            row[4]:SetText(addon.PayoutDifference(gain and deposit and gain - deposit, money, true))
            row[5]:SetText(thresholdText(gain, deposit))
            durationButtons[index]:SetChecked(index == duration)
        end
        selectedBand:ClearAllPoints()
        selectedBand:SetPoint("LEFT", durationButtons[duration], "LEFT", -5, 0)
        if sell then
            sell:SetText("Post for " .. durations[duration])
            sell:SetEnabled(not posting() and not not (validUnits and validPrice))
        end
        if render then render() end
    end

    local function pick(item, preserveDraft)
        local followLowest = not preserveDraft or price:GetCopper() == lowest
        selected = item
        local snapshot = addon.GetSnapshot()
        local market = item and snapshot and snapshot.items[item.id]
        local comparable = item and addon.HasComparableAuctionVariants(item.id)
        local tiers = comparable and market and addon.PriceTiers(market)
        title:SetText(item and (item.link or item.name) or "Select an item")
        cardIcon:SetTexture(item and item.icon)
        card:SetShown(item ~= nil)
        snapshotLabel:SetText(snapshot and date("Snapshot %m/%d %H:%M  •  Prices grouped by item ID", snapshot.timestamp)
            or "Scan the Auction House for cached prices.")
        for index, text in ipairs(depths) do
            local tier = tiers and tiers[index]
            if tier then
                text:SetText(string.format("%.2fc per unit   •   %s per stack of %d   •   %d listings",
                    tier.buyout / tier.size, money(tier.buyout), tier.size, tier.listings))
            else
                text:SetText(index == 1 and item and "No matching buyouts in the snapshot." or "")
            end
        end
        local low, basis = listingQuote(snapshot, item)
        lowest = low and math.max(1, math.floor(low))
        estimateBasis = basis
        useLowest:SetText(basis and "Use estimate" or "Use lowest")
        useLowest:SetEnabled(not not lowest)
        if basis then
            snapshotLabel:SetText("Estimated buyout  •  No matching scan price")
            depths[1]:SetText(basis .. "  •  " .. money(lowest) .. " per item")
        elseif item and not comparable then
            snapshotLabel:SetText(lowest and date("Matching gear price from scan %m/%d %H:%M", snapshot.timestamp)
                or "No price for this variant. Enter a buyout per item below.")
            depths[1]:SetText(lowest and ("Lowest matching buyout: " .. money(lowest) .. " per item") or "")
        end
        local evidence = tiers
        if market and market.variantAsks and not comparable then
            local asks = market.variantAsks[addon.AuctionVariantKey(item.link)]
            if asks then evidence = addon.PriceTiers({stacks={[1]=asks}}) end
        end
        local below, support
        higher, below, support = higherAsk(evidence, not basis and low)
        useHigher:SetShown(higher ~= nil)
        if higher then
            depths[2]:SetText(string.format("%s / unit: %d listings there, only %d units below.",
                money(higher), support, below))
        end
        if not preserveDraft then
            quantity:SetText(item and tostring(item.count) or "")
        end
        if followLowest then price:SetCopper(lowest) end
        hint:SetText(item and string.format("%d available in %d bag stack%s. Each click posts the shown quantity. Matching copies use the same unit price.",
            item.total, item.stacks, item.stacks == 1 and "" or "s") or "Choose an item to prepare its listing.")
        openSell:SetEnabled(item ~= nil)
        marketButton:SetEnabled(item ~= nil)
        renderEstimate()
    end

    local function checkedLocation(item)
        local location = bagLocation(item.bag, item.slot)
        local info = C_Container.GetContainerItemInfo(item.bag, item.slot)
        if not canSell(location, info) or info.itemID ~= item.id or info.hyperlink ~= item.link
            or info.stackCount ~= item.count then return end
        if item.guid and C_Item.GetItemGUID(location) ~= item.guid then return end
        return location
    end

    local function draft()
        if not selected or not auction:IsVisible() then return end
        local units, unitPrice = tonumber(quantity:GetText()), price:GetCopper()
        local location = checkedLocation(selected)
        if not location then
            postStatus:SetText("The bag slot changed. Select the stack again.")
            return
        end
        if not units or units % 1 ~= 0 or units < 1 or units > selected.count or not unitPrice or unitPrice < 1 then
            postStatus:SetText("Enter a valid quantity and buyout price.")
            return
        end
        local api = C_AuctionHouse
        if addon.ScanInProgress() or (api and api.IsThrottledMessageSystemReady
            and not api.IsThrottledMessageSystemReady()) then
            postStatus:SetText("The Auction House is busy. Try again when it’s ready.")
            return
        end
        local kinds = Enum and Enum.ItemCommodityStatus
        local kind = api and api.GetItemCommodityStatus and api.GetItemCommodityStatus(location)
        local commodity = kinds and kind == kinds.Commodity
        if not api or not kinds or (not commodity and kind ~= kinds.Item)
            or (commodity and not api.PostCommodity) or (not commodity and not api.PostItem) then
            postStatus:SetText("Use WoW Sell for this item.")
            return
        end
        local available = api.GetAvailablePostCount and api.GetAvailablePostCount(location)
        if available and units > available then
            postStatus:SetText("WoW reports fewer units available to post.")
            return
        end
        local deposit = depositFor(selected, location, duration, units)
        if not deposit or deposit < 0 or deposit > GetMoney() then
            postStatus:SetText("The deposit is unavailable or costs more than you have.")
            return
        end
        local listIndex
        for index, item in ipairs(filtered) do
            if item.key == selected.key then listIndex = index; break end
        end
        return { key = selected.key, listIndex = listIndex, count = selected.count, bag = selected.bag, slot = selected.slot, id = selected.id, link = selected.link,
            guid = selected.guid, name = selected.name, location = location, units = units, price = unitPrice,
            customPrice = unitPrice ~= lowest,
            deposit = deposit, duration = duration, durationName = durations[duration], commodity = commodity }
    end

    local review
    review, posting = addon.CreateSaleSubmitter(page, auction, draft, function(message)
        postStatus:SetText(message)
    end, renderEstimate, function(completed)
        blocked[completed.bag .. ":" .. completed.slot] = completed
        if not selected or selected.key == completed.key then
            continuation = completed
        end
        refresh()
    end)
    sell = button(quote, 16, 432, 153, "Post auction", review)
    openSell = button(quote, 184, 432, 150, "WoW Sell", function()
        if not selected then return end
        local location = checkedLocation(selected)
        if not location then
            postStatus:SetText("The bag slot changed. Select the stack again.")
            return
        end
        local nativeSell = auction.Tabs[2]
        if nativeSell then nativeSell:Click() end
        if auction.SetPostItem then auction:SetPostItem(location) end
    end)
    marketButton = button(quote, 349, 432, 160, "Market depth", function()
        if selected then browse(selected.id) end
    end)
    useLowest = button(quote, 426, 160, 111, "Use lowest", function()
        if lowest then price:SetCopper(lowest); renderEstimate() end
    end)
    useHigher = button(quote, 426, 129, 111, "Use higher", function()
        if higher then price:SetCopper(higher); renderEstimate() end
    end)
    useHigher:Hide()
    quantity:SetScript("OnTextChanged", renderEstimate)
    price:OnChange(renderEstimate)

    local rows = {}
    local previous, following
    local function listingValues(item)
        local snapshot = addon.GetSnapshot()
        local low, basis = listingQuote(snapshot, item)
        local vendor = vendorUnitPrice(item)
        local units, ask = item.count, low and math.max(1, math.floor(low))
        if selected == item then units, ask = tonumber(quantity:GetText()), price:GetCopper() end
        if not units or units % 1 ~= 0 or units < 1 or units > item.count then units = nil end
        local net = units and ask and ask > 0 and addon.NetCopper(units * ask, addon.Assumptions().commission) or nil
        local gain = net and vendor and net - units * vendor
        return low, vendor, units, net, gain, basis
    end

    local function showItemCard(owner, item)
        if not item or not item.link then return end
        GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
        GameTooltip:SetHyperlink(item.link)
        local low, vendor, units, net, gain, basis = listingValues(item)
        local function detail(caption, value)
            addon.CardValue(GameTooltip, caption, value)
        end
        addon.CardSection(GameTooltip, "Your listing")
        if gain then detail("At your price", gain > 0 and "|cff73ef7aAuction it|r" or "|cffff7965Vendor it|r") end
        detail(basis and "Estimated ask / unit" or "Scanned AH low / unit", low and addon.CardMoney(low) or "Unavailable")
        if basis then GameTooltip:AddLine(basis) end
        detail("Vendor / unit", vendor and addon.CardMoney(vendor) or "Unavailable")
        if units then
            local location = checkedLocation(item)
            local deposit = location and depositFor(item, location, duration, units)
            detail("Quantity and duration", string.format("%d units, %s", units, durations[duration]))
            detail("Vendor proceeds", vendor and addon.CardMoney(vendor * units) or "—")
            detail("AH proceeds after cut", net and addon.CardMoney(net) or "—")
            detail("Deposit", deposit and addon.CardMoney(deposit) or "—")
            detail("If auction sells", addon.PayoutDifference(gain, addon.CardMoney))
            detail("After one expiry, then sale", addon.PayoutDifference(gain and deposit and gain - deposit, addon.CardMoney))
            detail("Break-even chance", thresholdText(gain, deposit))
        end
        GameTooltip:Show()
    end

    render = function()
        for index, row in ipairs(rows) do
            local item = filtered[offset + index]
            row.item = item
            row:SetShown(item ~= nil)
            if item then
                row.icon:SetTexture(item.icon)
                row.name:SetText(item.name)
                row.count:SetText(string.format("%d units / %d stacks", item.total, item.stacks))
                local low, vendor, units, net, gain, basis = listingValues(item)
                row.prices:SetText((basis and "Est. " or "AH ") .. (low and (low % 1 == 0 and money(low) or string.format("%.2fc", low)) or "—")
                    .. "   /   Vendor " .. (vendor and money(vendor) or "—") .. " per unit")
                local delta = addon.PayoutDifference(gain, money)
                row.summary:SetText(units and string.format("Post %d: %s net  •  %s",
                    units, net and money(net) or "—", delta) or "Enter a valid listing quantity")
                row.selection:SetShown(selected == item)
            end
        end
        previous:SetEnabled(offset > 0)
        following:SetEnabled(offset + #rows < #filtered)
        position:SetText(#filtered > 0 and string.format("%d–%d of %d items", offset + 1,
            math.min(offset + #rows, #filtered), #filtered) or "No matching items")
    end

    for index = 1, 6 do
        local row = CreateFrame("Button", nil, bags)
        row:SetPoint("TOPLEFT", 12, -(78 + (index - 1) * 55))
        row:SetSize(356, 52)
        row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
        row.selection = row:CreateTexture(nil, "BACKGROUND")
        row.selection:SetAllPoints()
        row.selection:SetColorTexture(0.52, 0.38, 0.18, 0.25)
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetPoint("TOPLEFT", 4, -6)
        row.icon:SetSize(38, 38)
        row.name = label(row, 50, 5, "", "GameFontNormal")
        row.name:SetWidth(177)
        row.name:SetJustifyH("LEFT")
        row.name:SetWordWrap(false)
        row.count = label(row, 231, 6, "", "GameFontHighlightSmall")
        row.prices = label(row, 50, 21, "", "GameFontHighlightSmall")
        row.summary = label(row, 50, 37, "", "GameFontHighlightSmall")
        row.summary:SetWidth(300)
        row.summary:SetJustifyH("LEFT")
        row.summary:SetWordWrap(false)
        row:SetScript("OnClick", function(self)
            continuation = nil
            pick(self.item)
            render()
        end)
        row:SetScript("OnEnter", function(self)
            showItemCard(self, self.item)
        end)
        row:SetScript("OnLeave", function() GameTooltip:Hide() end)
        rows[index] = row
    end

    card:SetScript("OnEnter", function(self)
        showItemCard(self, selected)
    end)
    card:SetScript("OnLeave", function() GameTooltip:Hide() end)
    card:SetScript("OnClick", function() addon.ShowMarketItemLink(selected) end)

    previous = button(bags, 13, 442, 88, "Previous", function()
        offset = offset - #rows
        render()
    end)
    following = button(bags, 275, 442, 88, "Next", function()
        offset = offset + #rows
        render()
    end)
    bags:EnableMouseWheel(true)
    bags:SetScript("OnMouseWheel", function(_, delta)
        if delta > 0 and previous:IsEnabled() then previous:Click() end
        if delta < 0 and following:IsEnabled() then following:Click() end
    end)
    local function filter(resetPage)
        if resetPage then offset = 0 end
        filtered = {}
        local term = string.lower(strtrim(search:GetText()))
        local snapshot = addon.GetSnapshot()
        for _, item in ipairs(items) do
            local low = (pricedOnly or auctionOnly) and listingLow(snapshot, item)
            if (not pricedOnly or low)
                and (not auctionOnly or addon.ShouldAuctionAt(low, vendorUnitPrice(item), item.count))
                and (term == "" or string.find(string.lower(item.name), term, 1, true) or term == tostring(item.id)) then
                filtered[#filtered + 1] = item
            end
        end
        if resetPage or (auctionOnly and selected and not continuation) then
            local visible = false
            for _, item in ipairs(filtered) do
                if selected and item.key == selected.key then visible = true; break end
            end
            if not visible then
                continuation = nil
                pick(filtered[1])
            end
        end
        offset = math.min(offset, math.max(0, math.floor((#filtered - 1) / #rows) * #rows))
        render()
    end
    refresh = function()
        items = inventory(blocked)
        local wanted = continuation and continuation.key or selected and selected.key
        local replacement
        for _, item in ipairs(items) do
            if item.key == wanted then replacement = item; break end
        end
        if continuation and replacement then
            local completed = continuation
            continuation = nil
            pick(replacement)
            if completed.customPrice then price:SetCopper(completed.price) end
            local batch = completed.units < completed.count and math.min(completed.units, replacement.count) or replacement.count
            quantity:SetText(tostring(batch))
            renderEstimate()
        elseif replacement and selected and replacement.count == selected.count and replacement.guid == selected.guid then
            pick(replacement, true)
        else
            pick(replacement)
        end
        filter(false)
        -- A partial post can confirm before the smaller stack appears in bags.
        -- A finished stack with no matching copies advances within the current filter.
        if continuation and continuation.units == continuation.count then
            local index = math.min(continuation.listIndex or 1, #filtered)
            continuation = nil
            if index > 0 then
                offset = math.floor((index - 1) / #rows) * #rows
                pick(filtered[index])
                render()
            end
        end
    end
    button(bags, 13, 416, 140, "Scanned prices only", function(self)
        pricedOnly = not pricedOnly
        self:SetText(pricedOnly and "Show every stack" or "Scanned prices only")
        filter(true)
    end)
    button(bags, 162, 416, 150, "Auction only: Off", function(self)
        auctionOnly = not auctionOnly
        self:SetText(auctionOnly and "Auction only: On" or "Auction only: Off")
        filter(true)
    end)
    search:SetScript("OnTextChanged", function() filter(true) end)
    page:RegisterEvent("BAG_UPDATE_DELAYED")
    page:RegisterEvent("GET_ITEM_INFO_RECEIVED")
    page:SetScript("OnEvent", function(self, event, itemID)
        if not self:IsVisible() then return end
        if event == "BAG_UPDATE_DELAYED" then
            refresh()
        elseif event == "GET_ITEM_INFO_RECEIVED" then
            if auctionOnly then filter(false) else render() end
            if selected and selected.id == itemID then renderEstimate() end
        end
    end)
    page:SetScript("OnShow", function()
        refresh()
        if not selected and filtered[1] then pick(filtered[1]); render() end
    end)
    page.FindBagItem = function(id)
        search:SetText(tostring(id))
        filter(true)
    end
    page.RefreshSnapshot = refresh
end
