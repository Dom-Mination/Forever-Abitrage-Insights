local addonName, addon = ...

-- WoW owns the live search, buyout button, price-change dialog and purchase.
-- The singles queue opens native reviews. Only the player accepts the buyout.
function addon.BuildVendorBuyer(page)
    local auction = AuctionHouseFrame
    local panel = addon.AuctionPanel(auction, 150, 0, 650, 44, "Vendor flip")
    panel:SetFrameStrata("HIGH")
    local status = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    status:SetPoint("BOTTOMLEFT", 12, 4)
    local prepare = addon.CreateActionButton(panel)
    prepare:SetPoint("RIGHT", -69, 0)
    prepare:SetSize(97, 23)
    prepare:SetText("Select next")
    local singles = addon.CreateActionButton(panel)
    singles:SetPoint("RIGHT", prepare, "LEFT", -5, 0)
    singles:SetSize(104, 23)
    singles:SetText("Review singles")
    singles:Hide()
    status:SetWidth(365)
    status:SetJustifyH("LEFT")
    status:SetWordWrap(false)
    local close = addon.CreateActionButton(panel)
    close:SetPoint("RIGHT", -6, 0)
    close:SetSize(60, 23)
    close:SetText("Close")
    local session
    local api = C_AuctionHouse
    local money = addon.FormatCopper
    local function message(text)
        status:SetText(text)
    end
    local function quantityOf(s, row)
        -- WoW groups equal-price copies in one row. For a non-stackable
        -- item the buyout and auction ID refer to one copy in that group.
        if s.nonStackable then return 1 end
        return row.quantity
    end
    local reviewSingle
    local function selectNext()
        local s = session
        if not s then return end
        s.selected, s.emptyReason = nil, nil
        local itemFrame, commodity = auction.ItemBuyFrame, auction.CommoditiesBuyFrame
        local budget = math.min(GetMoney(), s.budget - s.spent)
        local remaining = s.limit - s.units
        if remaining <= 0 or budget <= 0 then
            prepare:SetEnabled(false)
            s.singles = false
            message("Trading limit reached.")
            return
        end
        if itemFrame and itemFrame:IsVisible() and itemFrame.itemKey and itemFrame.itemKey.itemID == s.id then
            local key = itemFrame.itemKey
            local count = api.GetNumItemSearchResults(key)
            if count == 0 and s.resultKey and s.resultKey.itemID == key.itemID then
                key = s.resultKey
                count = api.GetNumItemSearchResults(key)
            end
            if count == 0 and s.singles then
                message("Waiting for live listings for " .. s.name .. ".")
                return
            end
            local observed
            local best, hasSingle, cheapest, owned, priced = nil, false, nil, 0, 0
            for i = 1, count do
                local r = api.GetItemSearchResultInfo(key, i)
                local units = r and quantityOf(s, r)
                if r and r.auctionID and not s.used[r.auctionID] and units == 1 then
                    if r.containsOwnerItem or r.containsAccountItem then
                        owned = owned+1
                    elseif r.buyoutAmount and r.buyoutAmount > 0 then
                        priced = priced+1
                        cheapest = math.min(cheapest or r.buyoutAmount, r.buyoutAmount)
                    end
                end
                if s.observe and r and r.auctionID and not s.used[r.auctionID] and not r.containsOwnerItem
                    and not r.containsAccountItem and units and units > 0 and r.buyoutAmount and r.buyoutAmount > 0 then
                    observed = math.min(observed or math.huge, r.buyoutAmount / units)
                end
                if r and r.auctionID and not s.used[r.auctionID] and not r.containsOwnerItem and not r.containsAccountItem
                    and units and units > 0 and units <= remaining and r.buyoutAmount
                    and r.buyoutAmount > 0 and r.buyoutAmount <= budget and r.buyoutAmount < units*s.vendor
                    then
                    if units == 1 then hasSingle = true end
                    if (not s.singles or units == 1)
                        and (not best or r.buyoutAmount*quantityOf(s, best) < best.buyoutAmount*units) then best = r end
                end
            end
            if observed then s.observe(observed) end
            if s.singles and s.lastGroup then
                local previous = s.lastGroup
                local stale = false
                for i = 1, count do
                    local row = api.GetItemSearchResultInfo(key, i)
                    if row and row.auctionID == previous.auctionID then stale = true; break end
                end
                if stale and (not best or best.buyoutAmount > previous.buyoutAmount) then
                    message("Waiting for WoW to update the purchased price row.")
                    if not previous.refreshRequested and api.RefreshItemSearchResults
                        and (not api.IsThrottledMessageSystemReady or api.IsThrottledMessageSystemReady()) then
                        previous.refreshRequested = true
                        api.RefreshItemSearchResults(key)
                    end
                    return
                end
                s.lastGroup = nil
            end
            singles:SetEnabled(hasSingle == true and auction.StartItemBuyout ~= nil)
            if not best and s.singles and api.HasFullItemSearchResults and api.RequestMoreItemSearchResults
                and not api.HasFullItemSearchResults(key) then
                if not s.waitingPage then
                    local request = {}
                    s.waitingPage = request
                    message("Loading more single auctions…")
                    local full = api.RequestMoreItemSearchResults(key)
                    if full then s.waitingPage = nil
                    else
                        C_Timer.After(5, function()
                            if session == s and s.waitingPage == request then
                                s.waitingPage, s.singles = nil, false
                                singles:SetEnabled(true)
                                message("More results haven't arrived. Use Review singles to retry.")
                            end
                        end)
                    end
                end
                if s.waitingPage then return end
            end
            if best then
                if itemFrame.ItemList and itemFrame.ItemList.SetSelectedEntryByCondition then
                    itemFrame.ItemList:SetSelectedEntryByCondition(function(row) return row.auctionID == best.auctionID end, true)
                end
                best = {auctionID=best.auctionID, buyoutAmount=best.buyoutAmount, quantity=quantityOf(s,best),
                    grouped=s.nonStackable and (best.quantity or 0) > 1}
                s.selected = best
                message(string.format("%d for %s. Use WoW’s Buyout. Vendor margin %s.", best.quantity,
                    money(best.buyoutAmount), money(best.quantity*s.vendor-best.buyoutAmount)))
                return
            end
            if s.singles then
                if cheapest and cheapest >= s.vendor then
                    s.emptyReason = "Lowest buyout " .. money(cheapest) .. " · vendor pays " .. money(s.vendor)
                elseif cheapest and cheapest > budget then
                    s.emptyReason = "Lowest buyout " .. money(cheapest) .. " · available budget " .. money(budget)
                elseif owned == count then
                    s.emptyReason = "All loaded listings belong to your account."
                elseif s.units == 0 and priced == 0 then
                    s.emptyReason = count .. " rows loaded; no unowned single with a buyout yet."
                else
                    s.emptyReason = "No more eligible single auctions."
                end
            end
        elseif commodity and commodity:IsVisible() and commodity:GetItemID() == s.id then
            s.singles = false
            singles:SetEnabled(false)
            local count, cost = 0, 0
            local tiers = {}
            for i = 1, api.GetNumCommoditySearchResults(s.id) do
                local r = api.GetCommoditySearchResultInfo(s.id, i)
                if r and r.unitPrice and r.unitPrice > 0 then tiers[#tiers+1] = r end
            end
            table.sort(tiers, function(a,b) return a.unitPrice < b.unitPrice end)
            if s.observe then
                for _, tier in ipairs(tiers) do
                    if not tier.containsOwnerItem and not tier.containsAccountItem then
                        s.observe(tier.unitPrice)
                        break
                    end
                end
            end
            for _, r in ipairs(tiers) do
                if r.unitPrice >= s.vendor or r.containsOwnerItem or r.containsAccountItem then break end
                local n = math.min(r.quantity, remaining-count, math.floor((budget-cost)/r.unitPrice))
                count, cost = count+n, cost+n*r.unitPrice
            end
            if count > 0 and commodity.BuyDisplay and commodity.BuyDisplay.SetQuantitySelected then
                commodity.BuyDisplay:SetQuantitySelected(count)
                message(string.format("%d units for %s. Review WoW’s final total. Vendor %s each.", count, money(cost), money(s.vendor)))
                return
            end
        else
            message("Open " .. s.name .. " in Buy. Vendor " .. money(s.vendor) .. " each.")
            return
        end
        s.selected = nil
        message("No eligible loaded stacks. Refresh in Buy to check again.")
    end
    reviewSingle = function(s, tries)
        if session ~= s or not s.singles or s.reviewed or s.waitingPage then return end
        if StaticPopup_Visible and (StaticPopup_Visible("BUYOUT_AUCTION") or StaticPopup_Visible("PURCHASE_AUCTION_UNIQUE")) then
            if tries and tries > 0 then
                C_Timer.After(0.1, function() reviewSingle(s, tries - 1) end)
            else
                s.singles = false
                message("Finish the open confirmation, then resume.")
            end
            return
        end
        selectNext()
        if not s.singles or s.waitingPage or s.lastGroup then return end
        local row = s.selected
        if not row and not (auction.ItemBuyFrame and auction.ItemBuyFrame:IsVisible()
            and auction.ItemBuyFrame.itemKey and auction.ItemBuyFrame.itemKey.itemID == s.id) then
            if tries and tries > 0 then C_Timer.After(0.15, function() reviewSingle(s, tries-1) end) end
            return
        end
        if not row or row.quantity ~= 1 then
            if tries and tries > 0 then
                C_Timer.After(0.15, function() reviewSingle(s, tries-1) end)
                return
            end
            -- Keep the original queue intent while WoW loads or replaces its
            -- results. A subsequent result event can start the first review.
            if s.units > 0 and s.emptyReason then s.singles = false end
            message(s.emptyReason or ("Waiting for live listings for " .. s.name .. "."))
            return
        end
        message(string.format("%d bought · %s next · %s vendor margin", s.units, money(row.buyoutAmount), money(s.vendor-row.buyoutAmount)))
        auction:StartItemBuyout(row.auctionID, row.buyoutAmount)
    end
    hooksecurefunc(auction, "SetDisplayMode", function()
        local s = session
        local detail = auction.ItemBuyFrame
        if s and s.singles and detail and detail:IsVisible() and detail.itemKey and detail.itemKey.itemID == s.id then
            C_Timer.After(0, function() reviewSingle(s, 10) end)
        end
    end)
    singles:SetScript("OnClick", function()
        if not session or not session.nonStackable then return end
        if StaticPopup_Visible and (StaticPopup_Visible("BUYOUT_AUCTION") or StaticPopup_Visible("PURCHASE_AUCTION_UNIQUE")) then return end
        session.reviewed = nil
        session.singles = true
        reviewSingle(session)
    end)
    -- The receipt identifies the item, not the listing. Only advance a stack
    -- whose ID and buyout matched the native confirmation the player opened.
    if auction.StartItemBuyout then
        hooksecurefunc(auction, "StartItemBuyout", function(_, id, price)
            if not session then return end
            local row = session.selected
            session.reviewed = row and row.auctionID == id and row.buyoutAmount == price and row or nil
        end)
    end
    if auction.StartCommoditiesPurchase then
        hooksecurefunc(auction, "StartCommoditiesPurchase", function(_, id, quantity)
            if session then
                session.batch = id == session.id and {quantity=quantity} or nil
            end
        end)
    end
    close:SetScript("OnClick", function() panel:Hide() end)
    prepare:SetScript("OnClick", function()
        if session then session.singles, session.waitingPage = false, nil; selectNext() end
    end)
    panel:SetScript("OnHide", function() session = nil end)
    auction:HookScript("OnHide", function() panel:Hide() end)
    page:HookScript("OnShow", function() panel:Hide() end)
    for _, event in ipairs({"ITEM_SEARCH_RESULTS_UPDATED","ITEM_SEARCH_RESULTS_ADDED","COMMODITY_SEARCH_RESULTS_UPDATED",
        "ITEM_PURCHASED","COMMODITY_PRICE_UPDATED","COMMODITY_PRICE_UNAVAILABLE","COMMODITY_PURCHASE_FAILED","COMMODITY_PURCHASE_SUCCEEDED","AUCTION_HOUSE_SHOW_ERROR","ADDON_ACTION_BLOCKED","ADDON_ACTION_FORBIDDEN"}) do
        panel:RegisterEvent(event)
    end
    panel:SetScript("OnEvent", function(_, event, value, operation)
        local s = session
        if not s then return end
        if event == "ADDON_ACTION_BLOCKED" or event == "ADDON_ACTION_FORBIDDEN" then
            if value == addonName then
                session = nil
                prepare:SetEnabled(false)
                singles:SetEnabled(false)
                message("WoW blocked " .. tostring(operation) .. ". Continue in the Buy tab.")
            end
        elseif event == "AUCTION_HOUSE_SHOW_ERROR" and s.singles then
            s.singles, s.reviewed = false, nil
            message("Auction changed. Select next to check current prices.")
        elseif event == "ITEM_PURCHASED" and value == s.id then
            local row = s.reviewed
            s.reviewed = nil
            if not row then return end
            addon.JournalVendorPurchase(s, row.quantity, row.buyoutAmount)
            s.lastGroup = row.grouped and row or nil
            s.used[row.auctionID] = true
            s.units, s.spent = s.units+row.quantity, s.spent+row.buyoutAmount
            s.selected = nil
            if s.singles then
                C_Timer.After(0, function() reviewSingle(s, 10) end)
            else
                selectNext()
            end
        elseif event == "COMMODITY_PRICE_UPDATED" and s.batch then
            s.batch.total = operation
        elseif event == "COMMODITY_PURCHASE_FAILED" or event == "COMMODITY_PRICE_UNAVAILABLE" then
            s.batch = nil
        elseif event == "COMMODITY_PURCHASE_SUCCEEDED" then
            if s.batch and s.batch.total and s.batch.total > 0 then
                addon.JournalVendorPurchase(s, s.batch.quantity, s.batch.total)
            end
            panel:Hide()
        elseif ((event == "ITEM_SEARCH_RESULTS_UPDATED" or event == "ITEM_SEARCH_RESULTS_ADDED") and value and value.itemID == s.id)
            or (event == "COMMODITY_SEARCH_RESULTS_UPDATED" and value == s.id) then
            if event ~= "COMMODITY_SEARCH_RESULTS_UPDATED" then s.resultKey = value end
            if not s.reviewed and (s.waitingPage or not s.selected) then
                s.waitingPage = nil
                C_Timer.After(0, function()
                    if session ~= s or s.reviewed then return end
                    if s.singles then reviewSingle(s, 10) else selectNext() end
                end)
            end
        end
    end)
    panel:Hide()
    return function(quote, queueSingles, observe)
        local limits = addon.Assumptions()
        session = {observe=observe, id=quote.output, name=quote.outputName or quote.name, vendor=quote.sale, limit=limits.quantity,
            budget=addon.InvestmentBudget(limits), nonStackable=quote.nonStackable == true,
            spent=0, units=0, used={}}
        local canQueue = session.nonStackable and auction.StartItemBuyout ~= nil
        session.singles = canQueue and queueSingles == true
        singles:SetShown(canQueue)
        singles:SetEnabled(canQueue)
        panel:Show()
        local current = session
        local opened, searched, inListings = addon.OpenLiveBuy(quote.output, quote.outputName, false, true, current.singles)
        if session ~= current then return end
        if not opened then session.singles = false end
        if opened and current.singles then
            C_Timer.After(0, function() reviewSingle(current, 30) end)
        end
        prepare:SetEnabled(opened == true)
        if not opened then message(searched)
        elseif inListings then message("Checking live listings for " .. current.name .. ".")
        elseif not searched then message("Press Search in Buy, then open " .. session.name .. ".")
        else message("Open the matching Buy result. Vendor " .. money(session.vendor) .. " each.") end
    end
end
