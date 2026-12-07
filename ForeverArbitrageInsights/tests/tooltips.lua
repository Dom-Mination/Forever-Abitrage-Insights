local addon, callback, lines = {}, nil, {}
Enum = { TooltipDataType = { Item = 0 } }
C_TooltipInfo = {}
TooltipDataProcessor = { AddTooltipPostCall = function(_, fn) callback = fn end }
local settings = { commission = 5 }
local snapshot = { timestamp = 1000, items = {
    [765] = { stacks = { [5] = { [100] = 1 } } },
    [118] = { stacks = { [1] = { [90] = 1 } } },
} }
date = os.date
ProfessionsFrame = {}
local owner = { GetParent = function() return ProfessionsFrame end }
GameTooltip = {
    GetOwner = function() return owner end,
    AddDoubleLine = function(_, label, amount) lines[label] = amount end,
    AddLine = function() end,
}
C_Container = { GetContainerItemInfo = function() return { itemID = 765, stackCount = 10 } end }
C_TradeSkillUI = {
    GetRecipeSchematic = function()
        return { outputItemID = 118, quantityMin = 1, reagentSlotSchematics = {
            { dataSlotIndex = 2, quantityRequired = 3, reagents = { { itemID = 765 } } },
        } }
    end,
}
addon.GetSnapshot = function() return snapshot end
addon.Assumptions = function() return settings end
for _, module in ipairs({ "Profitability.lua", "Categories.lua", "BagTooltip.lua" }) do
    assert(loadfile(module))("ForeverArbitrageInsights", addon)
end
local function show(getter, args, data)
    lines = {}
    GameTooltip.info = { getterName = getter, getterArgs = args }
    callback(GameTooltip, data)
end
show("GetRecipeReagentItem", { 1, 2 })
assert(lines["Insights AH low / unit"] == "20c" and lines["At scanned ask ×3"] == "60c")
show("GetRecipeResultItem", { 1 })
assert(lines["Insights AH low / unit"] == "90c")
show("GetItemByID", {765})
assert(lines["Insights AH low / unit"] == "20c")
show("GetBagItem", {0, 1})
assert(lines["Stack net ×10"] == "1s 90c")
C_Item = { GetItemInfoInstant=function() return 765,nil,nil,nil,nil,4,2 end }
show("GetBagItem", {0,1})
assert(lines["Insights AH low / unit"] and not lines["Stack net ×10"])
C_Item = nil
owner = {}
show("GetItemByID", {765})
assert(lines["If selling"] == "Price unavailable")
ItemRefTooltip = {AddDoubleLine=GameTooltip.AddDoubleLine, AddLine=GameTooltip.AddLine}
local linked = "|cff0070dd|Hitem:765:0:0:0|h[Herb]|h|r"
local binding = 2
C_Item = { GetItemInfo=function(link)
    assert(link == linked or link == "item:999")
    return "Item",nil,nil,nil,nil,nil,nil,nil,nil,nil,7,nil,nil,binding
end }
ItemRefTooltip.info = {getterName="GetHyperlink", getterArgs={linked}}
callback(ItemRefTooltip, {id=765})
assert(lines["Insights AH low / unit"]=="20c" and lines["Vendor sell / unit"]=="7c")
assert(lines["If selling"]=="Auction it")
binding = 1
lines = {}
callback(ItemRefTooltip, {id=765})
assert(not lines["Insights AH low / unit"] and lines["Vendor sell / unit"]=="7c")
assert(lines["If selling"]=="Vendor it")
binding = 2
ItemRefTooltip.info.getterArgs={"item:999"}
callback(ItemRefTooltip, {id=999})
assert(lines["Insights AH low / unit"]=="No listing in last scan" and lines["Vendor sell / unit"]=="7c")
GetLootSlotLink = function(slot)
    if slot == 1 then return linked end
    if slot == 2 then return "currency:77" end
end
show("GetLootItem", {1}, {id=765})
assert(lines["Insights AH low / unit"]=="20c" and lines["Vendor sell / unit"]=="7c")
binding=1
show("GetLootItem", {1}, {id=765})
assert(not lines["Insights AH low / unit"] and lines["Vendor sell / unit"]=="7c")
binding=nil
show("GetLootItem", {1}, {id=765})
assert(not lines["Insights AH low / unit"])
binding=2
show("GetLootItem", {2})
assert(not next(lines))
GetInventoryItemLink = function(unit, slot)
    if unit == "player" and slot == 1 then return linked end
end
local soulbound = false
ItemLocation = {CreateFromEquipmentSlot=function(_, slot)
    assert(slot == 1)
    return {IsValid=function() return true end}
end}
C_Item.IsBound = function() return soulbound end
show("GetInventoryItem", {"player",1}, {id=765})
assert(lines["AH replacement / unit"]=="20c" and lines["Vendor sell / unit"]=="7c")
soulbound=true
show("GetInventoryItem", {"player",1}, {id=765})
assert(not lines["AH replacement / unit"] and lines["Vendor sell / unit"]=="7c")
soulbound=false
C_Item.IsBound=nil
show("GetInventoryItem", {"player",1}, {id=765})
assert(not lines["AH replacement / unit"] and lines["Vendor sell / unit"]=="7c")
binding=1
show("GetInventoryItem", {"player",1}, {id=765})
assert(not lines["AH replacement / unit"] and lines["Vendor sell / unit"]=="7c")
show("GetInventoryItem", {"player",2})
assert(not next(lines))
binding=2
snapshot=nil
callback(ItemRefTooltip, {id=999})
assert(lines["Insights AH low / unit"]=="Scan the Auction House first")
settings.bagTooltips = false
lines={}
callback(ItemRefTooltip, {id=999})
assert(not next(lines))
show("GetRecipeReagentItem", {1, 2})
assert(not next(lines))
print("Reagent, crafted output, bag, chat link and generic tooltip checks passed.")
