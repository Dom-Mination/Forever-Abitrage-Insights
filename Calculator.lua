local _, addon = ...

local fields = {
    { "quantity", "Units to list", 1, 1000000, true },
    { "purchase", "Acquisition per unit", 0, 1000009999, true, true },
    { "sale", "Target sale per unit", 0, 1000009999, true, true },
    { "commission", "AH cut (%)", 0, 99.99 },
    { "deposit", "Upfront listing deposit", 0, 1000009999, true, true },
    { "sellThrough", "Units sold (%)", 0, 100 },
    { "unsoldValue", "Unsold value per unit", 0, 1000009999, true, true },
    { "targetROI", "Target return (%)", 0, 100000 },
}
local steps = { 0, 20, 40, 60, 80, 100 }
local gains, losses = { 0.37, 0.69, 0.43 }, { 0.83, 0.37, 0.29 }

local function text(parent, x, y, caption, font)
    local label = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlight")
    label:SetPoint("TOPLEFT", x, -y)
    label:SetText(caption or "")
    return label
end

local function button(parent, x, y, width, caption, callback)
    local control = addon.CreateActionButton(parent)
    control:SetPoint("TOPLEFT", x, -y)
    control:SetSize(width, 23)
    control:SetText(caption)
    control:SetScript("OnClick", callback)
    return control
end

local money = addon.FormatCopper

local function tint(value)
    local color = value < 0 and losses or gains
    return color[1], color[2], color[3], 1
end

local function chart(parent)
    local plot = CreateFrame("Frame", nil, parent)
    plot:SetPoint("TOPLEFT", 18, -276)
    plot:SetSize(531, 128)
    local background = plot:CreateTexture(nil, "BACKGROUND")
    background:SetAllPoints()
    background:SetTexture("Interface\\DialogFrame\\UI-DialogBox-Background")
    background:SetVertexColor(0.70, 0.59, 0.50)
    local zero = plot:CreateTexture(nil, "ARTWORK", nil, 1)
    zero:SetSize(511, 1)
    zero:SetColorTexture(0.70, 0.59, 0.40, 0.8)
    local breakMarker = plot:CreateTexture(nil, "OVERLAY")
    breakMarker:SetSize(2, 108)
    breakMarker:SetColorTexture(0.40, 0.91, 0.83, 0.9)
    local bars, amounts = {}, {}
    for index, rate in ipairs(steps) do
        local x = 38 + (index - 1) * 91
        bars[index] = plot:CreateTexture(nil, "ARTWORK")
        bars[index]:SetWidth(56)
        local rateLabel = text(plot, x - 44, 132, rate .. "% sold", "GameFontHighlightSmall")
        rateLabel:SetWidth(88)
        rateLabel:SetJustifyH("CENTER")
        local amount = text(plot, x - 44, 148, "", "GameFontHighlightSmall")
        amount:SetWidth(88)
        amount:SetJustifyH("CENTER")
        amounts[index] = amount
    end
    local current = plot:CreateTexture(nil, "OVERLAY")
    current:SetColorTexture(0.98, 0.79, 0.37, 1)
    current:SetSize(11, 5)
    return function(values, result, showProfit)
        plot:SetShown(values ~= nil)
        if not values then return end
        local key = showProfit and "profit" or "cashNet"
        local outcome = result[key]
        local floor, ceiling = math.min(0, outcome), math.max(0, outcome)
        local samples = {}
        local original = values.sellThrough
        for index, rate in ipairs(steps) do
            values.sellThrough = rate
            local point = addon.SimulateSale(values)[key]
            samples[index] = point
            floor, ceiling = math.min(floor, point), math.max(ceiling, point)
        end
        values.sellThrough = original
        local span = math.max(1, ceiling - floor)
        local function height(value) return 10 + (value - floor) / span * 108 end
        local base = height(0)
        zero:ClearAllPoints()
        zero:SetPoint("BOTTOMLEFT", 10, base)
        for index, value in ipairs(samples) do
            local bar = bars[index]
            bar:ClearAllPoints()
            bar:SetPoint("BOTTOM", plot, "BOTTOMLEFT", 38 + (index - 1) * 91, math.min(base, height(value)))
            bar:SetHeight(math.max(1, math.abs(height(value) - base)))
            bar:SetColorTexture(tint(value))
            local amount = math.abs(value) >= 10000000 and string.format("%+.2fg", value / 10000)
                or (value > 0 and "+" or "") .. money(value)
            amounts[index]:SetText(amount)
            amounts[index]:SetTextColor(tint(value))
        end
        local breakUnits = result.cashBreakEvenUnits
        breakMarker:SetShown(not showProfit and breakUnits ~= nil)
        if breakUnits then
            breakMarker:ClearAllPoints()
            breakMarker:SetPoint("BOTTOM", plot, "BOTTOMLEFT", 38 + breakUnits / values.quantity * 455, 10)
        end
        current:ClearAllPoints()
        current:SetPoint("CENTER", plot, "BOTTOMLEFT", 38 + original / 100 * 455, height(outcome))
    end
end

function addon.BuildQuoteCalculator(page)
    local heading = text(page, 24, 19, "Investment calculator", "GameFontNormalLarge")
    heading:SetWidth(920)
    heading:SetWordWrap(false)
    heading:SetJustifyH("LEFT")
    local source = text(page, 24, 46)
    local inputs = addon.AuctionPanel(page, 18, 72, 360, 442, "Scenario inputs")
    local results = addon.AuctionPanel(page, 389, 72, 573, 442, "Projected outcome")
    local boxes = {}
    local depositButton, chooseDuration
    for index, field in ipairs(fields) do
        local y = 46 + (index - 1) * 35
        if field[1] == "deposit" then
            depositButton = button(inputs, 15, y, 141, "Deposit · 8 hr", function() chooseDuration() end)
        else
            text(inputs, 16, y + 5, field[2])
        end
        if field[6] then
            boxes[field[1]] = addon.CreateMoneyInput(inputs, 166, y)
        else
            local edit = CreateFrame("EditBox", nil, inputs, "InputBoxTemplate")
            edit:SetPoint("TOPRIGHT", -20, -y)
            edit:SetSize(125, 24)
            edit:SetMaxLetters(16)
            edit:SetAutoFocus(false)
            edit:SetScript("OnEscapePressed", edit.ClearFocus)
            edit:SetScript("OnEnterPressed", edit.ClearFocus)
            boxes[field[1]] = edit
        end
    end

    local status = text(inputs, 15, 320, "", "GameFontHighlightSmall")
    status:SetWidth(328)
    status:SetJustifyH("LEFT")

    local profit = text(results, 18, 49, "", "GameFontNormalLarge")
    local roi = text(results, 333, 51, "")
    local metrics = {
        { "Cash required upfront", "upfront" }, { "Cash change after sales", "cashNet" },
        { "Inventory value remaining", "inventory" }, { "Deposit lost on expiry", "lostDeposit" },
        { "Break-even ask / unit", "breakEven" },
    }
    local metricText = {}
    for index, entry in ipairs(metrics) do
        local y = 91 + (index - 1) * 27
        text(results, 18, y, entry[1], "GameFontNormal")
        metricText[entry[2]] = text(results, 257, y)
    end
    local inventory = text(results, 397, 193, "", "GameFontHighlightSmall")
    local threshold = text(results, 18, 229, "", "GameFontNormal")
    threshold:SetTextColor(0.45, 0.94, 0.84)
    local chartTitle = text(results, 18, 253, "Cash by sell-through", "GameFontNormal")
    local draw = chart(results)
    local sensitivity = CreateFrame("Frame", nil, results)
    sensitivity:SetAllPoints()
    local drawSensitivity = addon.CreateChart(sensitivity, 18, 276, 531, 149, 9)
    sensitivity:Hide()
    local sensitivityMode, refresh
    button(results, 397, 218, 148, "Chart: Cash recovery", function(self)
        sensitivityMode = ((sensitivityMode or 0) + 1) % 4
        self:SetText(({ [0] = "Chart: Cash recovery", "Chart: Sale price", "Chart: Buy cost", "Chart: Total profit" })[sensitivityMode])
        refresh()
    end)
    text(results, 397, 89, "Sell-through presets", "GameFontNormal")
    for index, rate in ipairs({ 25, 50, 75, 100 }) do
        local x = 397 + ((index - 1) % 2) * 78
        local y = 113 + math.floor((index - 1) / 2) * 29
        button(results, x, y, 70, rate .. "% sold", function()
            boxes.sellThrough:SetText(tostring(rate))
        end)
    end

    local tryCrafting
    local plan, loadShopping = addon.BuildShoppingPanel(page, function() tryCrafting() end)
    local evidencePanel, drawEvidence = addon.BuildEvidencePanel(page)
    local selected, originalQuote, savedBasis, updating, scenario, outcome, marketItemID
    local duration, depositSource, estimatedUnits = 2, "unknown", nil
    local hours = { "2 hr", "8 hr", "24 hr" }
    local function estimateDeposit(units)
        estimatedUnits = units
        if selected and selected.vendor then
            depositSource = "vendor"
            boxes.deposit:SetCopper(0)
            return
        end
        local amount = marketItemID and units and units >= 1 and addon.EstimateListingDeposit
            and addon.EstimateListingDeposit(marketItemID, selected and selected.outputLink, duration, units)
        depositSource = amount and "client" or "unknown"
        boxes.deposit:SetCopper(amount)
    end
    chooseDuration = function()
        duration = duration % #hours + 1
        depositButton:SetText("Deposit · " .. hours[duration])
        estimateDeposit(tonumber(boxes.quantity:GetText()))
        refresh()
    end
    local evidenceButton = button(results, 397, 167, 148, "How this adds up", function()
        if not scenario then return end
        drawEvidence(selected, scenario, outcome)
        results:Hide()
        evidencePanel:Show()
    end)
    button(evidencePanel, 425, 8, 129, "Back to results", function()
        evidencePanel:Hide()
        results:Show()
    end)
    local showPlan, reset, save, reprice, showQuote, openMarket
    local function matchedPlan(values)
        return selected and values.quantity == selected.quantity
            and values.purchase == math.ceil(selected.purchase)
    end

    refresh = function()
        if updating then return end
        scenario, outcome = nil, nil
        local units = tonumber(boxes.quantity:GetText())
        if (depositSource == "client" or depositSource == "unknown") and units ~= estimatedUnits
            and units and units % 1 == 0 and units >= 1 and units <= 1000000 then estimateDeposit(units) end
        local values, invalid = {}, nil
        for _, field in ipairs(fields) do
            local box = boxes[field[1]]
            local value
            if field[6] then value = box:GetCopper() else value = tonumber(box:GetText()) end
            if not value or value ~= value or value < field[3] or value > field[4]
                or (field[5] and value % 1 ~= 0) then
                invalid = field[2]
                break
            end
            values[field[1]] = value
        end
        showPlan:SetEnabled(not invalid and matchedPlan(values) == true)
        save:SetEnabled(not invalid and (values.sale > 0 or values.purchase > 0))
        reprice:SetEnabled(not invalid and selected and selected.recipe ~= nil or false)
        openMarket:SetEnabled(marketItemID ~= nil)
        evidenceButton:SetEnabled(not invalid)
        if invalid then
            status:SetText("Check " .. invalid .. ".")
            profit:SetText("—")
            roi:SetText("")
            inventory:SetText("")
            threshold:SetText("")
            chartTitle:SetText("Cash by sell-through")
            for _, value in pairs(metricText) do value:SetText("—") end
            plan:Hide()
            evidencePanel:Hide()
            results:Show()
            showPlan:SetText("Shopping list")
            draw(nil)
            sensitivity:Hide()
            return
        end
        if matchedPlan(values) then values.capital = selected.result.investment end
        values.depositSource, values.duration = depositSource, duration
        if savedBasis and values.quantity == savedBasis.quantity and values.purchase == savedBasis.purchase then
            values.capital = savedBasis.capital
        end
        scenario, outcome = values, addon.SimulateSale(values)
        profit:SetText("Modeled profit  " .. money(outcome.profit))
        profit:SetTextColor(tint(outcome.profit))
        roi:SetText(outcome.roi and string.format("%.1f%% return on upfront cash", outcome.roi) or "")
        for key, value in pairs(metricText) do
            value:SetText(outcome[key] and money(outcome[key]) or "—")
        end
        local overWallet = GetMoney and outcome.upfront > GetMoney()
        metricText.upfront:SetTextColor(1, overWallet and 0.5 or 1, overWallet and 0.44 or 1)
        inventory:SetText(string.format("%d sold  •  %d units remain", outcome.sold, outcome.unsold))
        local cashBreakEven = outcome.cashBreakEvenUnits
        threshold:SetText(cashBreakEven and string.format("Cash break-even: %d of %d units (%.1f%%)",
            cashBreakEven, values.quantity, cashBreakEven / values.quantity * 100)
            or "Cash break-even: not reachable at this price")
        chartTitle:SetText("Cash after sales  •  Teal: break-even  •  Gold: your scenario")
        local depositNote = ({ client = "WoW deposit estimate · " .. hours[duration],
            vendor = "Vendor sale · no AH deposit", manual = "Manual deposit · " .. hours[duration],
            unknown = "Deposit unknown. Enter the fee to include it in the totals." })[depositSource]
        if selected and not matchedPlan(values) then
            status:SetText(depositNote .. "  •  Custom volume uses your unit cost.")
            plan:Hide()
            results:Show()
            showPlan:SetText("Shopping list")
        else
            status:SetText(depositNote .. "  •  Unsold stock is valued at your input.")
        end
        local showingSensitivity = sensitivityMode == 1 or sensitivityMode == 2
        sensitivity:SetShown(showingSensitivity == true)
        if showingSensitivity then
            draw(nil)
            local points = {}
            local key = sensitivityMode == 1 and "sale" or "purchase"
            for _, change in ipairs({ -40, -30, -20, -10, 0, 10, 20, 30, 40 }) do
                local sample = {}
                for name, value in pairs(values) do sample[name] = value end
                sample[key] = math.floor(sample[key] * (100 + change) / 100)
                if key == "purchase" and change ~= 0 then sample.capital = nil end
                points[#points + 1] = { value = addon.SimulateSale(sample).profit,
                    label = money(sample[key]), axis = money(sample[key]),
                    detail = string.format("%+d%% from scenario price", change) }
            end
            chartTitle:SetText(sensitivityMode == 1 and "Profit by target sale price" or "Profit by acquisition cost")
            drawSensitivity(points, money, false)
        else
            local showProfit = sensitivityMode == 3
            if showProfit then chartTitle:SetText("Total modeled profit including unsold inventory") end
            draw(values, outcome, showProfit)
        end
        if evidencePanel:IsShown() then drawEvidence(selected, scenario, outcome) end
    end

    local function load(values)
        updating = true
        duration = values.duration or 2
        depositButton:SetText("Deposit · " .. hours[duration])
        local hasDeposit = values.depositSource ~= nil or (values.deposit or 0) > 0
        depositSource = values.depositSource or (hasDeposit and "manual" or "unknown")
        estimatedUnits = values.quantity
        for _, field in ipairs(fields) do
            local value = values[field[1]] or (field[1] == "targetROI" and math.max(0, addon.Assumptions().minimumROI or 0))
            local box = boxes[field[1]]
            if field[6] then
                box:SetCopper(field[1] == "purchase" and math.ceil(value) or math.floor(value))
            else
                box:SetText(tostring(value))
            end
        end
        if not hasDeposit then estimateDeposit(values.quantity) end
        updating = false
        results:Show()
        evidencePanel:Hide()
        plan:Hide()
        showPlan:SetText("Shopping list")
        refresh()
    end

    showPlan = button(inputs, 15, 349, 157, "Shopping list", function(self)
        local show = not plan:IsShown()
        evidencePanel:Hide()
        plan:SetShown(show)
        results:SetShown(not show)
        self:SetText(show and "View results" or "Shopping list")
    end)
    reset = button(inputs, 184, 349, 157, "Reset to quote", function()
        showQuote(originalQuote)
    end)
    button(inputs, 15, 375, 157, "New scenario", function()
        selected = nil
        originalQuote = nil
        savedBasis = nil
        marketItemID = nil
        heading:SetText("Investment calculator")
        source:SetText("Custom scenario  •  Enter your own costs and target price")
        reset:SetEnabled(false)
        load({ quantity = 1, purchase = 0, sale = 0, commission = addon.Assumptions().commission,
            deposit = 0, sellThrough = 100, unsoldValue = 0 })
    end)
    save = button(inputs, 184, 375, 157, "Save to Trade History", function()
        if not scenario then return end
        local record = { name = selected and selected.name or "Custom scenario", quantity = scenario.quantity,
            timestamp = selected and selected.timestamp, output = selected and selected.output,
            sourceQuote = selected and addon.ArchiveQuote(selected) }
        if addon.SaveTradePlan(record, scenario.sale, outcome, scenario) then status:SetText("Scenario saved to Trade History.") end
    end)
    openMarket = button(inputs, 15, 402, 157, "Open in WoW Market", function()
        if not marketItemID then return end
        if not addon.OpenLiveBuy then
            status:SetText("Open the Auction House to search live listings.")
            return
        end
        local opened, message = addon.OpenLiveBuy(marketItemID, selected and selected.outputName, true, true)
        if not opened then status:SetText(message)
        elseif not message then status:SetText("Search prepared. Click Search in WoW’s Buy tab.") end
    end)
    showQuote = function(quote, values)
        selected = quote
        savedBasis = nil
        marketItemID = quote.output
        local target = quote.outputName or quote.name
        heading:SetText(quote.crafts and (quote.name .. "  /  " .. target) or quote.name)
        source:SetText(date("Quote from %Y-%m-%d %H:%M", quote.timestamp)
            .. (quote.vendor and "  •  NPC vendor sale" or "  •  AH asking prices"))

        loadShopping(quote)
        reset:SetEnabled(true)
        load(values or { quantity = quote.quantity, purchase = quote.purchase, sale = quote.sale,
            commission = quote.commission, deposit = 0, sellThrough = 100, unsoldValue = quote.purchase })
    end
    tryCrafting = function()
        if not selected or not selected.recipe or not scenario then return end
        local snapshot = addon.GetSnapshot()
        if not snapshot or snapshot.timestamp ~= selected.timestamp then
            status:SetText("Open a fresh Crafting quote before pricing its intermediates.")
            return
        end
        local recipe = selected.recipe
        local crafts = scenario.quantity / recipe.yield
        if crafts % 1 ~= 0 then
            status:SetText(string.format("Choose a multiple of %d output units.", recipe.yield))
            return
        end
        local recipes, merchants = addon.KnownRecipes(), addon.MerchantPrices()
        local capital, purchases, steps = addon.PlanCraftInputs(snapshot, recipes, merchants, recipe, crafts)
        local baseline = addon.CraftingQuotes(snapshot, {
            quantity = crafts, commission = scenario.commission, exactQuantity = true,
        }, { recipe }, math.huge, merchants)[1]
        if not capital or (baseline.result and baseline.quantity == scenario.quantity and capital >= baseline.result.investment) then
            status:SetText("Known intermediates did not produce a cheaper complete shopping list.")
            return
        end
        local quote = {}
        for key, value in pairs(selected) do quote[key] = value end
        local values = scenario
        quote.crafts, quote.quantity = crafts, scenario.quantity
        quote.purchase, quote.purchases, quote.craftSteps = capital / quote.quantity, purchases, steps
        quote.result = addon.Project(quote.purchase, quote.sale, quote.quantity, quote.commission, capital)
        quote.market = addon.BatchMarket(snapshot, addon.FlipPriceHistory(snapshot.timestamp), quote.output,
            quote.sale, quote.quantity, quote.evidence.low)
        values.purchase = quote.purchase
        showQuote(quote, values)
        showPlan:Click()
        status:SetText("Shopping list now includes cheaper intermediate crafts. Open Craft steps for the order.")
    end
    reprice = button(inputs, 184, 402, 157, "Reprice craft volume", function()
        if not selected or not selected.recipe or not scenario then return end
        local snapshot = addon.GetSnapshot()
        if not snapshot or snapshot.timestamp ~= selected.timestamp then
            status:SetText("Open a fresh Crafting quote to reprice at the current snapshot.")
            return
        end
        local recipe = selected.recipe
        if scenario.quantity % recipe.yield ~= 0 then
            status:SetText(string.format("Choose a multiple of %d output units for this recipe.", recipe.yield))
            return
        end
        local quote = addon.CraftingQuotes(snapshot, {
            quantity = scenario.quantity / recipe.yield, commission = scenario.commission, exactQuantity = true,
        }, { recipe }, math.huge, addon.MerchantPrices())[1]
        if not quote.result or quote.quantity ~= scenario.quantity then
            status:SetText("The snapshot cannot supply that many whole crafts.")
            return
        end
        local values = scenario
        if selected and values.unsoldValue == math.floor(selected.purchase) then values.unsoldValue = quote.purchase end
        values.purchase = quote.purchase
        showQuote(quote, values)
    end)
    for _, field in ipairs(fields) do
        local box = boxes[field[1]]
        if field[1] == "deposit" then
            box:OnChange(function()
                depositSource = "manual"
                refresh()
            end)
        elseif field[6] then box:OnChange(refresh)
        else box:SetScript("OnTextChanged", refresh) end
    end
    source:SetText("Open a Crafting or Flipping quote to load market prices, or enter your own.")
    reset:SetEnabled(false)
    load({ quantity = 1, purchase = 0, sale = 0, commission = addon.Assumptions().commission,
        deposit = 0, sellThrough = 100, unsoldValue = 0 })
    local function populate(quote)
        originalQuote = quote
        showQuote(quote)
    end
    local function openSaved(entry)
        if entry.quote and entry.inputs then
            originalQuote = entry.quote
            showQuote(entry.quote, entry.inputs)
            return
        end
        selected, originalQuote = nil, nil
        marketItemID = entry.itemID
        savedBasis = { quantity = entry.quantity, capital = entry.result.investment,
            purchase = math.ceil(entry.inputs and entry.inputs.purchase or entry.result.investment / entry.quantity) }
        heading:SetText(entry.name)
        source:SetText(date("Saved scenario  •  %Y-%m-%d %H:%M", entry.timestamp))
        reset:SetEnabled(false)
        load(entry.inputs or {
            quantity = entry.quantity, purchase = entry.result.investment / entry.quantity,
            sale = entry.sale, commission = entry.route == "vendor" and 0 or addon.Assumptions().commission,
            deposit = 0, sellThrough = 100, unsoldValue = entry.result.investment / entry.quantity,
        })
    end
    return populate, openSaved
end
