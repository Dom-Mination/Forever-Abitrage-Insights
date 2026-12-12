local _, addon = ...

local events = CreateFrame("Frame")
local attached
local pendingSearch
local liveBrowse = {}

function addon.LiveBrowseEvidence(itemID)
    return liveBrowse[itemID]
end

local function captureBrowse()
    local pending = pendingSearch
    local auction = AuctionHouseFrame
    local searchBar = auction and auction.SearchBar
    if not pending or not searchBar or time() - pending.timestamp > 20
        or not C_AuctionHouse or not C_AuctionHouse.GetBrowseResults then return end
    local box = searchBar.SearchBox
    if box and box.GetText and box:GetText() ~= pending.name then return end
    if pending.needsSearch then
        if addon.ScanInProgress() or (C_AuctionHouse.IsThrottledMessageSystemReady
            and not C_AuctionHouse.IsThrottledMessageSystemReady()) then return end
        pending.needsSearch = false
        if searchBar.StartSearch then pcall(searchBar.StartSearch, searchBar) end
        return
    end
    local price, keys, exact = nil, 0, nil
    for _, result in ipairs(C_AuctionHouse.GetBrowseResults() or {}) do
        if result.itemKey and result.itemKey.itemID == pending.id then
            keys = keys + 1
            if result.minPrice and result.minPrice > 0 then
                price = not price and result.minPrice or math.min(price, result.minPrice)
                exact = result
            end
        end
    end
    if price then
        liveBrowse[pending.id] = { minimum = price, matches = keys, timestamp = time() }
        local api = C_AuctionHouse
        local canOpen = pending.openItem and auction.SelectBrowseResult
        if canOpen and not pending.singles and api.HasFullBrowseResults and not api.HasFullBrowseResults() then return end
        if canOpen and api.IsThrottledMessageSystemReady and not api.IsThrottledMessageSystemReady() then return end
        pendingSearch = nil
        if canOpen and keys == 1 and (not searchBar.IsVisible or searchBar:IsVisible()) then
            pcall(auction.SelectBrowseResult, auction, exact)
        end
    end
end

local function attach()
    local auction = AuctionHouseFrame
    if attached or not auction or not auction.SetDisplayMode or not auction.Tabs or not auction.Tabs[1] then return end
    attached = true

    local width, height = 1200, 536
    auction:SetWidth(math.max(auction:GetWidth(), width + 20))
    local baseScale = auction:GetScale()
    function addon.ApplyAuctionScale()
        local parentRatio = auction:GetEffectiveScale() / auction:GetScale() / UIParent:GetEffectiveScale()
        local frameWidth, frameHeight = auction:GetWidth(), auction:GetHeight()
        if parentRatio <= 0 or frameWidth <= 0 or frameHeight <= 0 then return end
        local requested = addon.Assumptions().auctionScale or 115
        local fitWidth = (UIParent:GetWidth() - 32) / (frameWidth * parentRatio)
        local fitHeight = (UIParent:GetHeight() - 32) / ((frameHeight + 45) * parentRatio)
        local scale = math.min(baseScale * requested / 100, fitWidth, fitHeight)
        if scale > 0 then auction:SetScale(scale) end
    end
    auction:SetClampedToScreen(true)
    auction:SetClampRectInsets(0, 0, 0, -45)
    UIParent:HookScript("OnSizeChanged", addon.ApplyAuctionScale)
    addon.ApplyAuctionScale()

    local content = CreateFrame("Frame", nil, auction)
    content:SetSize(width, height)
    content:Hide()

    local function fit()
        local scale = math.min(1, (auction:GetWidth() - 20) / width, (auction:GetHeight() - 44) / height)
        if scale <= 0 then return end
        content:SetScale(scale)
        content:SetPoint("CENTER", auction, "CENTER", 0, -12 / scale)
    end
    fit()
    auction:HookScript("OnSizeChanged", fit)

    local navigation = CreateFrame("Frame", nil, auction)
    local lastNativeTab = auction.Tabs[#auction.Tabs]
    navigation:SetPoint("TOPLEFT", lastNativeTab, "TOPRIGHT", 3, 0)
    navigation:SetSize(1, 1)
    local tabs, pages = {}, {}
    local selected

    local function leave()
        if not selected then return end
        pages[selected]:Hide()
        PanelTemplates_DeselectTab(tabs[selected])
        content:Hide()
        selected = nil
    end

    local function selectTab(index)
        if selected == index then return end
        auction:SetDisplayMode({})
        auction.displayMode = nil
        for _, nativeTab in ipairs(auction.Tabs) do
            PanelTemplates_DeselectTab(nativeTab)
        end
        selected = index
        PanelTemplates_SelectTab(tabs[index])
        auction:SetTitle(tabs[index]:GetText())
        content:Show()
        pages[index]:Show()
    end

    hooksecurefunc(auction, "SetDisplayMode", leave)
    auction:HookScript("OnHide", leave)
    local names = { "Scan", "Crafting", "Flipping", "Market Analysis", "Selling", "Vendor Flips" }
    for index, name in ipairs(names) do
        local page = CreateFrame("Frame", nil, content)
        if index == 2 or index == 3 or index == 4 or index == 6 then
            page:SetAllPoints()
        else
            page:SetSize(980, height)
            page:SetPoint("CENTER")
        end
        page:Hide()
        pages[index] = page

        local tab = CreateFrame("Button", "ForeverArbitrageInsightsAuctionTab" .. index,
            navigation, "AuctionHouseFrameDisplayModeTabTemplate")
        tab:SetID(index)
        tab:SetText(name)
        PanelTemplates_TabResize(tab, 14)
        if index == 1 then
            tab:SetPoint("TOPLEFT", navigation, "TOPLEFT")
        else
            tab:SetPoint("LEFT", tabs[index - 1], "RIGHT", 2, 0)
        end
        PanelTemplates_DeselectTab(tab)
        tab:SetScript("OnClick", function(self) selectTab(self:GetID()) end)
        tabs[index] = tab
    end

    local returnToQuote = false
    local tools = addon.CreateActionButton(navigation)
    tools:SetSize(112, 22)
    tools:SetPoint("LEFT", tabs[#tabs], "RIGHT", 8, 0)
    tools:SetText("Insights Tools")
    tools:SetScript("OnClick", function()
        if returnToQuote then
            addon.ShowCalculator()
        else
            SlashCmdList.FOREVERARBITRAGEINSIGHTS()
        end
    end)
    auction:HookScript("OnHide", function()
        returnToQuote = false
        pendingSearch = nil
        tools:SetText("Insights Tools")
        tools:SetWidth(112)
    end)
    local function rememberQuote()
        returnToQuote = true
        tools:SetText("Back to Calculator")
        tools:SetWidth(145)
    end

    addon.OpenLiveBuy = function(itemID, name, fromCalculator, openItem, singles)
        if not auction:IsVisible() then return false, "Visit an auctioneer to search live listings." end
        local searchBar, buyTab = auction.SearchBar, auction.Tabs[1]
        if type(name) == "string" and name:match("^Item #%d+") then name = nil end
        local snapshot = addon.GetSnapshot()
        local item = snapshot and snapshot.items[itemID]
        local itemName = addon.ResolveMarketItemName(itemID, name or (item and item.name))
        if not itemName then return false, "The item's name is unavailable. Use Market Analysis to inspect its ID." end
        if not searchBar or not buyTab or not (searchBar.SetSearchText or searchBar.SearchBox) then
            return false, "The native Buy search is unavailable on this client."
        end
        pendingSearch = nil
        buyTab:Click()
        local api = C_AuctionHouse
        -- Vendor singles already identifies a non-stackable, variant-comparable
        -- item. Enter WoW's item detail view directly when its key is cached.
        if singles and api and api.MakeItemKey and api.GetItemKeyInfo and auction.SelectBrowseResult then
            local key = api.MakeItemKey(itemID)
            local info = key and api.GetItemKeyInfo(key)
            if info and info.isCommodity == false then
                local ok = pcall(auction.SelectBrowseResult, auction, {itemKey=key})
                local detail = auction.ItemBuyFrame
                if ok and detail and detail:IsVisible() and detail.itemKey and detail.itemKey.itemID == itemID then
                    return true, true, true
                end
            end
        end
        if searchBar.SetSearchText then searchBar:SetSearchText(itemName)
        else searchBar.SearchBox:SetText(itemName) end
        pendingSearch = { id = itemID, name = itemName, timestamp = time(), openItem = openItem, singles = singles }
        local ready = not addon.ScanInProgress() and (not api or not api.IsThrottledMessageSystemReady
            or api.IsThrottledMessageSystemReady())
        pendingSearch.needsSearch = openItem and not ready
        local searched = ready and searchBar.StartSearch and pcall(searchBar.StartSearch, searchBar) or false
        if fromCalculator then
            rememberQuote()
            addon.HideTools()
        end
        return true, searched
    end

    local showItem
    local function browse(itemID)
        selectTab(4)
        if showItem then showItem(itemID) end
    end
    addon.OpenMarketItem = function(itemID, fromCalculator)
        if not auction:IsVisible() then return false end
        browse(itemID)
        if fromCalculator then rememberQuote() end
        return true
    end
    addon.BuildScanPage(pages[1], function() browse() end)
    addon.BuildOpportunityPage(pages[2], true, addon.AnalyzeQuote)
    addon.BuildFlipViews(pages[3], function(id)
        selectTab(5)
        pages[5].FindBagItem(id)
    end, function() selectTab(1) end)
    showItem = addon.BuildMarketExplorer(pages[4], function() selectTab(1) end)
    addon.BuildSellingPage(pages[5], auction, browse)
    addon.BuildOpportunityPage(pages[6], false, addon.AnalyzeQuote, true)
    addon.OnSnapshotChanged = function()
        if addon.RefreshBagPlay then addon.RefreshBagPlay() end
        local page = selected and pages[selected]
        if page and page.RefreshSnapshot then page:RefreshSnapshot() end
    end
end

events:RegisterEvent("AUCTION_HOUSE_SHOW")
events:RegisterEvent("AUCTION_HOUSE_THROTTLED_SYSTEM_READY")
events:RegisterEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
events:RegisterEvent("AUCTION_HOUSE_BROWSE_RESULTS_ADDED")
events:SetScript("OnEvent", function(_, event)
    if event == "AUCTION_HOUSE_THROTTLED_SYSTEM_READY" or event == "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED" or event == "AUCTION_HOUSE_BROWSE_RESULTS_ADDED" then
        captureBrowse()
        return
    end
    if AuctionHouseFrame then
        if attached then addon.ApplyAuctionScale() else attach() end
    else
        C_Timer.After(0, attach)
    end
end)
