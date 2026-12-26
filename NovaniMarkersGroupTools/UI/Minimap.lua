local _, ns = ...

local UI = ns.UI

local ICON = "Interface\\AddOns\\NovaniMarkersGroupTools\\Media\\logo"
local ICON_SIZE = 18

local button, icon

local function minimapIsSquare()
    if GetMinimapShape then
        local shape = GetMinimapShape()
        if shape and shape ~= "ROUND" then return true end
    end
    return math.abs((Minimap:GetWidth() or 0) - (Minimap:GetHeight() or 0)) > 2
end

local function placeButton(angle)
    -- A button collector that has taken the button over decides where it sits.
    if button:GetParent() ~= Minimap then return end
    local radians = math.rad(tonumber(angle) or 200)
    local cos, sin = math.cos(radians), math.sin(radians)
    local halfWidth = (Minimap:GetWidth() or 140) * 0.5 + 4
    local halfHeight = (Minimap:GetHeight() or 140) * 0.5 + 4

    local x, y
    if minimapIsSquare() then
        -- Slide along the edge of a square minimap instead of a circle.
        local toSide = math.abs(cos) > 0.0001 and halfWidth / math.abs(cos) or math.huge
        local toTop = math.abs(sin) > 0.0001 and halfHeight / math.abs(sin) or math.huge
        local distance = math.min(toSide, toTop)
        x, y = cos * distance, sin * distance
    else
        local radius = math.min(halfWidth, halfHeight)
        x, y = cos * radius, sin * radius
    end
    button:ClearAllPoints()
    button:SetPoint("CENTER", Minimap, "CENTER", x, y)
end

local function cursorAngle()
    local centerX, centerY = Minimap:GetCenter()
    if not (centerX and centerY) then return nil end
    local scale = UIParent:GetEffectiveScale()
    local cursorX, cursorY = GetCursorPosition()
    local angle = math.deg(math.atan2(cursorY / scale - centerY, cursorX / scale - centerX))
    return angle < 0 and angle + 360 or angle
end

local function showTooltip(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetText(ns.title, 1, 0.82, 0)
    GameTooltip:AddLine("Left-click: Enable or disable the bar", 0.7, 0.7, 0.7)
    GameTooltip:AddLine("Right-click: Settings", 0.7, 0.7, 0.7)
    GameTooltip:AddLine("Drag: Move button", 0.7, 0.7, 0.7)
    GameTooltip:Show()
end

local function createButton()
    button = CreateFrame("Button", "NovaniMarkersGroupToolsMinimapButton", Minimap)
    button:SetSize(31, 31)
    button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    button:SetFrameStrata("MEDIUM")
    button:SetFrameLevel((Minimap:GetFrameLevel() or 1) + 8)
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    button:RegisterForDrag("LeftButton")

    -- The ring texture is drawn off-centre in its file, so the layers sit where the ring's opening is.
    local compartment = _G.AddonCompartmentFrame ~= nil
    local function anchorToRing(region)
        region:ClearAllPoints()
        if compartment then
            region:SetPoint("CENTER", button, "CENTER", 0, 0)
        else
            region:SetPoint("CENTER", button, "TOPLEFT", 15.5, -14.5)
        end
    end

    local border = button:CreateTexture(nil, "OVERLAY")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    border:SetPoint("TOPLEFT")
    border:SetSize(compartment and 50 or 53, compartment and 50 or 53)

    local backdrop = button:CreateTexture(nil, "BACKGROUND")
    backdrop:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    backdrop:SetSize(compartment and 24 or 20, compartment and 24 or 20)
    anchorToRing(backdrop)

    icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetTexture(ICON)
    icon:SetSize(ICON_SIZE, ICON_SIZE)
    anchorToRing(icon)

    local mask = button:CreateMaskTexture()
    mask:SetTexture("Interface\\Minimap\\UI-Minimap-Background", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetAllPoints(icon)
    icon:AddMaskTexture(mask)

    button:SetScript("OnClick", function(_, mouseButton)
        if mouseButton == "RightButton" then UI.ToggleSettings() else UI.ToggleBar() end
    end)
    button:SetScript("OnDragStart", function(self)
        GameTooltip:Hide()
        self:SetScript("OnUpdate", function()
            local angle = cursorAngle()
            if angle then
                ns.db.minimap.angle = angle
                placeButton(angle)
            end
        end)
    end)
    button:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
    button:SetScript("OnHide", function(self) self:SetScript("OnUpdate", nil) end)
    button:SetScript("OnEnter", function(self)
        UI.Anim.Tween("minimapHover", 0.12, function(progress)
            local size = icon:GetWidth() + (ICON_SIZE + 3 - icon:GetWidth()) * progress
            icon:SetSize(size, size)
        end)
        showTooltip(self)
    end)
    button:SetScript("OnLeave", function()
        UI.Anim.Tween("minimapHover", 0.12, function(progress)
            local size = icon:GetWidth() + (ICON_SIZE - icon:GetWidth()) * progress
            icon:SetSize(size, size)
        end)
        GameTooltip:Hide()
    end)
end

function UI.UpdateMinimapButton()
    if not ns.db then return end
    if not ns.db.settings.showMinimap then
        if button then button:Hide() end
        return
    end
    if not button then createButton() end
    placeButton(ns.db.minimap.angle)
    button:Show()
end

function NovaniMarkersGroupTools_OnAddonCompartmentClick(_, mouseButton)
    if mouseButton == "RightButton" then UI.ToggleSettings() else UI.ToggleBar() end
end

function NovaniMarkersGroupTools_OnAddonCompartmentEnter(_, menuButton)
    showTooltip(menuButton)
end

function NovaniMarkersGroupTools_OnAddonCompartmentLeave()
    GameTooltip:Hide()
end

ns.RegisterEvent("PLAYER_ENTERING_WORLD", function() C_Timer.After(0, UI.UpdateMinimapButton) end)
ns.RegisterEvent("UI_SCALE_CHANGED", function() C_Timer.After(0, UI.UpdateMinimapButton) end)
