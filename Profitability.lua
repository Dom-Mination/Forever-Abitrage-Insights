local _, addon = ...

function addon.FormatCopper(value)
    local sign = value < 0 and "−" or ""
    local copper = math.floor(math.abs(value) + 0.5)
    local gold = math.floor(copper / 10000)
    local silver = math.floor(copper / 100) % 100
    local remainder = copper % 100
    if gold > 0 then return string.format("%s%dg %02ds %02dc", sign, gold, silver, remainder) end
    if silver > 0 then return string.format("%s%ds %02dc", sign, silver, remainder) end
    return string.format("%s%dc", sign, remainder)
end

function addon.SplitCopper(value)
    local copper = math.floor(value)
    return math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
end

function addon.JoinCopper(gold, silver, copper)
    if not gold or gold < 0 or gold > 100000 or gold % 1 ~= 0
        or not silver or silver < 0 or silver > 99 or silver % 1 ~= 0
        or not copper or copper < 0 or copper > 99 or copper % 1 ~= 0 then return end
    return gold * 10000 + silver * 100 + copper
end

function addon.NetCopper(gross, commission)
    return math.floor(gross * (100 - commission) / 100 + 0.0000001)
end

-- Validate the boundary against the same whole-copper payout used for profit.
local function minimumAsk(required, units, commission)
    if units == 0 then return end
    if required <= 0 then return 0 end
    local ask = math.ceil(required / (units * (1 - commission / 100)))
    if addon.NetCopper((ask - 1) * units, commission) >= required then return ask - 1 end
    if addon.NetCopper(ask * units, commission) < required then return ask + 1 end
    return ask
end

function addon.FlipBreakEvenPercent(quote)
    local price = math.floor(quote.sale)
    if price <= 0 then return end
    -- Net payout depends on price times units, so the same whole-number
    -- threshold finds the minimum units when the unit price is fixed.
    local units = minimumAsk(quote.result.investment, price, quote.commission)
    if units > quote.quantity then return end
    return 100 * units / quote.quantity, units
end

function addon.FlipBreakEvenText(quote)
    local percent, units = addon.FlipBreakEvenPercent(quote)
    if not percent then return "Unreachable" end
    return string.format("%.1f%% (%d/%d)", percent, units, quote.quantity)
end

function addon.Project(purchase, sale, quantity, commission, capital)
    local investment = capital or math.ceil(purchase * quantity - 0.0000001)
    local profit = addon.NetCopper(math.floor(sale) * quantity, commission) - investment
    local unitProfit = profit / quantity
    return {
        investment = investment,
        unitProfit = unitProfit,
        profit = profit,
        roi = investment > 0 and (profit / investment) * 100 or nil,
        breakEven = minimumAsk(investment, quantity, commission),
    }
end

function addon.SimulateSale(values)
    local cost = values.capital or values.quantity * values.purchase
    local sold = math.floor(values.quantity * values.sellThrough / 100)
    local unsold = values.quantity - sold
    local function salesAndLoss(units)
        local proceeds = addon.NetCopper(units * values.sale, values.commission)
        local loss = math.ceil(values.deposit * ((values.quantity - units) / values.quantity) - 0.0000001)
        return proceeds, loss
    end
    local netSales, lostDeposit = salesAndLoss(sold)
    local inventory = unsold * values.unsoldValue
    local cashNet = netSales - lostDeposit - cost
    local profit = cashNet + inventory
    local atRisk = cost + values.deposit
    local cashBreakEvenUnits
    if salesAndLoss(values.quantity) >= cost then
        local low, high = 0, values.quantity
        while low < high do
            local middle = math.floor((low + high) / 2)
            local proceeds, loss = salesAndLoss(middle)
            if proceeds - loss >= cost then high = middle else low = middle + 1 end
        end
        cashBreakEvenUnits = low
    end
    local targetROI = (values.targetROI or 0) / 100
    local targetProfit = math.ceil(atRisk * targetROI - 0.0000001)
    local targetAsk = minimumAsk(cost + lostDeposit - inventory + targetProfit, sold, values.commission)
    local maxAcquisition = math.floor((netSales - lostDeposit + inventory - targetROI * values.deposit)
        / (1 + targetROI) + 0.0000001)
    return {
        investment = cost,
        upfront = atRisk,
        sold = sold,
        unsold = unsold,
        netSales = netSales,
        lostDeposit = lostDeposit,
        inventory = inventory,
        cashNet = cashNet,
        cashBreakEvenUnits = cashBreakEvenUnits,
        targetAsk = targetAsk,
        maxAcquisition = maxAcquisition >= 0 and maxAcquisition or nil,
        profit = profit,
        roi = atRisk > 0 and profit / atRisk * 100 or nil,
        breakEven = minimumAsk(cost + lostDeposit - inventory, sold, values.commission),
    }
end
