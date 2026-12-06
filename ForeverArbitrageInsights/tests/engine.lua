-- Run from the addon directory with Lua 5.1 or later.
local addon = {}
for _, path in ipairs({ "Profitability.lua", "Categories.lua", "Opportunities.lua", "MaterialPlanning.lua", "Portfolio.lua", "DealBoard.lua", "BagOpportunities.lua" }) do
    assert(loadfile(path))("ForeverArbitrageInsights", addon)
end
addon.ResolveMarketItemName = function(_, name) return name end
time = function() return 1000 end

assert(addon.JoinCopper(2, 15, 43) == 21543)
assert(not addon.JoinCopper(0, 100, 0))
assert(not addon.JoinCopper(0, 0, 0.5))
assert(addon.NetCopper(101, 5) == 95)

local tiers = {
    { size = 5, buyout = 100, listings = 2 },
    { size = 8, buyout = 240, listings = 1 },
}
local plan = {}
local cost, acquired = addon.WholeStackCost(tiers, 11, plan)
assert(cost == 440 and acquired == 18 and #plan == 2)
assert(addon.WholeStackCost(tiers, 19) == nil)

local function listing(name, size, price, stacks)
    return { name = name, units = size * stacks, listings = stacks, stacks = { [size] = { [price] = stacks } } }
end

local snapshot = { timestamp = 1000, ids = { 1, 2, 3 }, items = {
    [1] = listing("Ore", 5, 150, 4),
    [2] = listing("Tin", 5, 120, 4),
    [3] = listing("Bronze", 2, 110, 10),
} }
local opts = { quantity = 10, commission = 5, minimumROI = 0, exactQuantity = true }
local recipe = { name = "Bronze", inputs = { [1] = 1, [2] = 1 }, output = 3, yield = 2 }
local row = addon.CraftingQuotes(snapshot, opts, { recipe }, 10000)[1]
assert(row.quantity == 20 and row.result.investment == 540 and row.result.profit == 505)
local missing = { name = "Missing reagent", inputs = { [4] = 1 }, output = 3, yield = 1 }
assert(not addon.CraftingQuotes(snapshot, opts, { missing }, 10000)[1].result)
local merchant = { [4] = { name = "Spice", merchant = "Grocer", size = 5, copper = 60 } }
local priced = addon.CraftingQuotes(snapshot, opts, { missing }, 10000, merchant)[1]
assert(priced.result.investment == 120 and priced.purchases[1].merchant == "Grocer")
assert(addon.Project(50, 30, 1, 5).profit < 0)
assert(addon.Project(300, 350, 1, 5).profit == 32)
assert(addon.Project(20, 40, 10, 5).roi == addon.Project(20, 40, 20, 5).roi)

C_Item = {IsItemDataCachedByID=function() return true end,GetItemInfo=function(id)
    return "Reagent",nil,nil,nil,nil,nil,nil,id == 1 and 1 or 20,nil,nil,125
end}
local powder = listing("Blinding Powder", 1, 1, 2)
local safe = addon.VendorQuotes({ids={5530,1,2},items={[5530]=powder,[1]=powder,[2]=powder}},opts,1000)
assert(#safe==2 and safe[1].output==1 and safe[1].nonStackable and not safe[2].nonStackable)
C_Item=nil
local market = { timestamp = 1000, ids = { 1 }, items = { [1] = listing("Ore", 1, 30, 12) } }
local prior = { { [1] = { low = 44 } }, { [1] = { low = 45 } }, { [1] = { low = 50000000 } } }
assert(#addon.RecoveryQuotes(market, opts, 10000, { prior[1], prior[2] }) == 0)
local recovery = addon.RecoveryQuotes(market, opts, 10000, prior)[1]
assert(recovery.recovery and recovery.sale == 40 and recovery.quantity == 10)
assert(#addon.FlippingQuotes(market, opts, 10000, prior) == 0)
local ore = {ids={1},items={{name="Copper Ore",stacks={
    [90]={[7200]=1}, [10]={[850]=1}, [30]={[2700]=1}, [250]={[30000]=1}, [500]={[61000]=1}
}}}}
assert(#addon.FlippingQuotes(ore, opts, 20000, {}) == 0)
local gift = {ids={1},items={{name="Wrapped Gift", stacks={[1]={[50000]=2,[1500000]=4,[2000000]=1}}}}}
assert(#addon.FlippingQuotes(gift, opts, 2000000, {{[1]={low=1500000}},{[1]={low=1500000}}}) == 0)
assert(#addon.FlippingQuotes(ore, opts, 20000, {}, true) == 0)
local receipt={timestamp=time(), units=129, copper=129*114}
addon.RecentBagSales=function() return {[1]={receipt}} end
addon.LiquidityWatch=function() return {sales={{time=time(),price=120}}} end
assert(#addon.FlippingQuotes(ore, opts, 20000, {}, true) == 0)
receipt.units,receipt.copper=130,130*114
receipt.timestamp=time()-73*3600
assert(#addon.FlippingQuotes(ore, opts, 20000, {}, true) == 0)
receipt.timestamp=time()
local gap = assert(addon.FlippingQuotes(ore, opts, 20000, {}, true)[1])
assert(gap.overLimit and gap.quantity == 130 and gap.sale == 120 and gap.buyThrough == 3)
assert(gap.result.investment == 10750 and gap.result.profit == 4070 and gap.evidence.listedUnits == 750)
assert(#addon.FlippingQuotes(ore, opts, 10749, {}, true) == 0)
addon.RecentBagSales=nil
addon.LiquidityWatch=nil
local refill = { [1] = { name = "Ore", merchant = "Supplier", size = 1, copper = 20 } }
local npc = addon.MerchantResaleQuotes(market, opts, 10000, prior, refill)[1]
assert(npc.merchantResale and npc.sale == 30 and npc.result.profit > 0)

-- Three small nearby listings must not hide the rest of the available supply.
local varied = {timestamp=1000, ids={1}, items={
    [1]={name="Ore",units=23,listings=4,stacks={[1]={[30]=3},[20]={[620]=1}}}
}}
local deep = addon.MerchantResaleQuotes(varied, opts, 10000, prior, refill)[1]
assert(deep.quantity==10 and deep.evidence.listedUnits==23)
local scenario = addon.SimulateSale({
    quantity = 100, purchase = 10, sale = 20, commission = 5, deposit = 100,
    sellThrough = 50, unsoldValue = 8, targetROI = 50,
})
assert(scenario.cashNet == -100 and scenario.profit == 300 and scenario.cashBreakEvenUnits == 55)
assert(scenario.targetAsk == 26 and scenario.maxAcquisition == 833)
local full = addon.SimulateSale({
    quantity = 10, purchase = 10, sale = 20, commission = 5, deposit = 20, sellThrough = 100, unsoldValue = 0,
})
assert(full.lostDeposit == 0 and full.upfront == 120 and full.cashNet == 90)

local entry = { market = "Test" }
assert(addon.RecordTradePurchase(entry, 10, 1001))
assert(addon.RecordTradeEvent(entry, 3, 420))
assert(addon.RecordTradeEvent(entry, nil, 25))
assert(not addon.RecordTradeEvent(entry, 8, 500))
local remaining, capital, profit = addon.TradeBalance(entry.trade)
assert(remaining == 7 and capital == 701 and profit == 95)
assert(addon.RealizedTimeline({entry}, "Test")[1].value == profit)
local graph = { timestamp = 1000, items = {
    [1] = { name = "Ore", stacks = { [1] = { [5] = 1, [15] = 1 } } },
    [2] = listing("Bar A", 1, 50, 1),
    [3] = listing("Bar B", 1, 60, 1),
} }
local a = { id = 10, name = "Bar A", output = 2, yield = 1, inputs = { [1] = 1 } }
local b = { id = 11, name = "Bar B", output = 3, yield = 1, inputs = { [1] = 1 } }
local cycle = { id = 12, name = "Cycle", output = 1, yield = 1, inputs = { [2] = 1 } }
local target = { id = 13, name = "Alloy", output = 4, yield = 1, inputs = { [2] = 1, [3] = 1 } }
local total, ingredients, steps = addon.PlanCraftInputs(graph, {a, b, cycle}, {}, target, 1)
assert(total == 20 and #ingredients == 1 and ingredients[1].purchased == 2 and #steps == 2)
assert(addon.PlanCraftInputs({items={}}, {a, b, cycle}, {}, target, 1) == nil)
local surplus = { id = 10, name = "Two bars", output = 2, yield = 2, inputs = { [1] = 1 } }
total, ingredients, steps = addon.PlanCraftInputs(graph, {surplus}, {},
    { output = 4, inputs = { [2] = 2 } }, 1)
assert(total == 5 and ingredients[1].purchased == 1 and steps[1].crafts == 1)
local q1 = { name = "Low spend", result = { investment = 10, profit = 15, roi = 150 } }
local q2 = { name = "High profit", result = { investment = 100, profit = 50, roi = 50 } }
local deals = { q1, q2 }
addon.RankDeals(deals, "Profit")
assert(deals[1] == q2)
addon.RankDeals(deals, "ROI")
assert(deals[1] == q1)
addon.RankDeals(deals, "Lowest spend")
assert(deals[1] == q1)
local helmet = { timestamp = 1000, ids = {15175}, items = {
    [15175] = { name = "Potent Helmet", listings = 6, units = 6, stacks = { [1] = { [11000] = 3, [19000] = 3 } } },
} }
local helmetHistory = { { [15175] = { low = 19000 } }, { [15175] = { low = 19500 } } }
assert(#addon.FlippingQuotes(helmet, opts, 50000, helmetHistory) == 0)
addon.LiquidityWatch=function() return {sales={{time=time(),price=19000},{time=time(),price=19000},{time=time(),price=19000}}} end
assert(#addon.FlippingQuotes(helmet, opts, 50000, helmetHistory) == 1)
C_Item = { GetItemInfoInstant = function(id) return id, nil, nil, nil, nil, 4, 2 end }
assert(#addon.FlippingQuotes(helmet, opts, 50000, helmetHistory) == 0)
assert(not addon.CraftingQuotes(snapshot, opts, {recipe}, 10000)[1].result)
C_Item = nil
C_Item = nil
local bag = { [1] = { id = 1, name = "Ore", units = 4, tradable = 4, vendor = 8 } }
local bagMarket = { items = {
    [1] = listing("Ore", 4, 80, 10),
    [2] = listing("Coal", 5, 50, 10),
    [3] = listing("Bar", 5, 250, 10),
} }
local bagRecipe = { name = "Smelt bars", output = 3, yield = 1, inputs = { [1] = 1, [2] = 1 } }
local _, unknown, cold = addon.BagOpportunities(bag, bagMarket, {bagRecipe}, {quantity=4,commission=5},100)
assert(cold.count == 0 and unknown[1].market.label == "Gather scans")
addon.FlipPriceHistory = function() return { { [3]={60,60,low=50} }, { [3]={55,55,low=50} } } end
local function signal(history, batch, target)
    return addon.BatchMarket(bagMarket, history, 3, target or 50, batch, 50).label
end
local supporting = addon.FlipPriceHistory()
assert(signal(supporting, 5) == "Supported")
assert(signal(supporting, 6) == "Watch")
assert(signal({supporting[1], {}, supporting[2]}, 4) == "Watch")
assert(signal(supporting, 4, 100) == "Price risk")
bagMarket.timestamp = time() - 86401
assert(signal(supporting, 4) == "Rescan")
bagMarket.timestamp = nil
local sales, crafts, bagTotals = addon.BagOpportunities(bag, bagMarket, {bagRecipe}, {quantity=4,commission=5},100)
assert(sales[1].payout == 76 and sales[1].vendor == 32)
assert(crafts[1].count == 4 and crafts[1].raw == 76 and crafts[1].payout == 190)
assert(crafts[1].spend == 50 and crafts[1].gain == 64 and crafts[1].needs[1].purchased == 5)
assert(bagTotals.raw == 76 and bagTotals.craft == 140 and bagTotals.gain == 64)
assert(sales[1].forCraft == 4 and sales[1].remainingPayout == 0 and crafts[1].recommended)
local duplicate = { name = "Alternative smelt", output = 3, yield = 1, inputs = { [1] = 1, [2] = 1 } }
local _, alternatives, totals = addon.BagOpportunities(bag, bagMarket, {bagRecipe,duplicate}, {quantity=4,commission=5},100)
assert(#alternatives == 2 and totals.count == 1 and totals.craft == 140)
assert(alternatives[1].recommended and not alternatives[2].recommended)
local leftover, _, partial = addon.BagOpportunities(bag, bagMarket, {bagRecipe}, {quantity=2,commission=5},100)
assert(leftover[1].forCraft == 2 and leftover[1].remainingPayout == 38)
assert(partial.craft == 83 and partial.gain == 7)
assert(#partial.plan == 4)
assert(partial.plan[1].action == "Buy" and partial.plan[1].name == "Coal" and partial.plan[1].units == 5)
assert(partial.plan[1].needed == 2 and partial.plan[1].craftName == "Smelt bars")
assert(partial.plan[1].craftPayout - partial.plan[1].craftSpend - partial.plan[1].rawValue == partial.plan[1].craftGain)
local _, _, strict = addon.BagOpportunities(bag, bagMarket, {bagRecipe}, {quantity=2,commission=5,minimumProfit=8},100)
assert(strict.count == 0)
assert(partial.plan[2].action == "Craft" and partial.plan[2].units == 2)
assert(partial.plan[3].action == "Sell at AH" and partial.plan[3].name == "Bar" and partial.plan[3].units == 2)
assert(partial.plan[4].action == "Sell at AH" and partial.plan[4].name == "Ore" and partial.plan[4].units == 2)
assert(partial.plan[3].copper + partial.plan[4].copper - partial.plan[1].copper == partial.craft)

-- One bound ore (8c vendor) and one tradable ore (19c after cut).
-- A 14c net craft should consume the bound unit and leave the 19c sale intact.
local mixed = { [1]={id=1,name="Ore",units=2,tradable=1,vendor=8} }
local mixedMarket = {items={ [1]=listing("Ore",1,20,5), [3]=listing("Bar",1,15,5) }}
local mixedRecipe = {name="Bar",output=3,yield=1,inputs={[1]=1}}
local _, mixedCrafts, mixedTotals = addon.BagOpportunities(mixed,mixedMarket,{mixedRecipe},{quantity=1,commission=5},0)
assert(mixedCrafts[1].recommended and mixedCrafts[1].raw==8)
assert(mixedTotals.raw==27 and mixedTotals.craft==33 and mixedTotals.gain==6)
assert(addon.Project(11,20,3,0,30).roi==100)
for _, cut in ipairs({0,5,7,12.5,99}) do
    for units=1,8 do
        for cost=1,70 do
            local ask=addon.Project(cost/units,1,units,cut,cost).breakEven
            assert(addon.NetCopper(ask*units,cut)>=cost)
            assert(addon.NetCopper((ask-1)*units,cut)<cost)
        end
    end
end
local _, noBudget = addon.BagOpportunities(bag, bagMarket, {bagRecipe}, {quantity=4,commission=5},49)
assert(#noBudget == 0)
print("Engine checks passed.")
