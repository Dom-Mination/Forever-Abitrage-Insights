local _, addon = ...

local function text(parent, font, x, y, value)
    local line = parent:CreateFontString(nil, "OVERLAY", font)
    line:SetPoint("TOPLEFT", x, -y)
    line:SetText(value or "")
    return line
end

local function button(parent, x, y, caption, action)
    local control = addon.CreateActionButton(parent)
    control:SetPoint("TOPLEFT", x, -y)
    control:SetSize(134, 24)
    control:SetText(caption)
    local label = control:GetFontString()
    if label then
        label:ClearAllPoints()
        label:SetPoint("LEFT", control, "LEFT", 8, 0)
        label:SetPoint("RIGHT", control, "RIGHT", -8, 0)
        label:SetWordWrap(false)
        label:SetJustifyH("CENTER")
    end
    control:SetScript("OnClick", action)
    return control
end

function addon.BuildScanPage(page, showMarket)
    local controls = addon.AuctionPanel(page, 18, 27, 250, 477, "Full market scan")
    local scan = button(controls, 13, 45, "Scan Auction House", addon.StartScan)
    scan:SetSize(220, 24)
    local status = text(controls, "GameFontHighlight", 13, 83)
    status:SetWidth(222)
    status:SetJustifyH("LEFT")

    local stop = button(controls, 13, 141, "Stop scan", addon.CancelScan)
    stop:SetSize(220, 24)
    local browse = button(controls, 13, 184, "Browse cached market", showMarket)
    browse:SetSize(220, 24)
    button(controls, 13, 219, "My bag play", addon.ShowBagPlay):SetSize(220, 24)
    text(controls, "GameFontNormal", 13, 262, "Recent scans")
    local history = text(controls, "GameFontHighlightSmall", 13, 288)
    history:SetJustifyH("LEFT")
    history:SetSpacing(7)

    local coverage = addon.AuctionMetric(page, 278, 27, 216, "Distinct items")
    local listings = addon.AuctionMetric(page, 504, 27, 216, "Usable buyouts")
    local freshness = addon.AuctionMetric(page, 730, 27, 232, "Snapshot age")
    local right = addon.AuctionPanel(page, 278, 102, 684, 75, "Market source")
    local summary = text(right, "GameFontHighlightSmall", 14, 45)
    summary:SetWidth(653)
    summary:SetJustifyH("LEFT")

    local logPanel = addon.AuctionPanel(page, 278, 187, 684, 317, "Scan activity")
    local activity = text(logPanel, "GameFontHighlight", 14, 77)
    activity:SetWidth(653)
    activity:SetJustifyH("LEFT")
    activity:SetSpacing(8)

    local progress = CreateFrame("StatusBar", nil, logPanel)
    progress:SetPoint("TOPLEFT", 14, -47)
    progress:SetSize(654, 12)
    progress:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
    progress:SetMinMaxValues(0, 1)
    progress:SetStatusBarColor(0.72, 0.53, 0.20)
    local track = progress:CreateTexture(nil, "BACKGROUND")
    track:SetAllPoints()
    track:SetColorTexture(0.16, 0.16, 0.16, 1)
    progress:Hide()

    local deals
    local refreshDeals
    deals, refreshDeals = addon.BuildDealBoard(page, function()
        deals:Hide()
        logPanel:Show()
    end)
    local showDeals = button(logPanel, 482, 34, "View deals", function()
        logPanel:Hide()
        deals:Show()
    end)
    scan:SetScript("OnClick", function()
        deals:Hide()
        logPanel:Show()
        addon.StartScan()
    end)
    deals:Hide()
    local elapsed = 0
    local function refresh()
        local message, ready, fraction = addon.ScanStatus()
        scan:SetEnabled(ready)
        stop:SetEnabled(addon.ScanInProgress())
        status:SetText(message)
        progress:SetShown(fraction ~= nil)
        if fraction then progress:SetValue(fraction) end
        local log = addon.ScanActivity(8)
        activity:SetText(log ~= "" and log or "No scan started this session.")
        local snapshot = addon.GetSnapshot()
        browse:SetEnabled(snapshot ~= nil)
        showDeals:SetEnabled(snapshot ~= nil)
        local entries, lines = addon.ScanHistory(), {}
        for index = #entries, math.max(1, #entries - 4), -1 do
            local entry = entries[index]
            lines[#lines + 1] = string.format("%s   %d listings", date("%m/%d %H:%M", entry.timestamp), entry.listings)
        end
        history:SetText(#lines > 0 and table.concat(lines, "\n") or "No completed scans")
        if not snapshot then
            coverage:SetText("—")
            listings:SetText("—")
            freshness:SetText("No scan yet")
            summary:SetText("The next completed scan will populate the market pages.")
            return
        end
        local minutes = math.floor(math.max(0, time() - snapshot.timestamp) / 60)
        local age = minutes >= 60 and string.format("%dh %02dm old", math.floor(minutes / 60), minutes % 60)
            or string.format("%dm old", minutes)
        coverage:SetText(tostring(#snapshot.ids))
        listings:SetText(tostring(snapshot.accepted))
        freshness:SetText(age)
        summary:SetText(string.format("%s  •  %s  •  %d skipped records  •  Buyout listings",
            addon.MarketName(), date("%Y-%m-%d %H:%M", snapshot.timestamp), snapshot.received - snapshot.accepted))
    end
    page.RefreshSnapshot = function()
        refresh()
        if deals:IsShown() then refreshDeals() end
    end
    page:SetScript("OnShow", function()
        if addon.GetSnapshot() then
            logPanel:Hide()
            deals:Show()
        else
            deals:Hide()
            logPanel:Show()
        end
        refresh()
    end)
    page:SetScript("OnUpdate", function(_, delta)
        elapsed = elapsed + delta
        if elapsed >= 0.25 then
            elapsed = 0
            refresh()
        end
    end)
end

local function historyPanel(page)
    local panel = addon.AuctionPanel(page, 252, 131, 930, 325, "Market charts")
    local canvas = CreateFrame("Frame", nil, panel)
    canvas:SetAllPoints()
    local plot = addon.CreateChart(canvas, 15, 69, 899, 196, 38)
    local overview = CreateFrame("Frame", nil, panel)
    overview:SetAllPoints()
    text(overview, "GameFontNormal", 20, 72, "Asking price spread")
    text(overview, "GameFontNormal", 482, 72, "Lowest ask per unit")
    local spreadPlot = addon.CreateChart(overview, 14, 94, 448, 180, 38)
    local pricePlot = addon.CreateChart(overview, 476, 94, 440, 180, 38)
    local note = text(panel, "GameFontHighlightSmall", 18, 289)
    local title = text(panel, "GameFontNormal", 18, 47)
    local selected, selectedTiers
    local mode, range = 1, 2
    local modes, ranges = { "Overview", "Supply", "Depth", "Liquidity" }, { 1, 7, 30 }
    local liquidity = CreateFrame("Frame", nil, panel)
    liquidity:SetAllPoints()
    text(liquidity, "GameFontNormal", 18, 88, "Resale price / unit")
    local target = addon.CreateMoneyInput(liquidity, 152, 82)
    local result = text(liquidity, "GameFontNormalLarge", 18, 132)
    local observations = text(liquidity, "GameFontHighlight", 18, 165)
    local competition = text(liquidity, "GameFontHighlight", 18, 195)
    local margin = text(liquidity, "GameFontHighlight", 18, 225)
    local markers = {}
    local rangeButton, draw
    local record = button(liquidity, 493, 82, "Log 1 sold", function()
        addon.RecordLiquiditySale(selected)
        draw()
    end)
    local undo = button(liquidity, 635, 82, "Undo sale", function()
        addon.RecordLiquiditySale(selected, true)
        draw()
    end)
    button(liquidity, 350, 82, "Track price", function()
        local price = target:GetCopper()
        if not price or price < 1 then result:SetText("Enter a positive resale price."); return end
        if not addon.TrackLiquidity(selected, price) then result:SetText("Watchlist is full."); return end
        draw()
    end)
    draw = function()
        for i, marker in ipairs(markers) do marker:SetShown(i == mode) end
        overview:SetShown(mode == 1)
        canvas:SetShown(mode == 2 or mode == 3)
        liquidity:SetShown(mode == 4)
        rangeButton:SetEnabled(mode ~= 3)
        rangeButton:SetText(range == 1 and "24 hours" or ranges[range] .. " days")
        if mode == 1 then
            title:SetText("Prices per scan")
            local spreads, lows = {}, {}
            local history = selected and addon.RecentAsks(selected, ranges[range]) or {}
            local snap = addon.GetSnapshot()
            for _, h in ipairs(history) do
                local stamp = date("%m/%d %H:%M", h.timestamp)
                lows[#lows+1] = {value=h.low, timestamp=h.timestamp, label=stamp, axis=stamp,
                    detail="Cheapest listed unit in this scan."}
                local band = h.spread
                if not band and snap and snap.timestamp == h.timestamp and snap.items[selected] then
                    band = addon.AskSpread(selectedTiers, snap.items[selected].units)
                end
                if band then
                    spreads[#spreads+1] = {value=band.median, low=h.low, high=band.high, q1=band.q1, q3=band.q3,
                        timestamp=h.timestamp, axis=stamp, label=stamp,
                        detail=string.format("Low %s   High %s. Middle half: %s to %s.", addon.FormatCopper(h.low),
                            addon.FormatCopper(band.high), addon.FormatCopper(band.q1), addon.FormatCopper(band.q3))}
                end
            end
            spreadPlot(spreads, addon.FormatCopper, false, "No spread recorded in this range.", true)
            pricePlot(lows, addon.FormatCopper, false, "No scanned asks in this range.", true)
            if #lows == 1 then title:SetText("One scan · scan again for a trend") end
            note:SetText("Wick: lowest to highest ask   •   Blue body: middle half of listed units   •   Gold mark: median")
            return
        end
        if not selected then
            title:SetText("Select an item")
            note:SetText("")
            liquidity:Hide()
            plot({}, addon.FormatCopper, false, "Select an item to inspect.")
            return
        end
        if mode == 4 then
            title:SetText("Movement at your resale price")
            local watch = addon.LiquidityWatch(selected)
            local ask = watch and watch.price
            local cutoff = time() - ranges[range]*86400
            local sold = 0
            for _, sale in ipairs(watch and watch.sales or {}) do
                if sale.price == ask and sale.time >= cutoff then sold = sold + 1 end
            end
            record:SetEnabled(watch ~= nil)
            record:SetText(ask and ("Sold 1 at " .. addon.FormatCopper(ask)) or "Log 1 sold")
            undo:SetEnabled(sold > 0)
            target:SetCopper(ask or (selectedTiers[1] and math.ceil(selectedTiers[1].buyout / selectedTiers[1].size)))
            observations:SetText("")
            competition:SetText("")
            margin:SetText("")
            note:SetText("A drop can be a purchase, cancellation or expiry. New listings can hide sales between scans.")
            if not watch then result:SetText("Choose a price to start tracking on each full scan."); return end
            local seen, intervals, drops, units, last = addon.LiquidityResult(watch, cutoff)
            result:SetText(sold > 0 and string.format("You logged %d sold at %s", sold, addon.FormatCopper(ask)) or drops >= 2 and "Repeated supply drops" or drops == 1 and "One supply drop"
                or intervals > 0 and "No observed drop yet" or "Gathering evidence")
            observations:SetText(string.format("At %s: supply fell by %d units across %d of %d intervals starting with stock.  •  %d scans",
                addon.FormatCopper(ask), units, drops, intervals, seen))
            if last then competition:SetText(string.format("Last scan %s: %d units cheaper  •  %d at your price",
                date("%m/%d %H:%M", last.time), last.below, last.at)) end
            local merchant = addon.MerchantPrices()[selected]
            if merchant then
                local gain = addon.NetCopper(ask * merchant.size, addon.Assumptions().commission) - merchant.copper
                margin:SetText(string.format("Buy %d for %s at %s. If all sell: %s profit after AH cut, before lost deposits.",
                    merchant.size, addon.FormatCopper(merchant.copper), merchant.merchant, addon.FormatCopper(gain)))
            end
            return
        end
        local points = {}
        if mode == 3 then
            local cumulative = 0
            local stride = math.max(1, math.ceil(#selectedTiers / 35))
            for index, tier in ipairs(selectedTiers) do
                cumulative = cumulative + tier.size * tier.listings
                if index == 1 or index == #selectedTiers or index % stride == 0 then
                    local unitPrice = addon.FormatCopper(tier.buyout / tier.size)
                    points[#points + 1] = { value = cumulative, timestamp = tier.buyout / tier.size, label = "Through " .. unitPrice .. " / unit",
                        axis = unitPrice, detail = "Cumulative units available from the snapshot." }
                end
            end
            title:SetText("Cumulative buyout depth by asking tier")
            note:SetText("The curve shows units you could buy at or below each tier. It measures supply.")
        else
            local earlier = addon.RecentAsks(selected, ranges[range])
            for _, point in ipairs(earlier) do
                local value = point.units
                if value then
                    points[#points + 1] = { value = value, timestamp = point.timestamp,
                        axis = date("%m/%d %H:%M", point.timestamp), label = date("%m/%d %H:%M", point.timestamp),
                        detail = "Units listed in this scan." }
                end
            end
            title:SetText("Observed buyout supply")
            if #points < 2 then
                note:SetText("Two scans containing this item are needed to compare observations.")
            else
                local first, last = points[1].value, points[#points].value
                local change = first > 0 and string.format("%+.1f%% from first scan", (last / first - 1) * 100)
                    or "Change unavailable"
                note:SetText(string.format("%d observations  •  %s  •  Sales volume is unknown.", #points, change))
            end
        end
        plot(points, function(value) return string.format("%d units", math.floor(value + 0.5)) end,
            mode == 2, "No observations available in this range.", true)
    end
    for index, caption in ipairs(modes) do
        local control = button(panel, 345 + (index - 1) * 99, 35, caption, function()
            mode = index
            draw()
        end)
        control:SetSize(93, 24)
        local marker = control:CreateTexture(nil, "OVERLAY")
        marker:SetSize(69, 2)
        marker:SetPoint("BOTTOM", 0, 1)
        marker:SetColorTexture(1, 0.76, 0.32, 1)
        markers[index] = marker
    end
    rangeButton = button(panel, 768, 35, "24 hours", function()
        range = range % #ranges + 1
        draw()
    end)
    panel:Hide()
    liquidity:Hide()
    return panel, function(itemID, tiers)
        selected, selectedTiers = itemID, tiers
        draw()
    end
end

function addon.BuildMarketExplorer(page, showScan, onItemSelected)
    local rail = addon.AuctionPanel(page, 18, 18, 220, 500, "Find an item")
    local search = CreateFrame("EditBox", nil, rail, "InputBoxTemplate")
    search:SetPoint("TOPLEFT", 16, -45)
    search:SetSize(187, 25)
    search:SetAutoFocus(false)
    search:SetMaxLetters(120)
    search:SetScript("OnEscapePressed", search.ClearFocus)
    text(rail, "GameFontDisableSmall", 17, 32, "Item name or ID")
    local identity = text(page, "GameFontNormalLarge", 295, 24)
    identity:SetWidth(510)
    identity:SetJustifyH("LEFT")
    identity:SetWordWrap(false)
    local art = addon.ItemArtwork(page, 254, 20, 30)
    local lowLabel = addon.AuctionMetric(page, 252, 60, 266, "Lowest ask / unit")
    local medianLabel = addon.AuctionMetric(page, 529, 60, 266, "Median ask / unit")
    local supply = addon.AuctionMetric(page, 806, 60, 376, "Listed supply")
    local chart, draw = historyPanel(page)
    chart:Show()
    local note = text(page, "GameFontHighlightSmall", 254, 471)
    note:SetWidth(550)
    note:SetJustifyH("LEFT")
    local selected, offset, watchOnly, category = nil, 0, false, "All"
    local matches, rows, names, categories = {}, {}, {}, {}
    local indexed, sorted, snapshot
    local back, nextPage, watchButton, liveButton, linkButton, listButton
    local count = text(rail, "GameFontHighlightSmall", 17, 462)
    local function name(id)
        if not names[id] then
            local item = snapshot and snapshot.items[id]
            names[id] = addon.ResolveMarketItemName(id, item and item.name) or ("Item #"..id)
        end
        return names[id]
    end
    local function renderRows()
        for i,row in ipairs(rows) do
            local id = matches[offset+i]
            row.id = id
            row:SetShown(id ~= nil)
            if id then
                row:SetText(name(id))
                row.art(id, snapshot and snapshot.items[id] and snapshot.items[id].icon, true)
                row.selection:SetShown(id == selected)
            end
        end
        back:SetEnabled(offset > 0)
        nextPage:SetEnabled(offset+#rows < #matches)
        count:SetText(#matches > 0 and string.format("%d–%d of %d",offset+1,math.min(offset+#rows,#matches),#matches) or "No matches")
    end
    local function selectItem(id)
        if onItemSelected then onItemSelected(id) end
        selected = id
        local item = snapshot and id and snapshot.items[id]
        local tiers = item and addon.PriceTiers(item) or {}
        local band = item and addon.AskSpread(tiers,item.units)
        identity:SetText(id and name(id) or snapshot and "No matching items" or "Scan the Auction House first")
        art(id, item and item.icon, id ~= nil)
        lowLabel:SetText(tiers[1] and addon.FormatCopper(tiers[1].buyout / tiers[1].size) or "—")
        medianLabel:SetText(band and addon.FormatCopper(band.median) or "—")
        supply:SetText(item and string.format("%d units  •  %d listings",item.units,item.listings) or "—")
        note:SetText(id and (not addon.HasComparableAuctionVariants(id) and "Equipment prices combine variants of this item."
            or item and date("Buyout listings observed %m/%d at %H:%M", snapshot.timestamp)
            or "No listings in the latest scan.") or "Search your scanned items or open Scan status.")
        watchButton:SetText(id and addon.IsWatched(id) and "Unwatch item" or "Watch item")
        for _,control in ipairs({watchButton,liveButton,linkButton}) do control:SetEnabled(id ~= nil) end
        draw(selected, tiers)
        renderRows()
    end
    local function refresh(preferred)
        snapshot = addon.GetSnapshot()
        if snapshot ~= indexed or not sorted then
            indexed, sorted, names, categories = snapshot, {}, {}, {}
            for i,id in ipairs(snapshot and snapshot.ids or {}) do sorted[i]=id end
            table.sort(sorted,function(a,b)
                if name(a)==name(b) then return a<b end
                return name(a)<name(b)
            end)
        end
        local term = string.lower(strtrim(search:GetText()))
        local ids = sorted
        if watchOnly then
            ids = {}
            for id in pairs(addon.WatchedItems()) do ids[#ids+1]=id end
            table.sort(ids,function(a,b) return name(a)<name(b) end)
        end
        matches = {}
        local pos
        for _,id in ipairs(ids) do
            if category ~= "All" and not categories[id] then categories[id]=addon.MarketCategory(id) end
            if (category=="All" or categories[id]==category) and (term=="" or tostring(id)==term
                or string.find(string.lower(name(id)),term,1,true)) then
                matches[#matches+1]=id
                if id==(preferred or selected) then pos=#matches end
            end
        end
        offset=pos and math.floor((pos-1)/#rows)*#rows or 0
        selectItem(pos and matches[pos] or matches[1])
    end
    local categoryButton = button(rail, 10, 82, "Market: All", function(self)
        category=addon.NextMarketCategory(category)
        self:SetText("Market: "..category)
        refresh()
    end)
    categoryButton:SetWidth(200)
    listButton=button(rail,10,111,"Watchlist",function(self)
        watchOnly=not watchOnly
        self:SetText(watchOnly and "Show all items" or "Watchlist")
        refresh()
    end)
    listButton:SetWidth(200)
    for i=1,10 do
        local row = button(rail,10,145+(i-1)*27,"",function(self) selectItem(self.id) end)
        row:SetSize(200,25)
        row.art=addon.ItemArtwork(row,6,4,16)
        local label=row:GetFontString()
        if label then
            label:ClearAllPoints()
            label:SetPoint("LEFT",29,0)
            label:SetPoint("RIGHT",-6,0)
            label:SetJustifyH("LEFT")
        end
        row.selection=row:CreateTexture(nil,"OVERLAY")
        row.selection:SetPoint("LEFT",0,0)
        row.selection:SetSize(3,21)
        row.selection:SetColorTexture(1,0.76,0.32,1)
        row:SetScript("OnEnter",function(self)
            if not self.id then return end
            local item=snapshot and snapshot.items[self.id]
            GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
            GameTooltip:SetHyperlink(item and item.link or ("item:"..self.id))
            GameTooltip:Show()
        end)
        row:SetScript("OnLeave",function() GameTooltip:Hide() end)
        rows[i]=row
    end
    back=button(rail,10,426,"Previous",function() offset=offset-#rows;renderRows() end)
    nextPage=button(rail,113,426,"Next",function() offset=offset+#rows;renderRows() end)
    back:SetWidth(97)
    nextPage:SetWidth(97)
    rail:EnableMouseWheel(true)
    rail:SetScript("OnMouseWheel",function(_,delta)
        if delta>0 and back:IsEnabled() then back:Click() elseif delta<0 and nextPage:IsEnabled() then nextPage:Click() end
    end)
    watchButton=button(page,899,19,"Watch item",function()
        if selected then addon.ToggleWatch(selected); refresh() end
    end)
    button(page,1046,19,"Scan status",showScan)
    linkButton=button(page,899,473,"Item link",function()
        if selected then addon.ShowMarketItemLink({id=selected,name=name(selected)}) end
    end)
    liveButton=button(page,1046,473,"Live search",function()
        if selected then
            local ok,reason=addon.OpenLiveBuy(selected,name(selected))
            if not ok then note:SetText(reason) end
        end
    end)
    search:SetScript("OnTextChanged",function() refresh() end)
    search:SetScript("OnEnterPressed",search.ClearFocus)
    page:SetScript("OnShow",function() refresh() end)
    page.RefreshSnapshot=function() refresh() end
    refresh()
    return function(id)
        watchOnly,category=false,"All"
        listButton:SetText("Watchlist")
        categoryButton:SetText("Market: All")
        search:SetText("")
        if id and snapshot and not snapshot.items[id] and addon.IsWatched(id) then
            watchOnly=true
            listButton:SetText("Show all items")
        end
        refresh(id)
    end
end
