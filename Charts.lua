local _, addon = ...

local amber = { 0.92, 0.69, 0.31 }
local silver = { 0.68, 0.77, 0.86 }

function addon.CreateChart(parent, x, y, width, height, limit)
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetPoint("TOPLEFT", x, -y)
    frame:SetSize(width, height)
    local function label(size)
        local font = frame:CreateFontString(nil, "OVERLAY", size or "GameFontHighlightSmall")
        return font
    end
    local backdrop = frame:CreateTexture(nil, "BACKGROUND")
    backdrop:SetAllPoints()
    backdrop:SetTexture("Interface\\DialogFrame\\UI-DialogBox-Background")
    backdrop:SetVertexColor(0.70, 0.59, 0.50)

    local left, right, bottom, top = 93, width - 19, 34, height - 21
    local guides = {}
    for index = 1, 3 do
        local yOffset = bottom + (index - 1) * (top - bottom) / 2
        local texture = frame:CreateTexture(nil, "BORDER")
        texture:SetSize(right - left, 1)
        texture:SetPoint("BOTTOMLEFT", left, yOffset)
        texture:SetColorTexture(0.62, 0.48, 0.28, 0.28)
        local tick = label()
        tick:SetPoint("RIGHT", texture, "LEFT", -8, 0)
        guides[index] = tick
    end
    local startLabel, endLabel = label(), label()
    startLabel:SetPoint("BOTTOMLEFT", left, 9)
    endLabel:SetPoint("BOTTOMRIGHT", -19, 9)
    local empty = label("GameFontNormal")
    empty:SetPoint("CENTER")

    local marks = {}
    for index = 1, limit do
        local hit = CreateFrame("Button", nil, frame)
        hit:SetSize(19, 19)
        local dot = hit:CreateTexture(nil, "ARTWORK")
        dot:SetSize(7, 7)
        dot:SetPoint("CENTER")
        local line = frame.CreateLine and frame:CreateLine(nil, "ARTWORK")
        local bar = frame:CreateTexture(nil, "ARTWORK")
        hit:SetScript("OnEnter", function(self)
            if not self.point or not GameTooltip then return end
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText(self.point.label or "")
            GameTooltip:AddLine(self.caption, 1, 1, 1)
            if self.point.detail then GameTooltip:AddLine(self.point.detail, 0.81, 0.77, 0.68) end
            GameTooltip:Show()
        end)
        hit:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
        local wick = frame:CreateTexture(nil, "ARTWORK")
        wick:SetColorTexture(0.88, 0.75, 0.54, 1)
        local body = frame:CreateTexture(nil, "ARTWORK")
        body:SetColorTexture(0.31, 0.58, 0.76, 1)
        marks[index] = { wick=wick, body=body, hit = hit, dot = dot, line = line, bar = bar }
    end

    return function(points, format, bars, placeholder, timeAxis)
        local count = math.min(#points, limit)
        local first = #points - count + 1
        local low, high
        for index = first, #points do
            local p = points[index]
            local min, max = p.low or p.value, p.high or p.value
            low, high = math.min(low or min, min), math.max(high or max, max)
        end
        local color = bars and silver or amber
        if low then
            if bars then low = math.min(0, low) end
            if low == high then high = high + math.max(1, math.abs(high) * 0.10) end
        end
        for index, tick in ipairs(guides) do
            tick:SetText(low and format(low + (high - low) * (index - 1) / 2) or "")
        end
        empty:SetText(count == 0 and (placeholder or "No observations in this range.") or "")
        startLabel:SetText(count > 0 and (points[first].axis or "") or "")
        endLabel:SetText(count > 1 and (points[#points].axis or "") or "")

        local priorX, priorY
        for index, mark in ipairs(marks) do
            local point = index <= count and points[first + index - 1]
            mark.hit:SetShown(point ~= false and point ~= nil)
            mark.wick:Hide()
            mark.body:Hide()
            mark.bar:Hide()
            if mark.line then mark.line:Hide() end
            if point then
                local position = count == 1 and 0.5 or (index - 1) / (count - 1)
                if timeAxis and count > 1 then
                    local span = points[#points].timestamp - points[first].timestamp
                    if span > 0 then position = (point.timestamp - points[first].timestamp) / span end
                end
                local px = left + 12 + position * (right - left - 24)
                local py = bottom + (point.value - low) / (high - low) * (top - bottom)
                mark.hit:ClearAllPoints()
                mark.hit:SetPoint("CENTER", frame, "BOTTOMLEFT", px, py)
                mark.hit.point, mark.hit.caption = point, format(point.value)
                mark.dot:SetColorTexture(color[1], color[2], color[3], 1)
                mark.dot:SetShown(not bars)
                if point.q1 then
                    local scale = (top-bottom)/(high-low)
                    local w = math.min(18, (right-left)/count * 0.55)
                    for _, band in ipairs({{mark.wick, point.low, point.high, 2}, {mark.body, point.q1, point.q3, w}}) do
                        band[1]:ClearAllPoints()
                        band[1]:SetPoint("BOTTOM", frame, "BOTTOMLEFT", px, bottom+(band[2]-low)*scale)
                        band[1]:SetSize(band[4], math.max(2,(band[3]-band[2])*scale))
                        band[1]:Show()
                    end
                    mark.dot:SetSize(w+4, 2)
                elseif bars then
                    local size = math.min(55, (right - left) / math.max(1, count) * 0.65)
                    local base = bottom + (0 - low) / (high - low) * (top - bottom)
                    mark.bar:ClearAllPoints()
                    mark.bar:SetPoint("BOTTOM", frame, "BOTTOMLEFT", px, math.min(py, base))
                    mark.bar:SetSize(size, math.max(2, math.abs(py - base)))
                    mark.bar:SetColorTexture(color[1], color[2], color[3], 0.83)
                    mark.bar:Show()
                elseif mark.line and priorX and px > priorX then
                    mark.line:SetStartPoint("BOTTOMLEFT", frame, priorX, priorY)
                    mark.line:SetEndPoint("BOTTOMLEFT", frame, px, py)
                    mark.line:SetThickness(2)
                    mark.line:SetColorTexture(color[1], color[2], color[3], 0.88)
                    mark.line:Show()
                end
                priorX, priorY = px, py
            end
        end
    end
end
