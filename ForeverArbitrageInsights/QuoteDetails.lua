local _, addon = ...

local money = addon.FormatCopper

local function text(parent, x, y, caption, font)
    local label = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlight")
    label:SetPoint("TOPLEFT", x, -y)
    label:SetText(caption or "")
    return label
end

local function button(parent, x, y, width, caption, action)
    local control = addon.CreateActionButton(parent)
    control:SetPoint("TOPLEFT", x, -y)
    control:SetSize(width, 24)
    control:SetText(caption)
    control:SetScript("OnClick", action)
    return control
end

function addon.ShowMarketItemLink(item)
    if not item then return end
    local link = addon.CachedMarketLink(item.id, item.name, item.link)
    if not link then return end
    if IsShiftKeyDown and IsShiftKeyDown() and ChatEdit_InsertLink and ChatEdit_InsertLink(link) then return end
    local payload = link:match("|H(.-)|h")
    if payload and SetItemRef then SetItemRef(payload, link, "LeftButton") end
end

local function linkTitle(item)
    return addon.CachedMarketLink(item.id, item.name, item.link) or item.name
end

local function liveSearch(item, status)
    if not addon.OpenLiveBuy then
        status:SetText("Open the Auction House to search live listings.")
        return
    end
    local opened, reason = addon.OpenLiveBuy(item.id, item.name, true)
    if not opened then
        status:SetText(reason)
    elseif not reason then
        status:SetText("Search text prepared. Click Search when WoW is ready.")
    else
        status:SetText("Live listings opened. Verify quantity and price before buying.")
    end
end

function addon.ShoppingItems(quote)
    if quote.purchases then return quote.purchases end
    local plan = {}
    for index = 1, quote.buyThrough or 0 do
        local tier = quote.tiers[index]
        plan[#plan + 1] = { count = tier.listings, size = tier.size, price = tier.buyout }
    end
    if #plan == 0 then return {} end
    return { {
        id = quote.output, name = quote.outputName or quote.name, link = quote.outputLink,
        needed = quote.quantity, purchased = quote.quantity, plan = plan, timestamp = quote.timestamp,
    } }
end

function addon.ArchiveQuote(quote)
    local fields = {
        "name", "output", "outputName", "outputLink", "timestamp", "quantity", "purchase", "sale",
        "commission", "result", "vendor", "recipe", "crafts", "evidence", "market", "recovery", "merchantResale",
        "supportListings", "supportUnits", "historicalCeiling", "observations", "craftSteps",
    }
    local copy = {}
    for _, key in ipairs(fields) do copy[key] = quote[key] end
    copy.purchases = addon.ShoppingItems(quote)
    return copy
end

function addon.BuildShoppingPanel(page, tryCrafting)
    local panel = addon.AuctionPanel(page, 389, 72, 573, 442, "Shopping list")
    local summary = text(panel, 17, 43)
    local rows, items, marked = {}, {}, {}
    local first, selected, quote = 1, nil, nil
    local previous, following, inspect, search, market, done
    local try = button(panel, 387, 7, 166, "Price crafted reagents", function()
        tryCrafting()
    end)
    local count = text(panel, 238, 242, "", "GameFontHighlightSmall")
    local detail = addon.AuctionPanel(panel, 13, 264, 547, 164, "Selected purchase")
    local description = text(detail, 13, 38, "", "GameFontHighlightSmall")
    description:SetWidth(516)
    description:SetJustifyH("LEFT")
    description:SetSpacing(5)
    local status = text(detail, 13, 137, "", "GameFontHighlightSmall")
    status:SetWidth(516)
    status:SetJustifyH("LEFT")
    local copyBox = CreateFrame("EditBox", nil, panel, "InputBoxTemplate")
    copyBox:SetPoint("TOPLEFT", 18, -40)
    copyBox:SetSize(530, 24)
    copyBox:SetAutoFocus(false)
    copyBox:SetScript("OnEscapePressed", copyBox.ClearFocus)
    copyBox:SetScript("OnEnterPressed", copyBox.ClearFocus)
    copyBox:SetScript("OnEditFocusLost", function(self)
        self:Hide()
        summary:Show()
    end)
    copyBox:Hide()

    local function render()
        for index, row in ipairs(rows) do
            local item = items[first + index - 1]
            row.item = item
            row:SetShown(item ~= nil)
            if item then
                row.name:SetText(item.name)
                row.art(item.id, nil, true)
                row.count:SetText(string.format("%d units", item.purchased))
                row.source:SetText(marked[item] and "Checked" or item.merchant and "Merchant" or "Auction House")
                row.highlight:SetShown(item == selected)
            end
        end
        previous:SetEnabled(first > 1)
        following:SetEnabled(first + #rows <= #items)
        count:SetText(#items > 0 and string.format("%d–%d of %d", first, math.min(first + #rows - 1, #items), #items) or "")
        status:SetText("")
        detail:SetShown(selected ~= nil)
        if not selected then return end
        local stacks, total = {}, 0
        for index, tier in ipairs(selected.plan) do
            total = total + tier.count * tier.price
            if index <= 4 then
                stacks[#stacks + 1] = string.format("%d × %d at %s", tier.count, tier.size, money(tier.price))
            end
        end
        if #selected.plan > 4 then stacks[#stacks + 1] = string.format("+%d tiers", #selected.plan - 4) end
        local bagCount = C_Item and C_Item.GetItemCount and C_Item.GetItemCount(selected.id, false) or nil
        local owned = bagCount and ("  •  Bags " .. bagCount) or ""
        local source = selected.merchant and ("Seen at " .. selected.merchant) or "Cached Auction House stacks"
        local observed = selected.timestamp or (quote and quote.timestamp)
        description:SetText(string.format("%s  •  %s  •  %d needed%s\n%s  •  %s\n%s",
            linkTitle(selected), money(total), selected.needed, owned, source,
            observed and date("%m/%d %H:%M", observed) or "Time unavailable", table.concat(stacks, "  /  ")))
        local live = addon.LiveBrowseEvidence and addon.LiveBrowseEvidence(selected.id)
        if live then
            local each = not selected.merchant and #selected.plan > 0
            local highest = 0
            for _, tier in ipairs(selected.plan) do
                if tier.size ~= 1 then each = false end
                highest = math.max(highest, tier.price)
            end
            if each and live.minimum > highest and live.timestamp >= (observed or 0) then
                status:SetText(string.format("Live Buy at %s shows %s minimum. The %s quoted tier was from the earlier scan.",
                    date("%H:%M", live.timestamp), money(live.minimum), money(highest)))
                status:SetTextColor(1, 0.73, 0.37)
            else
                status:SetText(string.format("Native browse minimum: %s  •  %s  •  %d matching item keys",
                    money(live.minimum), date("%H:%M:%S", live.timestamp), live.matches))
                status:SetTextColor(0.84, 0.84, 0.84)
            end
        elseif quote and quote.crafts and bagCount and bagCount >= selected.needed then
            local snapshot = addon.GetSnapshot()
            local item = snapshot and snapshot.items[selected.id]
            local tier = item and addon.PriceTiers(item)[1]
            if tier then
                local rawValue = addon.NetCopper(math.floor(tier.buyout * selected.needed / tier.size), quote.commission)
                status:SetText("You own enough. Selling these reagents at the scanned low would net about " .. money(rawValue) .. ".")
            else
                status:SetText("You already own enough of this reagent for the quoted batch.")
            end
        end
        search:SetEnabled(not selected.merchant and addon.OpenLiveBuy ~= nil)
        market:SetEnabled(addon.OpenMarketItem ~= nil)
        inspect:SetEnabled(addon.CachedMarketLink(selected.id, selected.name, selected.link) ~= nil)
        done:SetText(marked[selected] and "Uncheck" or "Mark checked")
    end

    for index = 1, 4 do
        local row = CreateFrame("Button", nil, panel)
        row:SetPoint("TOPLEFT", 14, -(73 + (index - 1) * 39))
        row:SetSize(545, 36)
        row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
        row.highlight = row:CreateTexture(nil, "BACKGROUND")
        row.highlight:SetAllPoints()
        row.highlight:SetColorTexture(0.39, 0.28, 0.12, 0.60)
        row.art = addon.ItemArtwork(row, 9, 7, 22)
        row.name = text(row, 42, 12)
        row.name:SetWidth(250)
        row.name:SetJustifyH("LEFT")
        row.name:SetWordWrap(false)
        row.count = text(row, 310, 12)
        row.source = text(row, 422, 12, "", "GameFontHighlightSmall")
        row:SetScript("OnClick", function(self)
            selected = self.item
            render()
        end)
        rows[index] = row
    end
    previous = button(panel, 16, 235, 95, "Previous", function()
        first = first - #rows
        selected = items[first]
        render()
    end)
    following = button(panel, 122, 235, 95, "Next", function()
        first = first + #rows
        selected = items[first]
        render()
    end)
    button(panel, 401, 235, 144, "Select list to copy", function()
        local list = {}
        for _, item in ipairs(items) do
            local stacks = {}
            for _, tier in ipairs(item.plan) do
                stacks[#stacks + 1] = string.format("%d x %d @ %s", tier.count, tier.size, money(tier.price))
            end
            list[#list + 1] = string.format("%s: %s (%s)", item.name, table.concat(stacks, ", "),
                item.merchant or "Auction House")
        end
        if quote and quote.craftSteps then
            for _, step in ipairs(quote.craftSteps) do
                list[#list + 1] = string.format("Craft %s ×%d", step.name, step.crafts)
            end
        end
        copyBox:SetText(table.concat(list, " | "))
        summary:Hide()
        copyBox:Show()
        copyBox:SetFocus()
        copyBox:HighlightText()
    end)
    local steps = button(panel, 298, 235, 97, "Craft steps", function(self)
        if not quote or not quote.craftSteps or not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText("Craft these first")
        for _, step in ipairs(quote.craftSteps) do
            GameTooltip:AddLine(string.format("%s ×%d", step.name, step.crafts), 1, 1, 1)
        end
        GameTooltip:Show()
    end)
    steps:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    search = button(detail, 13, 105, 113, "Search live AH", function()
        if selected then liveSearch(selected, status) end
    end)
    market = button(detail, 135, 105, 115, "Market depth", function()
        if selected and addon.OpenMarketItem and addon.OpenMarketItem(selected.id, true) then
            addon.HideTools()
        else
            status:SetText("Open the Auction House to view market depth.")
        end
    end)
    inspect = button(detail, 259, 105, 100, "Item link", function() addon.ShowMarketItemLink(selected) end)
    done = button(detail, 368, 105, 113, "Mark checked", function()
        if selected then marked[selected] = not marked[selected]; render() end
    end)
    panel:SetScript("OnShow", render)
    return panel, function(value)
        quote = value
        items = addon.ShoppingItems(value)
        marked, first, selected = {}, 1, items[1]
        try:SetEnabled(value.recipe ~= nil)
        steps:SetShown(value.craftSteps ~= nil)
        summary:SetText(string.format("%d components  •  %s quoted cost  •  %d output units",
            #items, money(value.result.investment), value.quantity))
        render()
    end
end

function addon.BuildEvidencePanel(page)
    local panel = addon.AuctionPanel(page, 389, 72, 573, 442, "Quote evidence")
    local source = text(panel, 18, 47)
    source:SetWidth(535)
    source:SetJustifyH("LEFT")
    source:SetSpacing(6)
    local calculation = addon.AuctionPanel(panel, 14, 181, 545, 207, "Scenario math")
    local columns = {}
    local metricLabels = {
        "Gross sales", "AH cut", "Acquisition spend", "Deposit lost", "Cash change", "Unsold inventory", "Modeled profit",
        "Minimum ask at target return", "Maximum spend at target return",
    }
    for index, title in ipairs(metricLabels) do
        local y = 35 + (index - 1) * 18
        text(calculation, 13, y, title)
        columns[index] = text(calculation, 278, y)
    end
    local output, status = nil, text(panel, 251, 412, "", "GameFontHighlightSmall")
    local link = button(panel, 17, 405, 99, "Output link", function() addon.ShowMarketItemLink(output) end)
    local cached = button(panel, 126, 405, 114, "Cached depth", function()
        if output and addon.OpenMarketItem and addon.OpenMarketItem(output.id, true) then
            addon.HideTools()
        else
            status:SetText("Open the Auction House to view cached depth.")
        end
    end)
    panel:Hide()
    return panel, function(quote, scenario, outcome)
        output = quote and quote.output and { id = quote.output, name = quote.outputName, link = quote.outputLink } or nil
        status:SetText("")
        link:SetEnabled(output ~= nil and addon.CachedMarketLink(output.id, output.name, output.link) ~= nil)
        cached:SetEnabled(output ~= nil and addon.OpenMarketItem ~= nil)
        local evidence = quote and quote.evidence
        local lines = {}
        if quote then
            lines[#lines + 1] = date("Market snapshot  %Y-%m-%d %H:%M", quote.timestamp)
            if evidence and evidence.kind == "crafting" then
                lines[#lines + 1] = string.format("Output: %d listed across %d auctions. Cheapest stack: %d for %s.",
                    evidence.units, evidence.listings, evidence.lowSize, money(evidence.lowPrice))
                lines[#lines + 1] = string.format("Recipe: %d output per craft  •  Target %s after %.1f%% price discount.",
                    quote.recipe.yield, money(quote.sale), evidence.priceRisk)
                if quote.market then lines[#lines + 1] = quote.market.detail end
                if quote.craftSteps then lines[#lines + 1] = "Acquisition includes known intermediate crafts." end
            elseif evidence and evidence.kind == "undercut" then
                lines[#lines + 1] = string.format("Clear %d units for %s. Next ask: %s per unit.",
                    quote.quantity, money(quote.result.investment), money(evidence.nextAsk))
                lines[#lines + 1] = string.format("%d units in %d listings within 5%% of that ask.",
                    evidence.listedUnits, evidence.listingCount)
                lines[#lines + 1] = "Lost deposits of " .. money(quote.result.profit) .. " erase the projected gain."
            elseif evidence and evidence.kind == "flip" then
                lines[#lines + 1] = string.format("Earlier low asks cap resale at %s (%d scans).",
                    money(evidence.historyCap), evidence.observations)
                lines[#lines + 1] = string.format("Nearby asks cover %d units across %d listings. Sales volume is unknown.",
                    evidence.listedUnits, evidence.listingCount)
            elseif evidence and evidence.kind == "recovery" then
                lines[#lines + 1] = string.format("Speculative recovery to an earlier price. Reference %s from %d scans.",
                    money(evidence.reference), evidence.observations)
                lines[#lines + 1] = "A price recovery and sale are both uncertain."
            elseif evidence and evidence.kind == "merchantResale" then
                lines[#lines + 1] = string.format("Purchase source: %s. Resale reference %s from %d scans.",
                    evidence.merchant, money(evidence.reference), evidence.observations)
                lines[#lines + 1] = string.format("Observed nearby depth: %d units. Sales volume is unknown.", evidence.listedUnits)
            elseif evidence and evidence.kind == "vendor" then
                lines[#lines + 1] = "Cached in-game NPC sell value: " .. money(evidence.unitValue) .. " per unit."
            end
            if evidence and evidence.soldUnits then
                lines[#lines + 1] = string.format("Your logged sales in the last 72 hours covered %d units at this price or better.", evidence.soldUnits)
            end
            if scenario.quantity ~= quote.quantity or scenario.purchase ~= math.ceil(quote.purchase) then
                lines[#lines + 1] = "You changed volume or cost. The scenario no longer uses the original stack total."
            else
                lines[#lines + 1] = "The Shopping list shows the exact stacks and merchant sources used for acquisition."
            end
        else
            lines[#lines + 1] = "Scenario inputs were entered or saved manually."
        end
        source:SetText(table.concat(lines, "\n"))
        local gross = outcome.sold * scenario.sale
        local values = { gross, gross - outcome.netSales, outcome.investment,
            outcome.lostDeposit, outcome.cashNet, outcome.inventory, outcome.profit,
            outcome.targetAsk, outcome.maxAcquisition }
        for index, label in ipairs(columns) do label:SetText(values[index] and money(values[index]) or "—") end
    end
end
