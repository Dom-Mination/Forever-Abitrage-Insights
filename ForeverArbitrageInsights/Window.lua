local _, addon = ...

local window

local function buildWindow()
    local frame = CreateFrame("Frame", "ForeverArbitrageInsightsWindow", UIParent, "BasicFrameTemplateWithInset")
    local width, height = 980, 600
    frame:SetSize(width, height)
    frame:SetScale(math.min(1, (UIParent:GetWidth() - 32) / width, (UIParent:GetHeight() - 32) / height))
    frame:SetPoint("CENTER")
    frame:SetFrameStrata("DIALOG")
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    frame:SetMovable(true)
    frame:Hide()
    tinsert(UISpecialFrames, frame:GetName())

    local header = CreateFrame("Frame", nil, frame)
    header:SetPoint("TOPLEFT")
    header:SetSize(width - 38, 26)
    header:EnableMouse(true)
    header:RegisterForDrag("LeftButton")
    header:SetScript("OnDragStart", function() frame:StartMoving() end)
    header:SetScript("OnDragStop", function() frame:StopMovingOrSizing() end)
    frame:HookScript("OnHide", function() frame:StopMovingOrSizing() end)

    local title = frame.TitleText or frame.title
    if not title then
        title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        title:SetPoint("TOP", 0, -6)
    end
    title:SetText("Forever Arbitrage Insights")

    local names = { "Calculator", "Bag Opportunities", "Trade History", "Settings", "My Bag Play", "Guide" }
    local pages = {}
    frame.Tabs = {}

    local function selectPage(index)
        for pageIndex, page in ipairs(pages) do
            page:SetShown(pageIndex == index)
        end
        PanelTemplates_SetTab(frame, index)
    end

    for index, name in ipairs(names) do
        local page = CreateFrame("Frame", nil, frame)
        page:SetPoint("TOPLEFT", 0, -64)
        page:SetPoint("BOTTOMRIGHT")
        pages[index] = page

        local tab = CreateFrame("Button", frame:GetName() .. "Tab" .. index, frame, "PanelTabButtonTemplate")
        tab:SetID(index)
        tab:SetText(name)
        PanelTemplates_TabResize(tab, 18)
        if index == 1 then
            tab:SetPoint("TOPLEFT", 20, -32)
        else
            tab:SetPoint("LEFT", frame.Tabs[index - 1], "RIGHT", 4, 0)
        end
        tab:SetScript("OnClick", function(self) selectPage(self:GetID()) end)
        frame.Tabs[index] = tab
    end

    PanelTemplates_SetNumTabs(frame, #names)
    local populate, openSaved = addon.BuildQuoteCalculator(pages[1])
    addon.BuildBagOpportunities(pages[2])
    addon.BuildPortfolio(pages[3], function(entry)
        openSaved(entry)
        selectPage(1)
    end)
    addon.BuildSettings(pages[4])
    addon.BuildBagPlayPage(pages[5], function() selectPage(2) end)
    addon.BuildGuide(pages[6])
    return frame, selectPage, populate
end

local selectPage, populate
local function ensureWindow()
    if not window then window, selectPage, populate = buildWindow() end
end

local function openPage(index)
    ensureWindow()
    local db = addon.Database()
    if not db.welcomeGuideShown then
        selectPage(6)
        window:Show()
        db.welcomeGuideShown = true
        return
    end
    selectPage(index)
    window:Show()
end

function addon.AnalyzeQuote(quote)
    ensureWindow()
    populate(quote)
    openPage(1)
end

function addon.HideTools()
    if window then window:Hide() end
end

function addon.ShowCalculator()
    openPage(1)
end

function addon.ShowBagPlay()
    openPage(5)
end

local blockMonitor = CreateFrame("Frame")
blockMonitor:RegisterEvent("ADDON_ACTION_BLOCKED")
blockMonitor:RegisterEvent("ADDON_ACTION_FORBIDDEN")
blockMonitor:SetScript("OnEvent", function(_, event, source, action)
    if source == "ForeverArbitrageInsights" then
        addon.Database().lastBlockedAction = {
            event = event, action = tostring(action or "unknown"), timestamp = time()
        }
    end
end)

SLASH_FOREVERARBITRAGEINSIGHTS1 = "/fai"
SlashCmdList.FOREVERARBITRAGEINSIGHTS = function(message)
    local command = strtrim(type(message) == "string" and message or ""):lower()
    if command == "blocked" then
        local last = addon.Database().lastBlockedAction
        print(last and string.format("FAI: %s • %s • %s", date("%m/%d %H:%M:%S", last.timestamp), last.event, last.action)
            or "FAI has not recorded a blocked action yet.")
        return
    end
    ensureWindow()
    if command == "guide" then
        openPage(6)
        return
    end
    if window:IsShown() then window:Hide() else addon.ShowBagPlay() end
end
