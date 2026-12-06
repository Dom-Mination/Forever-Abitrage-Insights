local _, addon = ...
local money = addon.FormatCopper

local function journal()
    local id = UnitGUID("player")
    if not id then return end
    local db = addon.Database()
    db.bagPlays = db.bagPlays or {}
    db.bagPlays[id] = db.bagPlays[id] or {}
    return db.bagPlays[id]
end

-- Index recent manually logged proceeds once per bag evaluation.
function addon.RecentBagSales()
    local byItem = {}
    local cutoff = time() - 72 * 3600
    for _, play in ipairs(journal() or {}) do
        for _, sale in ipairs(play.trade.events) do
            if sale.timestamp >= cutoff then
                local item = byItem[play.id] or {}
                item[#item + 1] = sale
                byItem[play.id] = item
            end
        end
    end
    return byItem
end

function addon.AcceptBagPlay(craft, timestamp, commission)
    local entries = journal()
    if not entries or not craft.recommended or (entries[1] and not entries[1].closed) then return end
    local play = { id = craft.id, name = craft.outputName or craft.name, recipe = craft.name,
        count = craft.count, quantity = craft.units, ask = craft.unitAsk, raw = craft.raw, spend = craft.spend,
        gain = craft.gain, evidence = craft.market.detail, snapshot = timestamp, commission = commission,
        needs = craft.needs, timestamp = time() }
    addon.RecordTradePurchase(play, craft.units, craft.spend)
    table.insert(entries, 1, play)
    entries[41] = nil
    return play
end

function addon.BagSaleThreshold(play)
    for units = 1, play.quantity do
        if addon.NetCopper(units * play.ask, play.commission) > play.raw + play.spend then return units end
    end
end

function addon.LogBagSale(play, units, net)
    if play.closed or not units or not net or net > 100000000000 then return false end
    if not addon.RecordTradeEvent(play, units, net) then return false end
    if addon.TradeBalance(play.trade) == 0 then play.closed = true end
    return true
end

function addon.BuildBagPlayPage(page, compare)
    local function label(parent, x, y, width, font)
        local line = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlight")
        line:SetPoint("TOPLEFT", x, -y)
        line:SetWidth(width)
        line:SetJustifyH("LEFT")
        return line
    end
    local function button(parent, x, y, width, title, fn)
        local b = addon.CreateActionButton(parent)
        b:SetSize(width, 25)
        b:SetPoint("TOPLEFT", x, -y)
        b:SetText(title)
        b:SetScript("OnClick", fn)
        return b
    end
    local card = addon.AuctionPanel(page, 18, 14, 944, 261, "Your bag play")
    local art = addon.ItemArtwork(card, 20, 45, 40)
    local headline = label(card, 74, 48, 842, "GameFontNormalLarge")
    local economics = label(card, 21, 98, 898)
    local evidence = label(card, 21, 135, 898)
    local downside = label(card, 21, 176, 898)
    local receipt = addon.AuctionPanel(page, 18, 285, 944, 224, "Sale receipt")
    local receiptTitle = label(receipt, 21, 44, 620, "GameFontNormalLarge")
    local balance = label(receipt, 21, 78, 902)
    local progress = CreateFrame("StatusBar", nil, receipt)
    progress:SetSize(900, 5)
    progress:SetPoint("TOPLEFT", 21, -101)
    progress:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
    progress:SetStatusBarColor(0.40, 0.74, 0.62)
    local track = progress:CreateTexture(nil, "BACKGROUND")
    track:SetAllPoints()
    track:SetColorTexture(0.18, 0.19, 0.17, 1)
    local feedback = label(receipt, 21, 186, 713, "GameFontHighlightSmall")
    local inputs = CreateFrame("Frame", nil, receipt)
    inputs:SetPoint("TOPLEFT", 21, -111)
    inputs:SetSize(900, 70)
    local function field(x, width, title)
        label(inputs, x, 0, width, "GameFontNormalSmall"):SetText(title)
        local box = CreateFrame("EditBox", nil, inputs, "InputBoxTemplate")
        box:SetSize(width - 12, 23)
        box:SetPoint("TOPLEFT", x + 5, -22)
        box:SetAutoFocus(false)
        box:SetNumeric(true)
        box:SetMaxLetters(10)
        box:SetScript("OnEscapePressed", box.ClearFocus)
        return box
    end
    local qty = field(0, 105, "Units sold")
    local gold = field(120, 115, "Net gold")
    local silver = field(250, 94, "Silver")
    local copper = field(356, 94, "Copper")
    local boxes = {qty, gold, silver, copper}
    local forecast, candidate, shown, snapshot, commission, needIndex
    local receiptIndex = 1
    local refresh
    local accept = button(card, 20, 219, 145, "Track this play", function()
        if candidate and addon.AcceptBagPlay(candidate, snapshot.timestamp, commission) then
            receiptIndex, needIndex = 1, 1
            refresh()
        end
    end)
    local find = button(card, 177, 219, 285, "", function()
        local need = forecast.needs[needIndex]
        local ok, msg
        if addon.OpenLiveBuy then
            ok, msg = addon.OpenLiveBuy(need and need.id or forecast.id, need and need.name or forecast.name, false, true)
        end
        if ok then addon.HideTools() else downside:SetText(msg or "Visit an auctioneer to open the live market.") end
    end)
    local nextNeed = button(card, 472, 219, 125, "Next reagent", function()
        needIndex = needIndex % #forecast.needs + 1
        refresh()
    end)
    button(card, 735, 219, 189, "Compare bag options", compare)
    local function clearFields()
        for _, box in ipairs(boxes) do box:SetText(""); box:ClearFocus() end
        feedback:SetText("")
    end
    local older = button(receipt, 729, 36, 92, "Older", function()
        receiptIndex = receiptIndex + 1
        clearFields()
        refresh()
    end)
    local newer = button(receipt, 830, 36, 92, "Newer", function()
        receiptIndex = receiptIndex - 1
        clearFields()
        refresh()
    end)
    button(inputs, 472, 20, 165, "Record net proceeds", function()
        local g,s,c = gold:GetText(), silver:GetText(), copper:GetText()
        local net = addon.JoinCopper(tonumber(g) or 0, tonumber(s) or 0, tonumber(c) or 0)
        if (g..s..c) == "" or not shown or not addon.LogBagSale(shown, tonumber(qty:GetText()), net) then
            feedback:SetText("Enter the units sold and the total amount received after fees for this sale.")
            return
        end
        clearFields()
        refresh()
    end)
    button(inputs, 713, 20, 186, "Finish tracking batch", function()
        if shown then shown.closed = true end
        clearFields()
        refresh()
    end)
    local undo = button(receipt, 749, 181, 173, "Undo last sale", function()
        if not shown or receiptIndex ~= 1 or #shown.trade.events == 0 then return end
        table.remove(shown.trade.events)
        shown.closed = false
        clearFields()
        refresh()
    end)
    refresh = function()
        local entries = journal() or {}
        receiptIndex = math.max(1, math.min(receiptIndex, #entries))
        shown = entries[receiptIndex]
        local active = entries[1] and not entries[1].closed and entries[1]
        snapshot = addon.GetSnapshot()
        candidate, forecast = nil, active
        local empty = "Visit the Auction House and run a full scan."
        if not active and snapshot then
            local a, inventory, recipes = addon.Assumptions(), addon.ReadBagAssets(), addon.KnownRecipes()
            commission = a.commission
            local _, crafts = addon.BagOpportunities(inventory, snapshot, recipes, a, addon.InvestmentBudget(a), addon.MerchantPrices())
            for _, craft in ipairs(crafts) do
                if craft.recommended then candidate = craft; break end
            end
            if candidate then
                forecast = { id = candidate.id, name = candidate.outputName or candidate.name, quantity = candidate.units,
                    count = candidate.count, recipe = candidate.name, needs = candidate.needs, ask = candidate.unitAsk,
                    gain = candidate.gain, spend = candidate.spend, raw = candidate.raw, evidence = candidate.market.detail,
                    commission = commission }
            elseif not next(inventory) then empty = "No available bag items to evaluate."
            elseif #recipes == 0 then empty = "Open your profession window to learn which recipes you can make."
            elseif time() - snapshot.timestamp > 86400 then empty = "Refresh your AH scan before committing materials."
            elseif crafts[1] and crafts[1].market.rank >= 2 then
                empty = string.format("%s adds %s over selling raw. Your minimum extra profit is %s.",
                    crafts[1].name, money(crafts[1].gain), money(a.minimumProfit or 0))
            elseif crafts[1] then empty = crafts[1].name .. " • " .. crafts[1].market.detail .. " Check again after another scan."
            else empty = "No priced recipe using your bag materials cleared the costs and budget. Compare bag options for sale values." end
        end
        art(forecast and forecast.id, nil, forecast ~= nil)
        accept:SetShown(candidate ~= nil)
        find:SetShown(forecast ~= nil)
        needIndex = forecast and math.min(needIndex or 1, math.max(1,#forecast.needs)) or 1
        nextNeed:SetShown(forecast ~= nil and #forecast.needs > 1)
        if forecast then
            local f = forecast
            headline:SetText(string.format("%s %d × %s", active and "Tracking" or "Make", f.quantity, f.name))
            economics:SetText(string.format("%d × %s  •  Spend %s on reagents. Selling all %d at %s each beats selling the materials by %s.",
                f.count, f.recipe, money(f.spend), f.quantity, money(f.ask), money(f.gain)))
            evidence:SetText(f.evidence)
            local need = f.needs[needIndex]
            downside:SetText(string.format("Sell %d of %d at the forecast price to beat the raw sale. %s",
                addon.BagSaleThreshold(f), f.quantity, need and ("Buy "..need.purchased.." × "..need.name.." for "..money(need.cost)
                .. (need.merchant and (" at "..need.merchant) or " on the AH")..".") or "The plan requires no reagent purchases."))
            find:SetText(need and (need.merchant and "Vendor reagent" or ("Find "..need.name)) or "Check output listings")
            find:SetEnabled(not (need and need.merchant))
        else
            headline:SetText(snapshot and "Hold your materials for now" or "Scan to price your first play")
            economics:SetText(empty)
            evidence:SetText("")
            downside:SetText("")
        end
        older:SetShown(#entries > 1)
        newer:SetShown(#entries > 1)
        older:SetEnabled(receiptIndex < #entries)
        newer:SetEnabled(receiptIndex > 1)
        inputs:SetShown(shown ~= nil and not shown.closed)
        undo:SetShown(shown ~= nil and receiptIndex == 1 and #shown.trade.events > 0)
        progress:SetShown(shown ~= nil)
        if shown then
            local remaining, _, realized = addon.TradeBalance(shown.trade)
            progress:SetMinMaxValues(0, shown.quantity)
            progress:SetValue(shown.quantity - remaining)
            local proceeds = realized + math.floor(shown.spend * (shown.quantity - remaining) / shown.quantity)
            receiptTitle:SetText(shown.name .. "  •  " .. date("%b %d %H:%M", shown.timestamp))
            balance:SetText(string.format("%d/%d sold  •  %s collected  •  %s versus selling raw after forecast costs  •  %d unrecorded",
                shown.quantity - remaining, shown.quantity, money(proceeds), money(proceeds - shown.spend - shown.raw), remaining))
            if shown.closed then feedback:SetText("Finished  •  Original full-batch advantage: "..money(shown.gain))
            elseif (feedback:GetText() or "") == "" then feedback:SetText("Use the net amount received for these units. The comparison keeps your original costs fixed.") end
        else
            receiptTitle:SetText("Your first receipt starts here")
            balance:SetText("Track a play to keep its forecast. When an auction sells, enter the units and proceeds here.")
        end
    end
    page:SetScript("OnShow", refresh)
    page:RegisterEvent("BAG_UPDATE_DELAYED")
    page:SetScript("OnEvent", function() if page:IsVisible() then refresh() end end)
    addon.RefreshBagPlay = function() if page:IsVisible() then refresh() end end
end
