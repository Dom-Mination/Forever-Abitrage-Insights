local _, addon = ...

local function plans()
    local db = addon.Database()
    db.tradePlans = db.tradePlans or {}
    return db.tradePlans
end

function addon.SaveTradePlan(quote, sale, scenario, inputs)
    if not sale or sale < 0 or sale > 100000000000 then return false end
    local entries = plans()
    local result = scenario or addon.Project(quote.purchase, sale, quote.quantity, quote.commission, quote.result.investment)
    table.insert(entries, 1, {
        name = quote.name, result = result, inputs = inputs, quantity = quote.quantity, sale = sale,
        timestamp = time(), snapshot = quote.timestamp, market = addon.MarketName(), itemID = quote.output,
        quote = quote.sourceQuote,
        character = UnitGUID("player"),
        route = quote.sourceQuote and (quote.sourceQuote.recovery and "recovery" or quote.sourceQuote.vendor and "vendor" or quote.sourceQuote.merchantResale and "merchant"
            or quote.sourceQuote.recipe and "craft" or "auction") or "manual",
    })
    return true
end

function addon.TradeBalance(trade)
    local sold, netSales, losses = 0, 0, 0
    for _, event in ipairs(trade.events) do
        if event.units then
            sold = sold + event.units
            netSales = netSales + event.copper
        else
            losses = losses + event.copper
        end
    end
    local allocated = math.floor(trade.cost * sold / trade.quantity)
    return trade.quantity - sold, trade.cost - allocated, netSales - allocated - losses, losses, netSales
end

function addon.RecordTradePurchase(entry, units, copper)
    if entry.trade or not units or units < 1 or units > 1000000 or units % 1 ~= 0
        or not copper or copper < 0 or copper % 1 ~= 0 then return false end
    entry.trade = { quantity = units, cost = copper, timestamp = time(), events = {} }
    return true
end

function addon.RecordRecoveryPurchase(quote, units, cost)
    local entry = {name=quote.name, itemID=quote.output, market=addon.MarketName(), character=UnitGUID("player"),
        route="recovery", sale=quote.sale, snapshot=quote.timestamp, timestamp=time(), quantity=units}
    if not cost or cost <= 0 or not addon.RecordTradePurchase(entry, units, cost) then return false end
    entry.result = addon.Project(cost/units, entry.sale, units, quote.commission, cost)
    table.insert(plans(), 1, entry)
    return true
end

function addon.RecoveryHoldings(snapshot)
    local rows = {}
    for _, entry in ipairs(plans()) do
        if (entry.route == "recovery" or entry.quote and entry.quote.recovery) and entry.trade
            and entry.market == addon.MarketName() and (not entry.character or entry.character == UnitGUID("player")) then
            local units, cost, realized = addon.TradeBalance(entry.trade)
            if units > 0 then
                local ask = snapshot and addon.LowestScannedAsk(snapshot, entry.itemID)
                local net = ask and addon.NetCopper(math.floor(ask)*units, addon.Assumptions().commission)
                local ready = net and ask >= entry.sale and net > cost and net-cost+realized > 0
                    and snapshot.timestamp >= entry.trade.timestamp and time()-snapshot.timestamp <= 3600
                rows[#rows+1] = {holding=entry, name=entry.name, output=entry.itemID, quantity=units,
                    sale=entry.sale, purchase=entry.trade.cost/entry.trade.quantity, ask=ask, ready=ready}
            end
        end
    end
    return rows
end

function addon.RecordTradeEvent(entry, units, copper)
    local trade = entry.trade
    if not trade or not copper or copper < 0 or copper % 1 ~= 0 then return false end
    local remaining = addon.TradeBalance(trade)
    if units and (units < 1 or units > remaining or units % 1 ~= 0) then return false end
    if not units and copper == 0 then return false end
    trade.events[#trade.events + 1] = { units = units, copper = copper, timestamp = time() }
    return true
end

function addon.JournalVendorPurchase(session, units, cost)
    local entry = session.journal
    if not entry or #entry.trade.events > 0 then
        entry = {name=session.name, itemID=session.id, market=addon.MarketName(), character=UnitGUID("player"),
            route="vendor", sale=session.vendor, timestamp=time()}
        if not addon.RecordTradePurchase(entry, units, cost) then return end
        table.insert(plans(), 1, entry)
        session.journal = entry
    else
        entry.trade.quantity = entry.trade.quantity + units
        entry.trade.cost = entry.trade.cost + cost
    end
    entry.quantity = entry.trade.quantity
    entry.result = addon.Project(entry.trade.cost / entry.quantity, entry.sale, entry.quantity, 0, entry.trade.cost)
end

function addon.LastTradeOutcome(id, vendor)
    if not id then return end
    local market = addon.MarketName()
    for _, entry in ipairs(plans()) do
        local trade = entry.trade
        if trade and entry.market == market and entry.itemID == id
            and (not entry.character or entry.character == UnitGUID("player"))
            and (entry.route == "vendor" or (entry.quote and entry.quote.vendor) or false) == vendor then
            local left, _, profit = addon.TradeBalance(trade)
            local sold = trade.quantity - left
            local elapsed
            if left == 0 then
                for _, event in ipairs(trade.events) do
                    if event.units then elapsed = math.max(0,event.timestamp-trade.timestamp) end
                end
            end
            local duration = elapsed and ("  •  closed in " .. math.max(1,math.ceil(elapsed/60)) .. " min") or ""
            return string.format("Last trade: %d/%d sold  •  Paid %s  •  %s realized%s", sold, trade.quantity, addon.FormatCopper(trade.cost), addon.FormatCopper(profit), duration) .. (entry.review and ("  •  "..entry.review) or "")
        end
    end
end

function addon.RealizedTimeline(entries, market)
    local events = {}
    for _, entry in ipairs(entries) do
        local trade = entry.trade
        if entry.market == market and trade then
            local sold, allocated = 0, 0
            for _, event in ipairs(trade.events) do
                local change = -event.copper
                if event.units then
                    sold = sold + event.units
                    local nextCost = math.floor(trade.cost * sold / trade.quantity)
                    change, allocated = event.copper - (nextCost - allocated), nextCost
                end
                events[#events + 1] = { timestamp = event.timestamp, change = change }
            end
        end
    end
    table.sort(events, function(a, b) return a.timestamp < b.timestamp end)
    local points, total = {}, 0
    for _, event in ipairs(events) do
        total = total + event.change
        local last = points[#points]
        if last and last.timestamp == event.timestamp then last.value = total
        else points[#points + 1] = { timestamp = event.timestamp, value = total } end
    end
    return points
end

function addon.BuildPortfolio(page, openScenario)
    local money = addon.FormatCopper
    local function label(parent, x, y, caption, font)
        local text = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlight")
        text:SetPoint("TOPLEFT", x, -y)
        text:SetText(caption)
        return text
    end
    local function button(parent, x, y, width, text, action)
        local control = addon.CreateActionButton(parent)
        control:SetPoint("TOPLEFT", x, -y)
        control:SetSize(width, 24)
        control:SetText(text)
        control:SetScript("OnClick", action)
        return control
    end

    local cards = {
        label(addon.AuctionPanel(page, 18, 18, 300, 64, "Realized profit"), 14, 39, "—"),
        label(addon.AuctionPanel(page, 340, 18, 300, 64, "Open inventory at cost"), 14, 39, "—"),
        label(addon.AuctionPanel(page, 662, 18, 300, 64, "Deposits lost"), 14, 39, "—"),
    }
    local columns = { 28, 290, 426, 546, 688, 827 }
    local headers = { "Trade / action", "Review", "Units left", "Paid total", "Realized", "Details" }
    local tableBody, tablePanel = addon.AuctionList(page, 95, 306, columns, 29, 6)
    local performance = addon.AuctionPanel(page, 18, 95, 944, 211, "Realized profit over time")
    local drawTimeline = addon.CreateChart(performance, 14, 37, 916, 161, 36)
    performance:Hide()
    for index, header in ipairs(headers) do label(tableBody, columns[index], 103, header, "GameFontNormal") end

    local entryPanel = addon.AuctionPanel(page, 18, 348, 944, 166, "Trade journal")
    local selection = label(entryPanel, 14, 40, "Select a plan to record a purchase or a sale.")
    selection:SetWidth(912)
    selection:SetWordWrap(false)
    selection:SetJustifyH("LEFT")
    local unitsLabel = label(entryPanel, 14, 72, "Units")
    local units = CreateFrame("EditBox", nil, entryPanel, "InputBoxTemplate")
    units:SetPoint("TOPLEFT", 69, -66)
    units:SetSize(65, 24)
    units:SetAutoFocus(false)
    units:SetNumeric(true)
    units:SetMaxLetters(7)
    units:SetScript("OnEscapePressed", units.ClearFocus)
    units:SetScript("OnEnterPressed", units.ClearFocus)
    local amountLabel = label(entryPanel, 155, 72, "Actual cost")
    local amount = addon.CreateMoneyInput(entryPanel, 296, 66)
    local notice = label(entryPanel, 14, 135, "", "GameFontHighlightSmall")
    local rows, offset, shown = {}, 0, {}
    local previous, following, filter, action, adjustment, delete, simulate, undo
    local selected, filterMode, lossMode = nil, "All", false
    local refresh

    local function loadSelection(entry)
        selected, lossMode = entry, false
        notice:SetText("")
        if entry and entry.trade then
            local remaining = addon.TradeBalance(entry.trade)
            units:SetText(tostring(remaining))
            amount:SetCopper(nil)
        else
            units:SetText(entry and tostring(entry.quantity) or "")
            local cost = entry and entry.result.investment
            amount:SetCopper(cost and cost <= 1000009999 and cost or nil)
        end
    end

    local function rate(entry, verdict)
        if not entry or not entry.trade then return end
        entry.review = entry.review ~= verdict and verdict or nil
        refresh()
    end

    local function acceptReceipt(entry)
        local receipt = entry and entry.vendorReceipt
        if receipt and entry.character == UnitGUID("player") and addon.RecordTradeEvent(entry, receipt.units, receipt.copper) then
            entry.vendorReceipt = nil
            loadSelection(entry)
            notice:SetText(string.format("Recorded %d vendored for %s.", receipt.units, money(receipt.copper)))
            refresh()
        end
    end

    refresh = function()
        local realized, capital, losses = 0, 0, 0
        shown = {}
        local selectionMatches = false
        local market = addon.MarketName()
        for _, entry in ipairs(plans()) do
            if entry.market == market then
                local trade = entry.trade
                local state = "Planned"
                if trade then
                    local remain, basis, pnl, deposits = addon.TradeBalance(trade)
                    realized, capital, losses = realized + pnl, capital + basis, losses + deposits
                    local reviewed = entry.review == "Success" or entry.review == "Failure"
                    state = remain > 0 and not reviewed and "Open" or "Closed"
                end
                if filterMode == "All" or state == filterMode or (filterMode == "Profitable" and trade and select(3, addon.TradeBalance(trade)) > 0) then
                    shown[#shown + 1] = entry
                    if entry == selected then selectionMatches = true end
                end
            end
        end
        if selected and not selectionMatches then loadSelection(nil) end
        cards[1]:SetText(money(realized))
        cards[1]:SetTextColor(1, realized < 0 and 0.45 or 1, realized < 0 and 0.4 or 1)
        cards[2]:SetText(money(capital))
        cards[3]:SetText(money(losses))
        offset = math.min(offset, math.max(0, math.floor((#shown - 1) / #rows) * #rows))
        for index, row in ipairs(rows) do
            local entry = shown[offset + index]
            row.entry = entry
            local values
            if entry then
                if entry.trade then
                    local remain, basis, pnl = addon.TradeBalance(entry.trade)
                    local verdict = entry.review or (remain > 0 and (remain < entry.trade.quantity and "Partial" or "Open")
                        or (pnl < 0 and "Loss" or pnl > 0 and "Win" or "Break-even"))
                    local icon = entry.review == "Success" and "|TInterface\\RaidFrame\\ReadyCheck-Ready:14|t "
                        or entry.review == "Failure" and "|TInterface\\RaidFrame\\ReadyCheck-NotReady:14|t " or ""
                    local route = ({recovery="Recovery",vendor="AH to vendor",merchant="Vendor to AH",craft="Craft",auction="AH flip",manual="Manual"})[entry.route]
                    values = {entry.name .. (route and " · "..route or ""), icon..verdict, remain, money(entry.trade.cost), money(pnl)}
                else
                    values = { entry.name, "Planned", entry.quantity, money(entry.result.investment),
                        money(entry.result.profit) .. " est." }
                end
            end
            row.art(entry and entry.itemID, nil, entry ~= nil)
            for column, cell in ipairs(row.cells) do cell:SetText(values and values[column] or "") end
            local canRate = entry ~= nil and entry.trade ~= nil
            row.pass:SetShown(canRate)
            row.fail:SetShown(canRate)
            local receipt = entry and entry.character == UnitGUID("player") and entry.vendorReceipt
            row.receipt:SetShown(not not receipt)
            row.cells[2]:SetShown(not receipt)
            if receipt then row.receipt:SetText(string.format("Log %d · %s", receipt.units, money(receipt.copper))) end
            row.review:SetShown(entry ~= nil)
        end
        local trade = selected and selected.trade
        local remaining = trade and addon.TradeBalance(trade)
        local event = trade and trade.events[#trade.events]
        local lastEntry = event and (event.units and string.format("  •  Last sale: %d for %s", event.units, money(event.copper))
            or ("  •  Last loss: " .. money(event.copper))) or ""
        selection:SetText(selected and (selected.name .. (trade and string.format("  •  Bought %d for %s", trade.quantity, money(trade.cost)) or "") .. lastEntry) or "Select a plan to record a purchase or a sale.")
        units:SetEnabled(selected ~= nil and not lossMode and (not remaining or remaining > 0))
        unitsLabel:SetText(lossMode and "" or "Units")
        amountLabel:SetText(not trade and "Actual cost" or lossMode and "Deposit lost" or "Net received")
        action:SetEnabled(selected ~= nil and (not trade or lossMode or remaining > 0))
        action:SetText(not trade and "Record purchase" or lossMode and "Record deposit loss" or "Record sale")
        adjustment:SetEnabled(trade ~= nil)
        adjustment:SetText(lossMode and "Back to sales" or "Lost deposit")
        delete:SetEnabled(selected ~= nil and trade == nil)
        simulate:SetEnabled(selected ~= nil)
        undo:SetEnabled(event ~= nil)
        previous:SetEnabled(offset > 0)
        following:SetEnabled(offset + #rows < #shown)
        filter:SetText("Show: " .. filterMode)
        if performance:IsShown() then
            local points = addon.RealizedTimeline(plans(), market)
            for _, point in ipairs(points) do
                point.label = date("%Y-%m-%d %H:%M", point.timestamp)
                point.axis = date("%m/%d %H:%M", point.timestamp)
                point.detail = "Cumulative profit from recorded sales and deposit losses."
            end
            drawTimeline(points, money, false, "Record a sale or deposit loss to start the chart.", true)
        end
    end

    for index = 1, 6 do
        local row = { cells = {} }
        local y = 130 + (index - 1) * 29
        for column = 1, 5 do row.cells[column] = label(tableBody, columns[column] + (column == 1 and 25 or 0), y, "") end
        row.art = addon.ItemArtwork(tableBody, 28, y - 3, 18)
        row.cells[1]:SetWidth(228)
        row.cells[1]:SetJustifyH("LEFT")
        row.cells[1]:SetWordWrap(false)
        row.pass = button(tableBody, 808, y - 5, 31, "|TInterface\\RaidFrame\\ReadyCheck-Ready:16|t", function() rate(row.entry,"Success") end)
        row.fail = button(tableBody, 842, y - 5, 31, "|TInterface\\RaidFrame\\ReadyCheck-NotReady:16|t", function() rate(row.entry,"Failure") end)
        row.receipt = button(tableBody, 287, y - 5, 132, "", function() acceptReceipt(row.entry) end)
        row.review = button(tableBody, 877, y - 5, 68, "Review", function()
            loadSelection(row.entry)
            refresh()
        end)
        rows[index] = row
    end

    previous = button(page, 28, 315, 96, "Previous", function()
        offset = offset - #rows
        refresh()
    end)
    following = button(page, 133, 315, 96, "Next", function()
        offset = offset + #rows
        refresh()
    end)
    local switch = { All = "Profitable", Profitable = "Planned", Planned = "Open", Open = "Closed", Closed = "All" }
    filter = button(page, 793, 315, 145, "Show: All", function()
        filterMode, offset = switch[filterMode], 0
        loadSelection(nil)
        refresh()
    end)
    button(page, 615, 315, 165, "Performance chart", function(self)
        local show = not performance:IsShown()
        performance:SetShown(show)
        tablePanel:SetShown(not show)
        self:SetText(show and "Trade list" or "Performance chart")
        refresh()
    end)
    action = button(entryPanel, 14, 102, 155, "Record purchase", function()
        if not selected then return end
        local quantity, copper = tonumber(units:GetText()), amount:GetCopper()
        local changed
        if not selected.trade then
            changed = addon.RecordTradePurchase(selected, quantity, copper)
        elseif lossMode then
            changed = addon.RecordTradeEvent(selected, nil, copper)
        elseif quantity then
            changed = addon.RecordTradeEvent(selected, quantity, copper)
        end
        if changed then
            if quantity and not lossMode then selected.vendorReceipt = nil end
            loadSelection(selected)
            notice:SetText("Recorded.")
        else
            notice:SetText("Check the amount and units. Sales cannot exceed the units remaining.")
        end
        refresh()
    end)
    adjustment = button(entryPanel, 183, 102, 126, "Lost deposit", function()
        lossMode = not lossMode
        amount:SetCopper(nil)
        refresh()
    end)
    simulate = button(entryPanel, 324, 102, 144, "Open in Calculator", function()
        if selected then openScenario(selected) end
    end)
    delete = button(entryPanel, 475, 102, 122, "Remove plan", function()
        if not selected or selected.trade then return end
        for index, entry in ipairs(plans()) do
            if entry == selected then
                table.remove(plans(), index)
                break
            end
        end
        loadSelection(nil)
        refresh()
    end)
    undo = button(entryPanel, 610, 102, 183, "Undo last journal entry", function()
        local trade = selected and selected.trade
        if not trade or #trade.events == 0 then return end
        table.remove(trade.events)
        loadSelection(selected)
        notice:SetText("Last sale or deposit loss removed.")
        refresh()
    end)
    local receiptButton
    receiptButton = button(entryPanel, 665, 65, 255, "Record merchant receipt", function()
        acceptReceipt(selected)
    end)
    local refreshRows = refresh
    refresh = function()
        refreshRows()
        local receipt = selected and selected.vendorReceipt
        receiptButton:SetShown(receipt ~= nil and selected.character == UnitGUID("player"))
        if receipt then receiptButton:SetText(string.format("Record %d vendored for %s",receipt.units,money(receipt.copper))) end
    end
    page:SetScript("OnShow", refresh)
end
