local _, addon = ...

local function line(parent, font, x, y, caption)
    local text = parent:CreateFontString(nil, "OVERLAY", font)
    text:SetPoint("TOPLEFT", x, -y)
    text:SetText(caption or "")
    return text
end

local function button(parent, x, y, width, caption, click)
    local control = addon.CreateActionButton(parent)
    control:SetPoint("TOPLEFT", x, -y)
    control:SetSize(width, 24)
    control:SetText(caption)
    control:SetScript("OnClick", click)
    return control
end

local cash = addon.FormatCopper

local function buildCommonVendors(page, listings, openBuyer)
    local panel = addon.AuctionPanel(page, 18, 18, 1164, 500, "Common vendor flips")
    panel:Hide()
    local note = line(panel, "GameFontHighlight", 16, 48)
    local search = CreateFrame("EditBox", nil, panel, "InputBoxTemplate")
    search:SetPoint("TOPLEFT", 78, -78)
    search:SetSize(250, 24)
    search:SetAutoFocus(false)
    search:SetScript("OnEscapePressed", search.ClearFocus)
    line(panel, "GameFontNormal", 16, 84, "Filter")
    local checked = {}
    local columns = {16, 263, 329, 387, 545, 697, 853}
    for i, title in ipairs({"Item", "Scans", "Buys", "Last price", "Vendor", "Gain / loss", "Price seen"}) do
        if i ~= 6 then line(panel, "GameFontNormal", columns[i], 121, title) end
    end
    local all, matches, rows, offset = {}, {}, {}, 0
    local descending
    local function observedPrice(item)
        local live = checked[item.id]
        if live and live.stamp >= item.priceAt then return live.price, live.stamp, "Live" end
        return item.price, item.priceAt, item.source
    end
    local prev, nextPage, position
    local function render()
        for i, row in ipairs(rows) do
            local item = matches[offset+i]
            row.action:SetShown(item ~= nil)
            row.item = item
            local values = {}
            if item then
                local price, stamp, source = observedPrice(item)
                local gap = item.vendor - price
                local spread = gap == 0 and "Even" or
                    ((gap > 0 and "|cff62df80+" or "|cffff8275-") .. addon.CardMoney(math.abs(gap)) .. "|r")
                values = {item.name, item.scans, item.buys, addon.CardMoney(price), addon.CardMoney(item.vendor),
                    spread, source .. date(" %m/%d %H:%M", stamp)}
                row.action:SetText(item.nonStackable and "Review singles" or "Search live")
            end
            for j, cell in ipairs(row.cells) do cell:SetText(values[j] or "") end
        end
        prev:SetEnabled(offset > 0)
        nextPage:SetEnabled(offset+#rows < #matches)
        position:SetText(#matches > 0 and string.format("%d–%d of %d", offset+1, math.min(offset+#rows,#matches), #matches)
            or #all > 0 and "No matching items" or "No repeat items recorded yet")
    end
    for i=1,10 do
        local y = 155+(i-1)*28
        local row = {cells={}}
        for j,x in ipairs(columns) do
            local cell = line(panel, "GameFontHighlight", x, y)
            cell:SetWidth((columns[j+1] or 1015)-x-8)
            cell:SetJustifyH("LEFT")
            cell:SetWordWrap(false)
            row.cells[j] = cell
        end
        row.action = button(panel, 1015, y-5, 132, "Search live", function()
            local item = row.item
            if item then
                search:ClearFocus()
                local vendor, stack = addon.CommonVendorInfo(item.id)
                if not vendor or vendor <= 0 or not stack or stack < 1 then
                    local ok, reason = addon.OpenLiveBuy(item.id, item.name, false, true)
                    if not ok then note:SetText(reason) end
                    return
                end
                openBuyer({output=item.id, outputName=item.name, sale=vendor, nonStackable=stack == 1},
                    stack == 1, function(price)
                        checked[item.id] = {price=price, stamp=time()}
                    end)
            end
        end)
        rows[i] = row
    end
    prev = button(panel, 16, 450, 94, "Previous", function() offset=offset-#rows; render() end)
    nextPage = button(panel, 116, 450, 94, "Next", function() offset=offset+#rows; render() end)
    position = line(panel, "GameFontHighlight", 225, 457)
    local function filter(keepPage)
        local term = string.lower(strtrim(search:GetText()))
        matches = {}
        if not keepPage then offset = 0 end
        for _, item in ipairs(all) do
            if string.find(string.lower(item.name),term,1,true) or tostring(item.id)==term then matches[#matches+1]=item end
        end
        if descending ~= nil then
            table.sort(matches, function(a,b)
                local left, right = a.vendor - observedPrice(a), b.vendor - observedPrice(b)
                if left == right then return a.id < b.id end
                if descending then return left > right end
                return left < right
            end)
        end
        render()
    end
    button(panel, columns[6]-6, 116, 146, "Gain / loss", function(self)
        descending = not descending
        self:SetText(descending and "Gain / loss: High first" or "Gain / loss: Low first")
        filter(false)
    end)
    search:SetScript("OnTextChanged", function() filter(false) end)
    local function refresh()
        all = addon.CommonVendorItems()
        note:SetText("Below vendor in 2+ scans or purchases. Prices are per item. Check again even on red rows. Only buy below vendor.")
        filter(true)
        if offset >= #matches and offset > 0 then offset = 0; render() end
    end
    button(panel, 982, 450, 165, "Back to vendor flips", function()
        search:ClearFocus()
        panel:Hide()
        listings:Show()
    end)
    button(listings, 768, 474, 185, "Common vendor flips", function()
        listings:Hide()
        panel:Show()
        refresh()
    end)
    return function() if panel:IsVisible() then refresh() end end
end

function addon.BuildOpportunityPage(page, crafting, onQuote, vendorPage, openChart)
    local tab = page
    local refreshCommon, openBuyer
    if vendorPage then
        page = CreateFrame("Frame", nil, tab)
        page:SetAllPoints()
        openBuyer = addon.BuildVendorBuyer(tab)
        refreshCommon = buildCommonVendors(tab, page, openBuyer)
    end

    local totalCard = addon.AuctionMetric(page, 18, 19, 297, crafting and "Known recipes" or vendorPage and "AH to vendor" or "AH flips")
    local readyCard = addon.AuctionMetric(page, 326, 19, 300, crafting and "Profitable at scan prices" or vendorPage and "Vendor to AH" or "Recovery bets")
    local bestCard = addon.AuctionMetric(page, 637, 19, 545, "Best projected profit in view")
    local status = line(page, "GameFontHighlightSmall", 28, 103)
    local columns = openChart and {28, 270, 553, 675, 797, 886, 1064} or { 28, 405, 580, 765, 930, 1064 }
    local tableBody = addon.AuctionList(page, 123, 454, columns, 29, 10, 1164)
    local headings = { crafting and "Known recipe" or "Item", crafting and "Market / qty" or openChart and "Buy qty / Sales evidence / Nearby supply" or "Sell qty", "Investment", openChart and "Profit if sold" or "Profit", "ROI", "Analyze" }
    if openChart then table.insert(headings, 6, "Break-even sold") end
    local rows, quotes, filtered, offset, sortKey = {}, {}, {}, 0, "profit"
    if crafting then sortKey = "market" end
    local descending = true
    local previous, following
    local profitableOnly = false
    local group, groups = vendorPage and "AH to vendor" or "All", { "All" }
    local groupButton, materialButton
    local material = "All"
    local sortButtons = {}
    local pageLabel = line(page, "GameFontHighlight", 248, 480)
    local search = CreateFrame("EditBox", nil, page, "InputBoxTemplate")
    search:SetPoint("TOPRIGHT", -35, -93)
    search:SetSize(220, 24)
    search:SetAutoFocus(false)
    search:SetMaxLetters(80)
    search:SetScript("OnEscapePressed", search.ClearFocus)
    search:SetScript("OnEnterPressed", search.ClearFocus)
    line(page, "GameFontNormal", 662, 101, "Filter")
    status:SetWidth(620)
    status:SetJustifyH("LEFT")

    local function render()
        for index, row in ipairs(rows) do
            local quote = filtered[offset + index]
            row.quote = quote
            if row.buy then
                local vendor = quote ~= nil and quote.vendor == true
                row.buy:SetShown(vendor)
                row.singles:SetShown(vendor and quote.nonStackable == true)
            end
            if row.chart then row.chart:SetShown(quote ~= nil and quote.output ~= nil) end
            if row.inspect then row.inspect:SetShown(quote ~= nil) end
            if quote then
                row.art(quote.output, nil, true)
                row.cells[1]:SetText(quote.name)
                local result = quote.result
                row.cells[2]:SetText(result and (quote.market and (quote.market.label .. " / " .. quote.quantity) or quote.quantity) or "")
                local evidence = quote.evidence
                if openChart and evidence and evidence.competingUnits then
                    local sales = evidence.soldUnits == 0 and "No sales logged" or (evidence.soldUnits .. " sold")
                    row.cells[2]:SetText(string.format("%d  /  %s  /  %d listed", quote.quantity, sales, evidence.competingUnits))
                end
                local investment = result and result.investment or quote.investment
                row.cells[3]:SetText(investment and (cash(investment) .. (not result and " / craft" or "")) or "")
                row.cells[4]:SetText(result and cash(result.profit) or quote.issue)
                if result and result.profit < 0 then
                    row.cells[4]:SetTextColor(1, 0.50, 0.44)
                else
                    row.cells[4]:SetTextColor(1, 1, 1)
                end
                if row.cells[6] then row.cells[6]:SetText(addon.FlipBreakEvenText(quote)) end
                row.cells[5]:SetText(result and (result.roi and string.format("%.2f%%", result.roi) or "N/A") or "")
                row.open:SetShown(result ~= nil or (quote.output ~= nil and addon.OpenMarketItem ~= nil))
                row.open:SetText(result and "Details" or "Market")
            else
                row.art(nil, nil, false)
                for _, cell in ipairs(row.cells) do cell:SetText("") end
                row.open:Hide()
            end
        end
        previous:SetEnabled(offset > 0)
        following:SetEnabled(offset + #rows < #filtered)
        pageLabel:SetText(#filtered > 0 and string.format("%d–%d of %d", offset + 1,
            math.min(offset + #rows, #filtered), #filtered) or "No matching rows")
    end

    local function sort()
        offset = 0
        filtered = {}
        local term = string.lower(strtrim(search:GetText()))
        local assumptions = addon.Assumptions()
        for _, quote in ipairs(quotes) do
            local label = quote.name .. " " .. (quote.profession or "") .. " " .. (quote.outputName or "")
                .. " " .. tostring(quote.output or "")
            local result = quote.result
            local passes = not profitableOnly or (result and result.profit > 0
                and result.profit >= (assumptions.minimumProfit or 0) and result.roi and result.roi >= assumptions.minimumROI)
            local category = crafting and (quote.profession or "Other")
                or (quote.recovery and "Recovery bets" or quote.vendor and "AH to vendor" or quote.merchantResale and "Vendor to AH" or "AH flips")
            local fitsGroup = group == category or (group == "All" and not quote.recovery)
            if quote.overLimit then fitsGroup = group == "Above unit limit" end
            local fitsMaterial = material == "All" or addon.MarketCategory(quote.output) == material
            if passes and fitsGroup and fitsMaterial
                and (term == "" or string.find(string.lower(label), term, 1, true)) then
                if sortKey == "breakEvenSold" then quote.result.breakEvenSold = addon.FlipBreakEvenPercent(quote) end
                filtered[#filtered + 1] = quote
            end
        end
        table.sort(filtered, function(a, b)
            if sortKey == "market" then
                local function rank(q) return q.result and q.result.profit > 0 and q.market and q.market.rank or 0 end
                if rank(a) ~= rank(b) then
                    if descending then return rank(a) > rank(b) end
                    return rank(a) < rank(b)
                end
                local ap, bp = a.result and a.result.profit or -math.huge, b.result and b.result.profit or -math.huge
                if ap ~= bp then return ap > bp end
            end
            local left = a.result and a.result[sortKey]
            local right = b.result and b.result[sortKey]
            if left == right then return a.name < b.name end
            if not left then return false end
            if not right then return true end
            if descending then return left > right end
            return left < right
        end)
        for key, control in pairs(sortButtons) do
            for index, stripe in ipairs(control) do
                stripe:SetShown(key == sortKey)
                stripe:SetWidth(descending and (9 - index * 2) or (index * 2 - 1))
            end
        end
        if groupButton then groupButton:SetText("Show: " .. group) end
        if materialButton then materialButton:SetText("Market: " .. material) end
        local profitable, payouts, stock, recovery, best = 0, 0, 0, 0, nil
        for _, quote in ipairs(quotes) do
            if quote.vendor then payouts = payouts + 1 end
            if quote.merchantResale then stock = stock + 1 end
            if quote.recovery then recovery = recovery + 1 end
            if quote.result and quote.result.profit > 0 then profitable = profitable + 1 end
        end
        for _, quote in ipairs(filtered) do
            if quote.result and (not best or quote.result.profit > best) then best = quote.result.profit end
        end
        totalCard:SetText(crafting and tostring(#quotes) or tostring(vendorPage and payouts or #quotes - recovery))
        readyCard:SetText(crafting and tostring(profitable) or tostring(vendorPage and stock or recovery))
        bestCard:SetText(best and cash(best) or "—")
        bestCard:SetTextColor(1, best and best < 0 and 0.48 or 0.94, best and best < 0 and 0.42 or 0.76)
        render()
    end

    for index, caption in ipairs(headings) do
        local key = crafting and index == 2 and "market" or index == 3 and "investment" or index == 4 and "profit" or index == 5 and "roi"
            or openChart and index == 6 and "breakEvenSold"
        if key then
            local control = button(tableBody, columns[index] - 6, 127, math.min(105, columns[index + 1] - columns[index] - 4), caption, function()
                descending = sortKey ~= key or not descending
                sortKey = key
                sort()
            end)
            -- A four-pixel caret stays readable even with fonts missing arrow glyphs.
            local caret = {}
            for pixel = 1, 4 do
                local stripe = control:CreateTexture(nil, "OVERLAY")
                stripe:SetPoint("TOP", control, "BOTTOM", 0, 6 - pixel)
                stripe:SetHeight(1)
                stripe:SetColorTexture(1, 0.83, 0.52, 1)
                caret[pixel] = stripe
            end
            sortButtons[key] = caret
        else
            line(tableBody, "GameFontHighlight", columns[index], 132, caption)
        end
    end
    for index = 1, 10 do
        local row = { cells = {} }
        local y = 160 + (index - 1) * 29
        for column = 1, #headings - 1 do
            local x = columns[column] + (column == 1 and 25 or 0)
            local cell = line(tableBody, "GameFontHighlight", x, y)
            cell:SetWidth(vendorPage and column == 5 and 39 or columns[column + 1] - x - 10)
            cell:SetJustifyH("LEFT")
            cell:SetWordWrap(false)
            row.cells[column] = cell
        end
        row.art = addon.ItemArtwork(tableBody, 28, y - 3, 18)
        row.open = button(tableBody, 1047, y - 5, 84, "Details", function(_, mouseButton)
            local quote = row.quote
            if not quote then return end
            if mouseButton ~= "RightButton" and quote.result then
                onQuote(quote)
            elseif quote.output and openChart then
                openChart(quote.output, quote)
            elseif quote.output and addon.OpenMarketItem then
                addon.OpenMarketItem(quote.output)
            end
        end)
        if openChart then
            row.open:SetWidth(64)
            row.chart = button(tableBody, 1115, y - 5, 68, "Chart", function()
                if row.quote then openChart(row.quote.output, row.quote) end
            end)
        end
        if vendorPage then
            row.singles = button(tableBody, 971, y - 5, 74, "Buy singles", function()
                if row.quote and row.quote.vendor then openBuyer(row.quote, true) end
            end)
            row.open:SetWidth(62)
            row.buy = button(tableBody, 1111, y - 5, 72, "Buy stacks", function()
                if row.quote and row.quote.vendor then openBuyer(row.quote) end
            end)
        end
        row.open:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        local function showCard(self)
            local quote = row.quote
            if not quote or not GameTooltip then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            if quote.output then
                GameTooltip:SetHyperlink(quote.outputLink or ("item:" .. quote.output))
            else
                GameTooltip:SetText(quote.name)
            end
            addon.CardSection(GameTooltip, crafting and "Crafting estimate" or quote.vendor and "Vendor flip" or "Trade estimate")
            local function value(label, amount) addon.CardValue(GameTooltip, label, amount) end
            if quote.profession then value("Profession", quote.profession) end
            if quote.issue then GameTooltip:AddLine(quote.issue, 1, 0.82, 0.52, true) end
            if quote.result then
                value("Cost for " .. quote.quantity .. " units", addon.CardMoney(quote.result.investment))
                value("Target per unit", addon.CardMoney(quote.sale))
                value("Profit if sold", addon.CardMoney(quote.result.profit))
                if openChart then value("Must sell to break even", addon.FlipBreakEvenText(quote)) end
            end
            local evidence = quote.evidence
            if evidence and evidence.competingUnits then
                value("Competing units near target", tostring(evidence.competingUnits))
                value("Units sold at target or higher (72h)", tostring(evidence.soldUnits or 0))
            end
            if evidence and evidence.kind == "undercut" then
                value("Next ask after buying", addon.CardMoney(evidence.nextAsk))
                value("Units within 5% of next ask", tostring(evidence.listedUnits))
                value("Deposit losses that erase profit", addon.CardMoney(quote.result.profit))
            end
            if quote.supportListings then value("Prior scans", tostring(quote.observations)) end
            if not crafting then
                local history = addon.LastTradeOutcome(quote.output, quote.vendor == true)
                if history then GameTooltip:AddLine(history, 0.76, 0.79, 0.82, true) end
            end
            if self == row.open and quote.result and quote.output then
                GameTooltip:AddLine("Right-click for market depth.", 0.67, 0.69, 0.72)
            end
            GameTooltip:Show()
        end
        local function hideCard(self)
            if GameTooltip and GameTooltip:IsOwned(self) then GameTooltip:Hide() end
        end
        row.open:SetScript("OnEnter", showCard)
        row.open:SetScript("OnLeave", hideCard)
        if not crafting then
            row.inspect = CreateFrame("Frame", nil, tableBody)
            row.inspect:SetPoint("TOPLEFT", 26, -(y - 5))
            row.inspect:SetSize(1018, 25)
            row.inspect:EnableMouse(true)
            row.inspect:SetScript("OnEnter", showCard)
            row.inspect:SetScript("OnLeave", hideCard)
            row.inspect:SetScript("OnHide", hideCard)
        end
        rows[index] = row
    end
    previous = button(page, 28, 474, 100, "Previous", function()
        offset = offset - #rows
        render()
    end)
    following = button(page, 136, 474, 100, "Next", function()
        offset = offset + #rows
        render()
    end)
    page:EnableMouseWheel(true)
    page:SetScript("OnMouseWheel", function(_, delta)
        if delta > 0 and previous:IsEnabled() then previous:Click() end
        if delta < 0 and following:IsEnabled() then following:Click() end
    end)
    if crafting then
        button(page, 770, 474, 167, "Show profitable only", function(self)
            profitableOnly = not profitableOnly
            self:SetText(profitableOnly and "Show all recipes" or "Show profitable only")
            sort()
        end)
    end
    groupButton = button(page, 498, 474, 220, "Show: All", function()
        for index, value in ipairs(groups) do
            if value == group then
                group = groups[index + 1] or groups[1]
                break
            end
        end
        sort()
    end)

    materialButton = button(page, not crafting and not vendorPage and 740 or 406, not crafting and not vendorPage and 474 or 506, 300, "Market: All", function()
        material = addon.NextMarketCategory(material)
        sort()
    end)
    search:SetScript("OnTextChanged", sort)
    local generation = 0
    local function refresh()
        if refreshCommon then refreshCommon() end
        if not crafting then addon.RememberBagItemNames() end
        local snapshot = addon.GetSnapshot()
        local assumptions = addon.Assumptions()
        local budget = addon.InvestmentBudget(assumptions)
        generation = generation + 1
        local request = generation
        quotes, offset = {}, 0
        if crafting then
            local recipes, stale = addon.KnownRecipes()
            groups = { "All" }
            if #recipes == 0 then
                status:SetText(stale > 0 and "Open your professions to refresh recipes for this build."
                    or "Open a profession window with filters cleared to collect known recipes.")
            else
                quotes = addon.CraftingQuotes(snapshot, assumptions, recipes, budget, addon.MerchantPrices())
                local counts = {}
                for _, recipe in ipairs(recipes) do
                    local profession = recipe.profession or "Other"
                    counts[profession] = (counts[profession] or 0) + 1
                end
                local coverage = {}
                local available = {}
                for profession, count in pairs(counts) do
                    coverage[#coverage + 1] = profession .. " " .. count
                    available[#available + 1] = profession
                end
                table.sort(coverage)
                table.sort(available)
                for _, profession in ipairs(available) do groups[#groups + 1] = profession end
                if not counts[group] then group = "All" end
                status:SetText(table.concat(coverage, "  •  ") .. (snapshot and "" or "  •  No scan yet"))
            end
            if #groups == 1 then group = "All" end
        elseif not snapshot then
            status:SetText("Scan the Auction House from the Scan tab to find opportunities.")
        else
            groups = vendorPage and { "AH to vendor", "Vendor to AH" }
                or { "All", "AH flips", "Recovery bets", "Above unit limit" }
            status:SetText(vendorPage and "Checking vendor prices..." or "Checking AH listing depth and earlier asks...")
            local bagSales = addon.RecentBagSales()
            local history = addon.FlipPriceHistory(snapshot.timestamp)
            local flips, recovery, above = 0, 0, 0
            local first = 1
            local function batch()
                if request ~= generation then return end
                local last = math.min(first + 149, #snapshot.ids)
                local slice = { ids = {}, items = snapshot.items, timestamp = snapshot.timestamp }
                for index = first, last do slice.ids[#slice.ids + 1] = snapshot.ids[index] end
                if vendorPage then
                    for _, quote in ipairs(addon.VendorQuotes(slice, assumptions, budget)) do
                        quotes[#quotes + 1] = quote
                    end
                else
                    for _, quote in ipairs(addon.FlippingQuotes(slice, assumptions, budget, history, true, bagSales)) do
                        quotes[#quotes + 1] = quote
                        if quote.overLimit then above = above + 1 else flips = flips + 1 end
                    end
                    for _, quote in ipairs(addon.RecoveryQuotes(slice, assumptions, budget, history)) do
                        quotes[#quotes + 1] = quote
                        recovery = recovery + 1
                    end
                end
                first = last + 1
                if first <= #snapshot.ids then
                    C_Timer.After(0, batch)
                else
                    if vendorPage then
                        for _, quote in ipairs(addon.MerchantResaleQuotes(snapshot, assumptions, budget, history, addon.MerchantPrices())) do
                            quotes[#quotes + 1] = quote
                        end
                        status:SetText("AH to vendor pays the NPC sell value. Vendor to AH requires an auction sale.")
                    else
                        status:SetText("Candidates • Sales are logged units at target or higher in 72h. Nearby supply is competition.")
                    end
                    sort()
                end
            end
            C_Timer.After(0, batch)
        end
        sort()
    end
    tab:SetScript("OnShow", refresh)
    tab.RefreshSnapshot = refresh
    tab:HookScript("OnHide", function() generation = generation + 1 end)

end

function addon.BuildSettings(page)
    local investment = addon.AuctionPanel(page, 18, 24, 454, 436, "Trading limits")
    local estimates = addon.AuctionPanel(page, 482, 24, 480, 436, "Quote assumptions")
    local fields = {
        { "quantity", "Crafts / max flip units", 1, 100000, true, investment, 52 },
        { "minimumROI", "Minimum ROI (%)", -100, 100000, false, investment, 96 },
        { "budget", "Spend limit", 0, 1000009999, true, investment, 139, true },
        { "minimumProfit", "Minimum total profit", 0, 1000009999, true, investment, 195, true },
        { "commission", "Auction House cut (%)", 0, 99.99, false, estimates, 52 },
        { "priceRisk", "Reduce AH resale by (%)", 0, 99.99, false, estimates, 96 },
        { "participation", "Max share of nearby supply (%)", 1, 100, true, estimates, 140 },
    }
    local settings = addon.Assumptions()
    local inputs = {}
    for index, field in ipairs(fields) do
        local panel, y = field[6], field[7]
        line(panel, "GameFontHighlight", 16, y + 6, field[2])
        if field[8] then
            inputs[index] = addon.CreateMoneyInput(panel, 240, y)
        else
            local edit = CreateFrame("EditBox", nil, panel, "InputBoxTemplate")
            edit:SetPoint("TOPLEFT", 260, -y)
            edit:SetSize(140, 24)
            edit:SetMaxLetters(10)
            edit:SetAutoFocus(false)
            edit:SetScript("OnEscapePressed", edit.ClearFocus)
            edit:SetScript("OnEnterPressed", edit.ClearFocus)
            inputs[index] = edit
        end
    end
    line(investment, "GameFontHighlightSmall", 16, 173, "Leave spend at zero to use the gold in your bags.")
    line(investment, "GameFontHighlightSmall", 16, 230, "Crafting applies profit and ROI when Profitable only is on.")
    local tooltipButton, scanButton
    local tooltips = settings.bagTooltips ~= false
    local autoScan = settings.autoScan ~= false
    local auctionScale, sizeButtons = 115, {}
    local function highlightAuctionSize()
        for scale, control in pairs(sizeButtons) do
            control:SetEnabled(scale ~= auctionScale)
        end
    end
    tooltipButton = button(estimates, 16, 193, 218, "", function()
        tooltips = not tooltips
        tooltipButton:SetText(tooltips and "Item tooltips: On" or "Item tooltips: Off")
    end)
    scanButton = button(estimates, 16, 229, 218, "", function()
        autoScan = not autoScan
        scanButton:SetText(autoScan and "Auto-scan on AH open: On" or "Auto-scan on AH open: Off")
    end)
    line(estimates, "GameFontHighlightSmall", 16, 269, "Scans wait at least 15 minutes between requests.")
    line(estimates, "GameFontHighlightSmall", 16, 297, "AH flip prices require scan history and nearby listings.")
    line(estimates, "GameFontHighlightSmall", 16, 318, "Listed supply does not measure how quickly an item sells.")
    line(estimates, "GameFontNormal", 16, 352, "Auction House window and text")
    for index, option in ipairs({ { 100, "Standard" }, { 115, "Larger" }, { 130, "Largest" } }) do
        local scale = option[1]
        sizeButtons[scale] = button(estimates, 16 + (index - 1) * 138, 374, 124, option[2], function()
            auctionScale = scale
            highlightAuctionSize()
        end)
    end
    line(estimates, "GameFontHighlightSmall", 16, 411, "Fits the available screen space.")
    line(investment, "GameFontNormal", 16, 283, "Trading presets")
    local status = line(page, "GameFontHighlight", 166, 484)
    status:SetWidth(785)
    status:SetJustifyH("LEFT")

    local function load(values)
        for index, field in ipairs(fields) do
            local value = values[field[1]]
            if value == nil then value = field[1] == "participation" and 100 or 0 end
            if field[8] then inputs[index]:SetCopper(math.max(0, value))
            else inputs[index]:SetText(tostring(value)) end
        end
        tooltips = values.bagTooltips ~= false
        autoScan = values.autoScan ~= false
        auctionScale = values.auctionScale or 115
        highlightAuctionSize()
        tooltipButton:SetText(tooltips and "Item tooltips: On" or "Item tooltips: Off")
        scanButton:SetText(autoScan and "Auto-scan on AH open: On" or "Auto-scan on AH open: Off")
    end
    local presets = {
        { name = "Small test", quantity = 8, minimumROI = 8, minimumProfit = 10, priceRisk = 5, participation = 25 },
        { name = "Commodity", quantity = 80, minimumROI = 2, minimumProfit = 10, priceRisk = 2, participation = 50 },
        { name = "Volume", quantity = 250, minimumROI = 1, minimumProfit = 0, priceRisk = 3, participation = 75 },
    }
    for index, preset in ipairs(presets) do
        button(investment, 16 + (index - 1) * 134, 309, 122, preset.name, function()
            local proposed = {}
            for key, value in pairs(settings) do proposed[key] = value end
            for key, value in pairs(preset) do if key ~= "name" then proposed[key] = value end end
            load(proposed)
            status:SetText(preset.name .. " loaded. Apply to use these settings.")
        end)
    end
    button(page, 28, 478, 120, "Apply", function()
        local values = {}
        for index, field in ipairs(fields) do
            local input = inputs[index]
            local value
            if field[8] then value = input:GetCopper() else value = tonumber(input:GetText()) end
            if not value or value ~= value or value < field[3] or value > field[4] or (field[5] and value % 1 ~= 0) then
                status:SetText("Check " .. field[2] .. ".")
                return
            end
            values[field[1]] = value
        end
        for key, value in pairs(values) do settings[key] = value end
        settings.bagTooltips = tooltips
        settings.autoScan = autoScan
        settings.auctionScale = auctionScale
        if addon.ApplyAuctionScale then addon.ApplyAuctionScale() end
        if addon.RefreshBackpackSum then addon.RefreshBackpackSum() end
        status:SetText("Saved. New opportunity quotes and tooltips use these settings.")
    end)
    load(settings)
end
