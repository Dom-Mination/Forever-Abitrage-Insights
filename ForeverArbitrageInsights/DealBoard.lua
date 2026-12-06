local _, addon = ...
local money = addon.FormatCopper

local function label(parent, x, y, format)
    local text = parent:CreateFontString(nil, "OVERLAY", format or "GameFontHighlight")
    text:SetPoint("TOPLEFT", x, -y)
    text:SetJustifyH("LEFT")
    return text
end

local function button(parent, x, y, width, caption, action)
    local control = addon.CreateActionButton(parent)
    control:SetPoint("TOPLEFT", x, -y)
    control:SetSize(width, 24)
    control:SetText(caption)
    control:SetScript("OnClick", action)
    return control
end

local function source(quote)
    if quote.vendor then return "NPC payout  •  " .. quote.quantity .. " units" end
    if quote.merchantResale then return "NPC stock  •  Observed AH depth" end
    if quote.market then return quote.market.label .. "  •  " .. quote.crafts .. " crafts" end
    if quote.observations then return "AH spread  •  " .. quote.observations .. " prior scans" end
    return "Observed buyout prices"
end

function addon.RankDeals(quotes, sort)
    table.sort(quotes, function(a, b)
        if sort == "Evidence" then
            local function rank(q) return q.vendor and 3 or (q.market and q.market.rank or 1) end
            if rank(a) ~= rank(b) then return rank(a) > rank(b) end
        end
        local left, right = a.result, b.result
        if sort == "ROI" and left.roi ~= right.roi then return left.roi > right.roi end
        if sort == "Lowest spend" and left.investment ~= right.investment then return left.investment < right.investment end
        if left.profit ~= right.profit then return left.profit > right.profit end
        return a.name < b.name
    end)
end

function addon.BuildDealBoard(page, openLog)
    local panel = addon.AuctionPanel(page, 278, 187, 684, 317, "Arbitrage shortlist")
    local status = label(panel, 14, 42, "GameFontHighlightSmall")
    status:SetWidth(440)
    local rows, quotes = {}, {}
    local sortOptions = { "Evidence", "Profit", "ROI", "Lowest spend" }
    local sortIndex = 1
    local sortButton
    local function render()
        addon.RankDeals(quotes, sortOptions[sortIndex])
        for index, row in ipairs(rows) do
            local quote = quotes[index]
            row.quote = quote
            row.frame:SetShown(quote ~= nil)
            if quote then
                row.icon(quote.output, nil, true)
                row.name:SetText(quote.name)
                row.detail:SetText(source(quote))
                row.cost:SetText(money(quote.result.investment) .. " spend")
                row.profit:SetText("+" .. money(quote.result.profit))
                row.roi:SetText(string.format("%.1f%% ROI", quote.result.roi))
            end
        end
        sortButton:SetText("Rank: " .. sortOptions[sortIndex])
    end
    sortButton = button(panel, 484, 34, 183, "Rank: Profit", function()
        sortIndex = sortIndex % #sortOptions + 1
        render()
    end)
    button(panel, 550, 269, 117, "Scan activity", openLog)
    local note = label(panel, 14, 278, "GameFontHighlightSmall")
    note:SetText("Supply drops can include expirations and cancellations.")
    for index = 1, 5 do
        local frame = CreateFrame("Frame", nil, panel)
        frame:SetPoint("TOPLEFT", 12, -(61 + (index - 1) * 41))
        frame:SetSize(660, 39)
        local fill = frame:CreateTexture(nil, "BACKGROUND")
        fill:SetAllPoints()
        fill:SetColorTexture(0.22, 0.20, 0.15, index % 2 == 0 and 0.45 or 0.20)
        local row = { frame = frame, icon = addon.ItemArtwork(frame, 8, 6, 26) }
        row.name = label(frame, 45, 4, "GameFontNormal")
        row.name:SetWidth(256)
        row.name:SetWordWrap(false)
        row.detail = label(frame, 45, 22, "GameFontHighlightSmall")
        row.cost = label(frame, 312, 13, "GameFontHighlightSmall")
        row.profit = label(frame, 459, 4)
        row.profit:SetTextColor(0.52, 0.89, 0.62)
        row.roi = label(frame, 459, 22, "GameFontHighlightSmall")
        button(frame, 565, 7, 87, "Review", function()
            if row.quote then addon.AnalyzeQuote(row.quote) end
        end)
        rows[index] = row
        frame:Hide()
    end

    local generation, cacheSnapshot, cacheKey = 0
    local function refresh()
        local snapshot = addon.GetSnapshot()
        local assumptions = addon.Assumptions()
        local budget = addon.InvestmentBudget(assumptions)
        local key = table.concat({ budget, assumptions.quantity, assumptions.commission, assumptions.minimumROI,
            assumptions.minimumProfit or 0, assumptions.priceRisk or 0, assumptions.participation or 100 }, ":")
        if snapshot == cacheSnapshot and key == cacheKey then return end
        cacheSnapshot, cacheKey = snapshot, key
        generation = generation + 1
        local request = generation
        quotes = {}
        if not snapshot then
            status:SetText("Scan the Auction House to find deals.")
            render()
            return
        end
        status:SetText("Checking the latest scan against your budget…")
        local function collect(batch)
            for _, quote in ipairs(batch) do
                local result = quote.result
                if result and result.roi and result.profit > 0 and result.roi >= assumptions.minimumROI
                    and result.profit >= (assumptions.minimumProfit or 0) then quotes[#quotes + 1] = quote end
            end
        end
        local recipes, merchants = addon.KnownRecipes(), addon.MerchantPrices()
        collect(addon.CraftingQuotes(snapshot, assumptions, recipes, budget, merchants))
        local bagSales = addon.RecentBagSales()
        local history = addon.FlipPriceHistory(snapshot.timestamp)
        collect(addon.MerchantResaleQuotes(snapshot, assumptions, budget, history, merchants))
        local first = 1
        local function batch()
            if request ~= generation then return end
            local last = math.min(first + 149, #snapshot.ids)
            local ids = {}
            for index = first, last do ids[#ids + 1] = snapshot.ids[index] end
            local slice = { ids = ids, items = snapshot.items, timestamp = snapshot.timestamp }
            collect(addon.FlippingQuotes(slice, assumptions, budget, history, false, bagSales))
            collect(addon.VendorQuotes(slice, assumptions, budget))
            first = last + 1
            if first <= #snapshot.ids then
                C_Timer.After(0, batch)
            else
                local summary = #quotes > 0 and string.format("%d meet your filters", #quotes) or "No deals meet your filters"
                local context = time() - snapshot.timestamp > 86400 and "Prices over a day old; rescan before buying."
                    or ("Budget " .. money(budget))
                status:SetText(summary .. "  •  " .. context)
                render()
            end
        end
        render()
        C_Timer.After(0, batch)
    end
    panel:SetScript("OnShow", refresh)
    panel:SetScript("OnHide", function()
        generation = generation + 1
        cacheKey = nil
    end)
    return panel, refresh
end
