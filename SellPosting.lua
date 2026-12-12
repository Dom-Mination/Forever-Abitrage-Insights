local addonName, addon = ...

function addon.CreateSaleSubmitter(page, auction, draft, showStatus, refresh, onPosted)
    local pending, blocked
    local events = CreateFrame("Frame", nil, page)

    local function finish(message, success)
        local completed = pending
        pending = nil
        showStatus(message)
        if success then onPosted(completed) end
        refresh()
    end

    for _, event in ipairs({ "AUCTION_HOUSE_AUCTION_CREATED", "AUCTION_HOUSE_POST_ERROR",
        "AUCTION_MULTISELL_UPDATE", "AUCTION_MULTISELL_FAILURE", "AUCTION_HOUSE_CLOSED",
        "ADDON_ACTION_BLOCKED", "ADDON_ACTION_FORBIDDEN" }) do
        events:RegisterEvent(event)
    end
    events:SetScript("OnEvent", function(_, event, count, total)
        if event == "AUCTION_HOUSE_CLOSED" then
            blocked = false
            if pending then finish("Auction House closed. Check Auctions for the listing.") end
        elseif event == "ADDON_ACTION_BLOCKED" or event == "ADDON_ACTION_FORBIDDEN" then
            if pending and count == addonName then
                blocked = true
                finish("WoW blocked addon posting. Check Auctions, then use WoW Sell.")
            end
        elseif pending then
            if event == "AUCTION_HOUSE_POST_ERROR" or event == "AUCTION_MULTISELL_FAILURE" then
                finish("Posting failed. Check your auctions before retrying.")
            elseif event == "AUCTION_HOUSE_AUCTION_CREATED" and (pending.commodity or pending.units == 1) then
                finish("Auction posted.", true)
            elseif event == "AUCTION_MULTISELL_UPDATE" and total and count >= total then
                finish("Auctions posted.", true)
            end
        end
    end)
    local function submit()
        if pending or blocked or not page:IsVisible() then return end
        local current = draft()
        if not current then return end
        pending = current
        -- Arm recovery before any UI work or client call can interrupt the click.
        C_Timer.After(20, function()
            if pending == current then finish("No confirmation. Check your Auctions tab before retrying.") end
        end)
        showStatus("Submitting to the Auction House…")
        -- These hardware-event APIs are invoked only from the player's button click.
        local api = C_AuctionHouse
        local needsConfirmation, nativeFrame
        if current.commodity then
            needsConfirmation = api.PostCommodity(current.location, current.duration, current.units, current.price)
            nativeFrame = auction.CommoditiesSellFrame
        else
            needsConfirmation = api.PostItem(current.location, current.duration, current.units, nil, current.price)
            nativeFrame = auction.ItemSellFrame
        end
        if pending ~= current then return end
        if needsConfirmation then
            showStatus("Complete WoW’s posting confirmation.")
            if nativeFrame and nativeFrame.CachePendingPost then
                if current.commodity then
                    nativeFrame:CachePendingPost(current.location, current.duration, current.units, current.price)
                else
                    nativeFrame:CachePendingPost(current.location, current.duration, current.units, nil, current.price)
                end
            end
        end
        refresh()
    end

    return submit, function() return pending ~= nil or blocked == true end
end
