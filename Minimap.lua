local _, addon = ...
local login = CreateFrame("Frame")
login:RegisterEvent("PLAYER_LOGIN")
login:SetScript("OnEvent", function(self)
    self:UnregisterEvent("PLAYER_LOGIN")
    if not Minimap then return end

    local button = CreateFrame("Button", "ForeverArbitrageInsightsMinimapButton", Minimap)
    button:SetSize(32, 32)
    button:SetFrameLevel(Minimap:GetFrameLevel() + 8)
    button:RegisterForClicks("LeftButtonUp")
    button:RegisterForDrag("LeftButton")

    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("CENTER")
    icon:SetSize(20, 20)
    local coins = "Interface\\Icons\\INV_Misc_Coin_01"
    if SetPortraitToTexture then SetPortraitToTexture(icon, coins) else icon:SetTexture(coins) end
    local ring = button:CreateTexture(nil, "OVERLAY")
    ring:SetSize(54, 54)
    ring:SetPoint("TOPLEFT")
    ring:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight", "ADD")

    local db = addon.Database()
    local angle = tonumber(db.minimapAngle) or math.rad(215)
    local function position()
        button:ClearAllPoints()
        button:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * Minimap:GetWidth() / 2,
            math.sin(angle) * Minimap:GetHeight() / 2)
    end
    local function followCursor()
        local cx, cy = Minimap:GetCenter()
        if not cx or not cy then return end
        local x, y = GetCursorPosition()
        local scale = Minimap:GetEffectiveScale()
        local dx, dy = x / scale - cx, y / scale - cy
        if dx == 0 and dy == 0 then return end
        angle = math.atan2 and math.atan2(dy, dx) or math.atan(dy, dx)
        position()
    end
    position()
    Minimap:HookScript("OnSizeChanged", position)
    button:SetScript("OnDragStart", function()
        if GameTooltip then GameTooltip:Hide() end
        button:SetScript("OnUpdate", followCursor)
    end)
    local function finishDrag()
        button:SetScript("OnUpdate", nil)
        db.minimapAngle = angle
    end
    button:SetScript("OnDragStop", finishDrag)
    button:SetScript("OnHide", finishDrag)
    button:SetScript("OnClick", SlashCmdList.FOREVERARBITRAGEINSIGHTS)
    button:SetScript("OnEnter", function()
        GameTooltip:SetOwner(button, "ANCHOR_LEFT")
        GameTooltip:SetText("Forever Arbitrage Insights")
        GameTooltip:AddLine("Click to open or close Insights.", 1, 1, 1)
        GameTooltip:AddLine("Drag to move around the minimap.", 0.85, 0.82, 0.75)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)
end)
