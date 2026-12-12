local _, addon = ...
local events = CreateFrame("Frame")
local generation = 0
local gatheringRecipes = {
    Mining = { 2657, 3304, 2659, 2658, 3307, 3308, 3569, 10097, 10098, 16153, 14891, 22967,
        1230161, 1262975, 1263071, 1249637, 1306126 },
    Herbalism = { 1229705, 1262980, 1263070 },
    Fishing = { 1229745, 1262990, 1262998 },
}

local function catalog()
    local db = addon.Database()
    db.recipeCatalog = db.recipeCatalog or {}
    local _, build = GetBuildInfo()
    local key = UnitGUID("player")
    if not key then return {}, build end
    db.recipeCatalog[key] = db.recipeCatalog[key] or {}
    return db.recipeCatalog[key], build
end

local function readRecipe(api, id, build, profession, known)
    local info = api.GetRecipeInfo(id)
    if not known and info and info.learned == false then return false end
    if not known and not (info and info.learned) then return end
    local name = info and info.name or (C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(id))
    local recipe = { id = id, name = name or ("Recipe #" .. id), build = build, profession = profession }
    local schematic = api.GetRecipeSchematic(id, false)
    if not schematic then
        recipe.issue = "Open profession to price"
        return recipe
    end
    if schematic.outputItemID and schematic.outputItemID > 0
        and schematic.quantityMin and schematic.quantityMin > 0 then
        recipe.output, recipe.yield = schematic.outputItemID, schematic.quantityMin
    end
    recipe.inputs = {}
    local slots = schematic.reagentSlotSchematics
    local basic = Enum and Enum.CraftingReagentType and Enum.CraftingReagentType.Basic
    if not slots then
        recipe.issue = "Reagents unavailable"
        return recipe
    end
    for _, slot in ipairs(slots) do
        if slot.required or slot.reagentType == basic then
            local options = slot.reagents
            local itemID = options and options[1] and options[1].itemID
            if not itemID or itemID <= 0 or #options ~= 1 or not slot.quantityRequired or slot.quantityRequired <= 0 then
                recipe.issue = "Unsupported reagent slot"
                return recipe
            end
            recipe.inputs[itemID] = (recipe.inputs[itemID] or 0) + slot.quantityRequired
        end
    end
    if not next(recipe.inputs) then recipe.issue = "No priced reagent slots" end
    return recipe
end

function addon.KnownRecipes()
    local records, build = catalog()
    local api = C_TradeSkillUI
    local known = C_SpellBook and C_SpellBook.IsSpellKnown or IsSpellKnown
    if known and api and api.GetRecipeInfo and api.GetRecipeSchematic then
        for profession, spells in pairs(gatheringRecipes) do
            for _, id in ipairs(spells) do
                if known(id) and (not records[id] or records[id].build ~= build or records[id].issue) then
                    records[id] = readRecipe(api, id, build, profession, true)
                end
            end
        end
    end
    local current, stale = {}, 0
    for _, recipe in pairs(records) do
        if recipe.build == build then current[#current + 1] = recipe else stale = stale + 1 end
    end
    return current, stale
end

local function capture()
    local api = C_TradeSkillUI
    if not api or not api.GetRecipeInfo or not api.GetRecipeSchematic
        or not (ProfessionsFrame and ProfessionsFrame:IsVisible()) then return end
    if (api.IsTradeSkillLinked and api.IsTradeSkillLinked())
        or (api.IsTradeSkillGuild and api.IsTradeSkillGuild())
        or (api.IsNPCCrafting and api.IsNPCCrafting()) then return end
    local ids = api.GetAllRecipeIDs and api.GetAllRecipeIDs()
    if (not ids or #ids == 0) and api.GetFilteredRecipeIDs then ids = api.GetFilteredRecipeIDs() end
    if not ids then return end
    local profession = api.GetBaseProfessionInfo and api.GetBaseProfessionInfo()
    local records, build = catalog()
    local token = generation
    local first = 1
    local function batch()
        if token ~= generation or not ProfessionsFrame:IsVisible() then return end
        local last = math.min(first + 39, #ids)
        for index = first, last do
            local id = ids[index]
            local record = readRecipe(api, id, build, profession and profession.professionName)
            if record == false then
                records[id] = nil
            elseif record and (not record.issue or not records[id] or records[id].build ~= build or records[id].issue) then
                records[id] = record
            end
        end
        first = last + 1
        if first <= #ids then C_Timer.After(0, batch) end
    end
    batch()
end

for _, event in ipairs({ "TRADE_SKILL_SHOW", "TRADE_SKILL_LIST_UPDATE", "TRADE_SKILL_DATA_SOURCE_CHANGED", "TRADE_SKILL_CLOSE" }) do
    events:RegisterEvent(event)
end
events:SetScript("OnEvent", function(_, event)
    generation = generation + 1
    local token = generation
    if event ~= "TRADE_SKILL_CLOSE" then
        C_Timer.After(0.25, function()
            if token == generation then capture() end
        end)
    end
end)
