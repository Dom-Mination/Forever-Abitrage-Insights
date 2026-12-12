local _, addon = ...
local cash = addon.FormatCopper

local function button(parent, x, y, width, title, action)
    local b = addon.CreateActionButton(parent)
    b:SetPoint("TOPLEFT", x, -y)
    b:SetSize(width, 24)
    b:SetText(title)
    b:SetScript("OnClick", action)
    return b
end

local function label(parent, x, y, width, font)
    local text = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlight")
    text:SetPoint("TOPLEFT", x, -y)
    text:SetWidth(width)
    text:SetJustifyH("LEFT")
    return text
end

function addon.BuildFlipViews(page, openSelling, showScan)
    local overview = CreateFrame("Frame", nil, page)
    overview:SetPoint("TOPLEFT", 0, -28)
    overview:SetPoint("BOTTOMRIGHT")
    local charts, showItem, chartQuote
    local function openChart(id, quote)
        chartQuote = quote
        if not charts then
            charts = CreateFrame("Frame", nil, page)
            charts:SetAllPoints()
            charts:SetFrameLevel(page:GetFrameLevel()+40)
            charts:EnableMouse(true)
            charts:EnableMouseWheel(true)
            local bg = charts:CreateTexture(nil, "BACKGROUND")
            bg:SetAllPoints()
            bg:SetColorTexture(0.065, 0.045, 0.032, 1)
            local threshold = label(charts, 254, 501, 870)
            showItem = addon.BuildMarketExplorer(charts, showScan, function(itemID)
                local q = chartQuote
                threshold:SetText(q and q.result and q.output == itemID and
                    ("Break-even sold: " .. addon.FlipBreakEvenText(q) .. " at " .. cash(q.sale) .. " each, before lost deposits.") or "")
            end)
            button(charts, 727, 473, 160, "Back to Flipping", function() charts:Hide() end)
        end
        charts:Show()
        showItem(id)
    end
    addon.BuildOpportunityPage(overview, false, addon.AnalyzeQuote, false, openChart)
    local panel = CreateFrame("Frame", nil, page)
    panel:SetAllPoints()
    panel:Hide()
    local mode, rows, entries, offset, generation = 1, {}, {}, 0, 0
    local selected, refresh, render, draw
    local tabs = {}
    local titles = {"Overview", "Discounts", "Trending Down"}
    for i, title in ipairs(titles) do
        tabs[i] = button(page, 18+(i-1)*150, 2, 146, title, function()
            mode = i
            overview:SetShown(i == 1)
            panel:SetShown(i ~= 1)
            for j, tab in ipairs(tabs) do tab:SetEnabled(j ~= i) end
            if i ~= 1 then refresh() else generation = generation + 1 end
        end)
    end
    tabs[1]:Disable()
    local list = addon.AuctionPanel(panel, 18, 40, 483, 470, "Items")
    local detail = addon.AuctionPanel(panel, 511, 40, 670, 470, "Selected item")
    local status = label(list, 14, 39, 450)
    local title = label(detail, 16, 38, 635, "GameFontNormalLarge")
    local facts = label(detail, 16, 70, 636)
    local chart = addon.CreateChart(detail, 14, 118, 640, 180, 16)
    local note = label(detail, 16, 306, 635)
    local form = CreateFrame("Frame", nil, detail)
    form:SetPoint("TOPLEFT", 16, -365)
    form:SetSize(630, 80)
    label(form, 0, 0, 75):SetText("Units bought")
    local units = CreateFrame("EditBox", nil, form, "InputBoxTemplate")
    units:SetPoint("TOPLEFT", 4, -22)
    units:SetSize(64, 24)
    units:SetAutoFocus(false)
    units:SetNumeric(true)
    label(form, 90, 0, 180):SetText("Total actually paid")
    local paid = addon.CreateMoneyInput(form, 90, 22)
    button(form, 315, 22, 170, "Record purchase", function()
        if selected and not selected.holding and addon.RecordRecoveryPurchase(selected, tonumber(units:GetText()), paid:GetCopper()) then
            refresh()
        else
            note:SetText("Enter the number you bought and the total gold, silver and copper you paid.")
        end
    end)
    local sell = button(detail, 15, 399, 160, "Open Selling", function()
        if selected then openSelling(selected.output) end
    end)
    local market = button(detail, 486, 399, 166, "Chart", function()
        if selected then openChart(selected.output, selected) end
    end)
    draw = function(q)
        selected = q
        title:SetText(q and q.name or "Select an item")
        form:SetShown(q ~= nil and mode == 3 and not q.holding)
        sell:SetShown(q ~= nil and q.holding ~= nil)
        market:SetShown(q ~= nil)
        local points = {}
        if not q then
            facts:SetText("")
            note:SetText("")
        elseif q.holding then
            facts:SetText(string.format("%d held   •   Paid %s each   •   Recovery target %s   •   Latest ask %s", q.quantity,
                cash(q.purchase), cash(q.sale), q.ask and cash(q.ask) or "unavailable"))
            note:SetText(q.ready and "|cff80ed80Target reached. Check live listings before posting.|r"
                or "Holding. A scan within the last hour, after purchase, must clear your target and costs.")
            for _, p in ipairs(addon.RecentAsks(q.output, 14)) do
                points[#points+1] = {value=p.low, timestamp=p.timestamp, label="Lowest ask", axis=date("%m/%d",p.timestamp)}
            end
        elseif mode == 2 then
            facts:SetText(string.format("Buy %d units for %s   •   Next ask %s   •   Modeled profit %s", q.quantity,
                cash(q.result.investment), cash(q.evidence.nextAsk), cash(q.result.profit)))
            local b = q.band
            points[1] = {value=b.median, low=q.low, high=b.high, q1=b.q1, q3=b.q3, label="Current ask spread",
                detail=string.format("%d cheap units below the next ask",q.quantity)}
            note:SetText((q.evidence.soldUnits >= q.quantity and "Recorded sales cover this quantity." or "Resale price unproven.")
                .. string.format(" At the modeled relist price of %s, %d competing units remain within 10%% above it.", cash(q.sale), q.evidence.competingUnits))
        else
            points = q.points
            for _, p in ipairs(points) do p.axis=date("%m/%d",p.timestamp); p.label="Median ask" end
            facts:SetText(string.format("Earlier daily medians %s to %s across %d days   •   Recovery target %s",
                cash(q.rangeLow), cash(q.rangeHigh), #points-1, cash(q.sale)))
            note:SetText("The line follows the daily median ask. If you bought this item, record the actual quantity and cost below.")
            units:SetText(tostring(q.quantity))
            paid:SetCopper(q.result.investment)
        end
        if q and q.result then facts:SetText(facts:GetText() .. "\nBreak-even sold: " .. addon.FlipBreakEvenText(q)) end
        chart(points, cash, false, "No price observations to display.", true)
    end
    for i = 1, 9 do
        rows[i] = button(list, 12, 77+(i-1)*36, 384, "", function()
            draw(entries[offset+i])
            render()
        end)
        rows[i].chart = button(list, 402, 77+(i-1)*36, 68, "Chart", function()
            local q = entries[offset+i]
            if q then
                if selected ~= q then draw(q); render() end
                openChart(q.output, q)
            end
        end)
    end
    local prev = button(list, 12, 420, 90, "Previous", function() offset=offset-9; render() end)
    local nextPage = button(list, 110, 420, 90, "Next", function() offset=offset+9; render() end)
    local count = label(list, 216, 426, 245)
    render = function()
        for i, row in ipairs(rows) do
            local q = entries[offset+i]
            row:SetShown(q ~= nil)
            row.chart:SetShown(q ~= nil)
            if q then
                local prefix = q.holding and (q.ready and "|cff80ed80Target reached|r" or "Holding")
                    or mode == 3 and string.format("Down %.0f%%",100*q.drop)
                    or q.evidence.soldUnits >= q.quantity and "Sales recorded" or "Unproven"
                row:SetText(prefix .. "   " .. (q.outputName or q.name))
                row:SetEnabled(q ~= selected)
            end
        end
        prev:SetEnabled(offset > 0)
        nextPage:SetEnabled(offset+9 < #entries)
        count:SetText(#entries > 0 and string.format("%d–%d of %d",offset+1,math.min(offset+9,#entries),#entries) or "0 items")
    end
    refresh = function()
        generation = generation+1
        local request = generation
        local snapshot = addon.GetSnapshot()
        entries = mode == 3 and addon.RecoveryHoldings(snapshot) or {}
        offset = 0
        draw(entries[1])
        render()
        if not snapshot then status:SetText("Scan the Auction House to check current prices."); return end
        status:SetText("Reading the latest scan…")
        local settings = addon.Assumptions()
        local budget = addon.InvestmentBudget(settings)
        local sales = mode == 2 and addon.RecentBagSales()
        local days = mode == 3 and addon.TrendDays(snapshot.timestamp)
        local first = 1
        local function batch()
            if generation ~= request then return end
            local last = math.min(first+99,#snapshot.ids)
            for j = first,last do
                local id = snapshot.ids[j]
                if addon.HasComparableAuctionVariants(id) then
                    local item = snapshot.items[id]
                    local tiers = addon.PriceTiers(item)
                    local band = addon.AskSpread(tiers,item.units)
                    if band and band.median then
                        local q
                        if mode == 2 then
                            q = addon.DiscountCandidate(item,id,snapshot.timestamp,tiers,band,settings,budget,sales)
                        else
                            q = addon.DowntrendCandidate(item,id,snapshot.timestamp,tiers,band,days,settings,budget)
                        end
                        if q then entries[#entries+1] = q end
                    end
                end
            end
            first = last+1
            if first <= #snapshot.ids then C_Timer.After(0,batch); return end
            table.sort(entries,function(a,b)
                if (a.holding ~= nil) ~= (b.holding ~= nil) then return a.holding ~= nil end
                if a.holding then
                    if (a.ready == true) ~= (b.ready == true) then return a.ready == true end
                elseif mode == 2 then
                    local ap,bp = a.evidence.soldUnits >= a.quantity,b.evidence.soldUnits >= b.quantity
                    if ap ~= bp then return ap end
                    if a.result.profit ~= b.result.profit then return a.result.profit > b.result.profit end
                elseif a.drop ~= b.drop then return a.drop > b.drop end
                return a.name < b.name
            end)
            status:SetText(mode == 2 and "Deep undercuts • Sales-backed discounts appear first."
                or "My holdings appear first, followed by falling daily medians.")
            if #entries == 0 then status:SetText(mode == 2 and "No qualifying discount in this scan."
                or "No holdings or qualifying declines. Trends need scans on three separate days.") end
            draw(entries[1])
            render()
        end
        batch()
    end
    page.RefreshSnapshot = function()
        if mode == 1 then overview.RefreshSnapshot() else refresh() end
        if charts and charts:IsShown() then charts.RefreshSnapshot() end
    end
    page:SetScript("OnShow",function() if mode ~= 1 then refresh() end end)
    page:SetScript("OnHide",function()
        generation=generation+1
        if charts then charts:Hide() end
    end)
end
