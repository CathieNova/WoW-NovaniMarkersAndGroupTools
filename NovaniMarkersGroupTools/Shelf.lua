local _, ns = ...

local UI = ns.UI

local CELL, ICON, GAP, PADDING = 34, 24, 4, 10
local HEADING, CONTROL = 18, 24
local GRID = 3 * CELL + 2 * GAP
local TOOL_WIDTH = 110
local STRIP_CELL = 30
local TAB_LONG, TAB_SHORT = 62, 22
local HOVER_GROW = 4
-- World markers are numbered differently from the target icons.
local WORLD_INDEX = { 5, 6, 3, 2, 7, 1, 4, 8 }

local shelf, tab, body, minimize, sections, tools
local layout
local pending

local function hasWorldMarkers()
    return IsRaidMarkerSystemEnabled and IsRaidMarkerSystemEnabled() or false
end
UI.HasWorldMarkers = hasWorldMarkers

local function leads()
    return UnitIsGroupLeader("player") or UnitIsGroupAssistant("player")
end

local updateTools, countdownBlocked

local strip

local OUTWARD = {
    LEFT = { "TOPLEFT", "TOPRIGHT", 8, 0 },
    RIGHT = { "TOPRIGHT", "TOPLEFT", -8, 0 },
    TOP = { "TOP", "BOTTOM", 0, -8 },
    BOTTOM = { "BOTTOM", "TOP", 0, 8 },
}

-- Tooltips sit beyond the panel, toward the middle of the screen, so they never cover it.
local function placeTip(owner, region, edge)
    local point = OUTWARD[edge or ns.db.settings.shelfEdge]
    GameTooltip:SetOwner(owner, "ANCHOR_NONE")
    GameTooltip:ClearAllPoints()
    GameTooltip:SetPoint(point[1], region or body, point[2], point[3], point[4])
end

local function panelTip(owner) placeTip(owner) end
local function tabTip(owner) placeTip(owner, tab) end

local function stripTip(owner) placeTip(owner, strip) end

local function pickCountdown(seconds)
    if seconds > 0 then ns.db.settings.countdown = seconds end
    local reason = countdownBlocked()
    if reason then ns.Print(reason) else C_PartyInfo.DoCountdown(seconds) end
    updateTools()
    UI.RefreshSettings()
end

local function stripButton(seconds)
    local button = CreateFrame("Button", nil, strip, "SecureHandlerClickTemplate")
    button.seconds = seconds
    button:SetSize(STRIP_CELL, STRIP_CELL)
    button:RegisterForClicks("AnyUp")
    button:SetAttribute("_onclick", [=[ self:GetParent():Hide() ]=])
    local color = UI.Style.color
    UI.Style.Fill(button, color.raised, 1)
    UI.Style.Border(button, color.line, 0.9)
    local hover = button:CreateTexture(nil, "HIGHLIGHT")
    hover:SetPoint("TOPLEFT", 3, -3)
    hover:SetPoint("BOTTOMRIGHT", -3, 3)
    UI.Style.Solid(hover, color.teal, 0.25)
    if seconds > 0 then
        button.label = UI.Style.Font(button, 13)
        button.label:SetPoint("CENTER")
        button.label:SetText(seconds)
    else
        UI.Style.Icon(button, "close", 12, color.red):SetPoint("CENTER")
    end
    button:HookScript("OnClick", function() pickCountdown(seconds) end)
    UI.Style.Tip(button, seconds > 0 and seconds .. " second countdown" or "Cancel countdown", nil, stripTip)
    return button
end

-- Covers the screen behind the numbers, so a click anywhere else closes them. Escape clicks it too.
local function createCatcher()
    local catcher = CreateFrame("Button", "NovaniMarkersGroupToolsCountdownCatcher", strip, "SecureHandlerClickTemplate")
    catcher:SetAllPoints(UIParent)
    catcher:SetFrameLevel(1)
    catcher:RegisterForClicks("AnyUp")
    catcher:SetAttribute("_onclick", [=[ self:GetParent():Hide() ]=])
end

-- Secure, so that it opens in combat and the panel's mouse over closing counts it as part of the panel.
local function createStrip(owner)
    strip = CreateFrame("Frame", "NovaniMarkersGroupToolsCountdown", body, "SecureHandlerShowHideTemplate")
    strip:SetFrameStrata("FULLSCREEN_DIALOG")
    strip:SetFrameLevel(10)
    createCatcher()
    strip:SetClampedToScreen(true)
    strip:EnableMouse(true)
    strip:Hide()
    strip.owner = owner
    SecureHandlerSetFrameRef(strip, "panel", body)
    SecureHandlerSetFrameRef(strip, "tab", tab)
    -- Hidden outright so it does not return with the panel. A panel opened by mouse over closes that way again.
    strip:SetAttribute("_onshow", [=[
        self:SetBindingClick(true, "ESCAPE", "NovaniMarkersGroupToolsCountdownCatcher")
    ]=])
    strip:SetAttribute("_onhide", [=[
        self:ClearBindings()
        self:Hide()
        local panel = self:GetFrameRef("panel")
        if panel:IsShown() and panel:GetAttribute("hovering") then
            panel:RegisterAutoHide(0.6)
            panel:AddToAutoHide(self:GetFrameRef("tab"))
            panel:AddToAutoHide(self)
        end
    ]=])
    strip.buttons = {}
    for index, seconds in ipairs({ 5, 7, 10, 12, 15, 20, 30, 0 }) do strip.buttons[index] = stripButton(seconds) end
    strip:HookScript("OnShow", function(self)
        local color = UI.Style.color
        for _, button in ipairs(self.buttons) do
            if button.label then
                local tint = button.seconds == ns.db.settings.countdown and color.gold or color.text
                button.label:SetTextColor(tint[1], tint[2], tint[3])
            end
        end
        UI.Anim.Fade(self, "countdown", 0, 1, 0.15)
    end)

    SecureHandlerSetFrameRef(owner, "strip", strip)
    SecureHandlerSetFrameRef(owner, "panel", body)
    owner:SetAttribute("_onclick", [=[
        if button ~= "RightButton" then return end
        local strip = self:GetFrameRef("strip")
        if strip:IsShown() then
            strip:Hide()
            return
        end
        if not PlayerInGroup() or self:GetAttribute("blocked") then return end
        -- Nothing closes on its own while the numbers are open.
        self:GetFrameRef("panel"):UnregisterAutoHide()
        strip:Show()
    ]=])
end

-- A column beside the panel on the left and right edges, a row under it on the top and over it on the bottom.
local function placeStrip(edge)
    if not strip then return end
    strip:Hide()
    local side = edge == "LEFT" or edge == "RIGHT"
    local length = #strip.buttons * STRIP_CELL
    strip:SetSize(side and STRIP_CELL or length, side and length or STRIP_CELL)

    strip:ClearAllPoints()
    if edge == "LEFT" then
        strip:SetPoint("BOTTOMLEFT", body, "BOTTOMRIGHT", GAP, 0)
    elseif edge == "RIGHT" then
        strip:SetPoint("BOTTOMRIGHT", body, "BOTTOMLEFT", -GAP, 0)
    elseif edge == "TOP" then
        strip:SetPoint("TOP", strip.owner, "BOTTOM", 0, -(PADDING + GAP))
    else
        strip:SetPoint("BOTTOM", strip.owner, "TOP", 0, PADDING + (GRID - GAP) / 2 + GAP + HEADING + GAP)
    end

    for index, button in ipairs(strip.buttons) do
        local step = (index - 1) * STRIP_CELL
        button:ClearAllPoints()
        button:SetPoint("TOPLEFT", side and 0 or step, side and -step or 0)
    end
end

local function leaderBlocked()
    if not IsInGroup() then return "You are not in a group." end
    if not leads() then return "Only the leader or an assistant can do that." end
end

function countdownBlocked()
    if not IsInGroup() then return "You are not in a group." end
    if IsInRaid() and not leads() then return "Only the leader or an assistant can do that." end
end

local TOOLS = {
    { label = "Ready check", tip = "Asks your group whether everyone is ready.",
        blocked = leaderBlocked,
        run = function() C_PartyInfo.DoReadyCheck() end },
    { label = "Role check", tip = "Asks your group to choose their roles.",
        blocked = leaderBlocked,
        run = function() C_PartyInfo.InitiateRolePoll() end },
    { label = "Countdown", tip = "Left-click starts the countdown, right-click picks a length.",
        blocked = countdownBlocked,
        run = function() C_PartyInfo.DoCountdown(ns.db.settings.countdown) end },
    { label = "Roll", tip = "Rolls a number from 1 to 100.",
        blocked = function() end,
        run = function() RandomRoll(1, 100) end },
}
if C_PartyInfo and not C_PartyInfo.InitiateRolePoll then
    TOOLS[2].run = function() InitiateRolePoll() end
end

-- Secure attributes are locked in combat, so a group change then applies when it ends.
local function updateGround()
    local grouped = IsInGroup()
    local locked = InCombatLockdown()
    for _, button in ipairs(sections.world.buttons) do
        if not locked then
            button:SetAttribute("type", grouped and "worldmarker" or nil)
            button.icon:SetDesaturated(not grouped)
            button.icon:SetAlpha(grouped and 1 or 0.35)
        end
    end
end

function updateTools()
    if not tools then return end
    updateGround()
    for _, button in ipairs(tools) do
        local color = button.tool.blocked() and UI.Style.color.dim or UI.Style.color.text
        button.label:SetTextColor(color[1], color[2], color[3])
        if button.tool.label == "Countdown" then
            button.label:SetText("Countdown " .. ns.db.settings.countdown)
            -- Group membership is tested live on click; raid rank can only be passed in out of combat.
            if not InCombatLockdown() then
                button:SetAttribute("blocked", IsInRaid() and countdownBlocked() and true or nil)
            end
        end
    end
end

local function updateMarkers()
    if not body then return end
    local world = hasWorldMarkers()
    for _, button in ipairs(sections.world.buttons) do
        if world and button.world then
            -- The result is secret, so only the widget may read it.
            button.glow:Show()
            button.glow:SetAlphaFromBoolean(IsRaidMarkerActive(button.world), 0.75, 0)
        else
            button.glow:Hide()
        end
    end
end

local function markerButton(parent, texture, title, lines)
    local button = CreateFrame("Button", nil, parent, "SecureActionButtonTemplate")
    button:SetSize(CELL, CELL)
    button:RegisterForClicks("AnyUp")
    button:SetAttribute("useOnKeyDown", false)

    local color = UI.Style.color
    button.iconSlot = true
    UI.Style.Fill(button, color.raised, 1)
    UI.Style.Border(button, color.line, 0.8)
    local hover = button:CreateTexture(nil, "HIGHLIGHT")
    hover:SetPoint("TOPLEFT", 2, -2)
    hover:SetPoint("BOTTOMRIGHT", -2, 2)
    UI.Style.Solid(hover, color.teal, 0.2)

    button.glow = button:CreateTexture(nil, "BACKGROUND", nil, -3)
    button.glow:SetAllPoints()
    UI.Style.Glow(button.glow, "card", 0.75)
    button.glow:Hide()

    button.icon = button:CreateTexture(nil, "ARTWORK")
    button.icon:SetPoint("CENTER")
    button.icon:SetSize(ICON, ICON)
    button.icon:SetTexture(texture)

    button:SetScript("OnEnter", function(self)
        self.icon:SetSize(ICON + HOVER_GROW, ICON + HOVER_GROW)
        panelTip(self)
        GameTooltip:SetText(title, 1, 0.82, 0)
        for _, line in ipairs(lines) do GameTooltip:AddLine(line, 0.7, 0.7, 0.7) end
        if self.grouped and not IsInGroup() then GameTooltip:AddLine("You are not in a group.", 1, 0.3, 0.3) end
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function(self)
        self.icon:SetSize(ICON, ICON)
        GameTooltip:Hide()
    end)
    parent.buttons[#parent.buttons + 1] = button
    return button
end

local function newSection()
    local section = CreateFrame("Frame", nil, body)
    section.buttons = {}
    section.heading = UI.Style.Font(section, 13, UI.Style.color.gold)
    return section
end

local CLEAR = "Interface\\Buttons\\UI-GroupLoot-Pass-Up"

local function buildSections()
    sections = { world = newSection(), tools = newSection() }

    for marker = 8, 1, -1 do
        local world = WORLD_INDEX[marker]
        local ground = markerButton(sections.world, UI.MarkTexture(marker), UI.MarkName(marker),
            { "Left-click: Place or remove on the ground", "Right-click: Remove" })
        ground.world = world
        ground.grouped = true
        ground:SetAttribute("type", "worldmarker")
        ground:SetAttribute("marker", world)
        ground:SetAttribute("action1", "toggle")
        ground:SetAttribute("action2", "clear")
    end

    local ground = markerButton(sections.world, CLEAR, "Remove all ground markers", {})
    ground.grouped = true
    ground:SetAttribute("type", "worldmarker")
    ground:SetAttribute("action", "clear")

    tools = {}
    for index, tool in ipairs(TOOLS) do
        -- Countdown also opens the number strip, which only a secure handler can do in combat.
        local secure = tool.label == "Countdown"
        local button = CreateFrame("Button", nil, sections.tools, secure and "SecureHandlerClickTemplate" or nil)
        button.tool = tool
        button:RegisterForClicks("AnyUp")
        local color = UI.Style.color
        UI.Style.Fill(button, color.raised, 1)
        UI.Style.Border(button, color.line, 0.9)
        local hover = button:CreateTexture(nil, "HIGHLIGHT")
        hover:SetPoint("TOPLEFT", 3, -3)
        hover:SetPoint("BOTTOMRIGHT", -3, 3)
        UI.Style.Solid(hover, color.teal, 0.18)
        button.label = UI.Style.Font(button, 12)
        button.label:SetPoint("CENTER")
        button.label:SetText(tool.label)
        button[secure and "HookScript" or "SetScript"](button, "OnClick", function(self, mouseButton)
            -- Right-click only opens the number strip.
            if secure and mouseButton == "RightButton" then return end
            local reason = self.tool.blocked()
            if reason then ns.Print(reason) else self.tool.run() end
        end)
        UI.Style.Tip(button, tool.label, tool.tip, panelTip)
        tools[index] = button
        sections.tools.buttons[index] = button
        if secure then createStrip(button) end
    end
    UI.Style.Watch(function()
        updateTools()
        updateMarkers()
    end)
end

-- Animations only move what is drawn, so they also run in combat, when the frame itself cannot be moved.
local function slideIn()
    local factor = UI.Anim.Factor()
    if factor == 0 then return end
    local edge = ns.db.settings.shelfEdge
    local x = edge == "LEFT" and 24 or edge == "RIGHT" and -24 or 0
    local y = edge == "BOTTOM" and 24 or edge == "TOP" and -24 or 0
    body.from:SetOffset(-x, -y)
    body.to:SetOffset(x, y)
    body.to:SetDuration(0.14 * factor)
    body.fade:SetDuration(0.14 * factor)
    body.slide:Play()
end

-- A section is a heading and a grid. The heading sits above the grid, or left of it when a label width is given.
local function arrange(section, title, columns, width, height, labelWidth)
    local left = labelWidth or 0
    local top = (title and not labelWidth) and HEADING or 0
    for index, button in ipairs(section.buttons) do
        local column, row = (index - 1) % columns, math.floor((index - 1) / columns)
        -- A button left alone on the last row of a pair takes the whole row.
        local alone = columns == 2 and column == 0 and index == #section.buttons
        button:SetSize(alone and width * 2 + GAP or width, height)
        button:ClearAllPoints()
        button:SetPoint("TOPLEFT", left + column * (width + GAP), -top - row * (height + GAP))
    end
    local rows = math.ceil(#section.buttons / columns)
    section:SetSize(left + columns * (width + GAP) - GAP, top + rows * (height + GAP) - GAP)
    section.heading:SetShown(title ~= nil)
    section.heading:SetText(title or "")
    section.heading:ClearAllPoints()
    if labelWidth then
        section.heading:SetPoint("LEFT")
    else
        section.heading:SetPoint("TOP")
    end
end

local function place(edge, offset)
    local vertical = edge == "LEFT" or edge == "RIGHT"
    shelf:SetSize(vertical and TAB_SHORT or TAB_LONG, vertical and TAB_LONG or TAB_SHORT)
    shelf:ClearAllPoints()
    shelf:SetPoint(edge, UIParent, edge, vertical and 0 or offset, vertical and offset or 0)
    body:ClearAllPoints()
    local opposite = { LEFT = "RIGHT", RIGHT = "LEFT", TOP = "BOTTOM", BOTTOM = "TOP" }
    local x = edge == "LEFT" and 4 or edge == "RIGHT" and -4 or 0
    local y = edge == "BOTTOM" and 4 or edge == "TOP" and -4 or 0
    body:SetPoint(edge, shelf, opposite[edge], x, y)
end

local drag = CreateFrame("Frame")
drag:Hide()

drag:SetScript("OnUpdate", function(self)
    if InCombatLockdown() or not IsMouseButtonDown("LeftButton") then
        self:Hide()
        UI.RefreshSettings()
        return
    end
    local x, y = GetCursorPosition()
    local scale = UIParent:GetEffectiveScale()
    x, y = x / scale, y / scale
    local width, height = UIParent:GetWidth(), UIParent:GetHeight()
    local distance = { LEFT = x, RIGHT = width - x, BOTTOM = y, TOP = height - y }
    local edge = "LEFT"
    for name, value in pairs(distance) do
        if value < distance[edge] then edge = name end
    end
    local vertical = edge == "LEFT" or edge == "RIGHT"
    local offset = math.floor((vertical and y - height / 2 or x - width / 2) / shelf:GetScale() + 0.5)
    local turned = edge ~= ns.db.settings.shelfEdge
    ns.db.settings.shelfEdge, ns.db.shelfOffset = edge, offset
    if turned then layout() end
    place(edge, offset)
end)

local function build()
    shelf = CreateFrame("Frame", "NovaniMarkersGroupToolsShelf", UIParent, "SecureHandlerStateTemplate")
    -- Other interfaces put their action and bag bars above the normal layers.
    shelf:SetFrameStrata("DIALOG")
    shelf:SetClampedToScreen(true)

    body = CreateFrame("Frame", "NovaniMarkersGroupToolsShelfPanel", shelf)
    body:SetClampedToScreen(true)
    body:EnableMouse(true)
    body:Hide()
    local Style, color = UI.Style, UI.Style.color
    Style.Fill(body, color.ink, 1, -6)
    Style.Border(body, color.line, 1, -1)

    body.slide = body:CreateAnimationGroup()
    body.from = body.slide:CreateAnimation("Translation")
    body.from:SetDuration(0)
    body.from:SetOrder(1)
    body.to = body.slide:CreateAnimation("Translation")
    body.to:SetOrder(2)
    body.to:SetSmoothing("OUT")
    body.fade = body.slide:CreateAnimation("Alpha")
    body.fade:SetFromAlpha(0)
    body.fade:SetToAlpha(1)
    body.fade:SetOrder(2)

    tab = CreateFrame("Button", nil, shelf, "SecureHandlerClickTemplate,SecureHandlerEnterLeaveTemplate")
    tab:SetAllPoints()
    tab:RegisterForClicks("AnyUp")
    tab:RegisterForDrag("LeftButton")
    tab.small = true
    Style.Fill(tab, color.ink, 0.96, -6)
    Style.Border(tab, color.line, 1, -1)
    local icon = Style.Icon(tab, "target", 14, color.gold)
    icon:SetPoint("CENTER")
    local hover = tab:CreateTexture(nil, "HIGHLIGHT")
    hover:SetPoint("TOPLEFT", 3, -3)
    hover:SetPoint("BOTTOMRIGHT", -3, 3)
    UI.Style.Solid(hover, color.teal, 0.18)

    SecureHandlerSetFrameRef(tab, "panel", body)
    tab:SetAttribute("_onclick", [=[
        if button ~= "LeftButton" then return end
        local panel = self:GetFrameRef("panel")
        panel:UnregisterAutoHide()
        -- A click on a panel opened by mouse over keeps it open.
        local hovering = panel:IsShown() and panel:GetAttribute("hovering")
        panel:SetAttribute("hovering", false)
        if hovering then return end
        if panel:IsShown() then panel:Hide() else panel:Show() end
    ]=])
    tab:SetAttribute("_onenter", [=[
        local panel = self:GetFrameRef("panel")
        if not self:GetAttribute("hover") or panel:IsShown() then return end
        panel:Show()
        panel:SetAttribute("hovering", true)
        panel:RegisterAutoHide(0.6)
        panel:AddToAutoHide(self)
    ]=])
    tab:HookScript("OnClick", function(_, mouseButton)
        if mouseButton == "RightButton" then UI.ToggleSettings() end
    end)
    tab:HookScript("OnEnter", function(self)
        tabTip(self)
        GameTooltip:SetText(ns.title, 1, 0.82, 0)
        GameTooltip:AddLine("Left-click: Open or close", 0.7, 0.7, 0.7)
        GameTooltip:AddLine("Right-click: Settings", 0.7, 0.7, 0.7)
        if not ns.db.settings.shelfLocked then GameTooltip:AddLine("Drag: Move to any screen edge", 0.7, 0.7, 0.7) end
        GameTooltip:Show()
    end)
    tab:HookScript("OnLeave", function() GameTooltip:Hide() end)
    tab:SetScript("OnDragStart", function()
        if ns.db.settings.shelfLocked or InCombatLockdown() then return end
        GameTooltip:Hide()
        drag:Show()
    end)

    buildSections()

    minimize = CreateFrame("Button", nil, body, "SecureHandlerClickTemplate")
    minimize:SetSize(18, 18)
    minimize:SetFrameLevel(body:GetFrameLevel() + 10)
    minimize:RegisterForClicks("AnyUp")
    local cross = Style.Icon(minimize, "close", 10, color.dim)
    cross:SetPoint("CENTER")
    SecureHandlerSetFrameRef(minimize, "panel", body)
    minimize:SetAttribute("_onclick", [=[
        local panel = self:GetFrameRef("panel")
        panel:UnregisterAutoHide()
        panel:Hide()
    ]=])
    Style.Tip(minimize, "Minimize", "Closes the panel to its tab.", panelTip)

    local since = 0
    body:SetScript("OnUpdate", function(_, elapsed)
        since = since + elapsed
        if since < 0.25 then return end
        since = 0
        updateMarkers()
        updateTools()
    end)
    body:HookScript("OnShow", function()
        ns.db.shelfOpen = true
        updateMarkers()
        updateTools()
        slideIn()
    end)
    body:HookScript("OnHide", function(self)
        -- Hiding the whole interface must not count as closing the shelf.
        if not self:IsShown() then ns.db.shelfOpen = false end
    end)
end

local function put(section, x, y)
    section:ClearAllPoints()
    section:SetPoint("TOPLEFT", x, -y)
end

local function title(section)
    return section == sections.world and "Ground" or "Group"
end

-- Side edges: a narrow tower of three-by-three marker grids over the group buttons.
local function layoutTower(shown)
    local y = CONTROL
    for _, section in ipairs(shown) do
        if section == sections.tools then
            arrange(section, title(section), 1, GRID, 24)
        else
            arrange(section, title(section), 3, CELL, CELL)
        end
        put(section, PADDING, y)
        y = y + section:GetHeight() + PADDING
    end
    return GRID + PADDING * 2, y
end

-- Top and bottom edges: blocks side by side, all the same height.
local function layoutDeck(shown)
    local x, height = PADDING, 0
    for _, section in ipairs(shown) do
        if section == sections.tools then
            arrange(section, title(section), 2, TOOL_WIDTH, (GRID - GAP) / 2)
        else
            arrange(section, title(section), 3, CELL, CELL)
        end
        put(section, x, PADDING)
        x = x + section:GetWidth() + PADDING + GAP * 2
        height = math.max(height, section:GetHeight())
    end
    return x - GAP * 2 - PADDING + CONTROL, height + PADDING * 2
end

function layout()
    local settings = ns.db.settings
    local wanted = {
        { sections.world, settings.shelfWorld and hasWorldMarkers() },
        { sections.tools, settings.shelfTools },
    }
    local shown = {}
    for _, entry in ipairs(wanted) do
        local section, visible = entry[1], entry[2] and true or false
        section:SetShown(visible)
        if visible then shown[#shown + 1] = section end
    end
    if #shown == 0 then return false end

    local edge = settings.shelfEdge
    local width, height
    if edge == "TOP" or edge == "BOTTOM" then
        width, height = layoutDeck(shown)
    else
        width, height = layoutTower(shown)
    end
    body:SetSize(width, height)
    placeStrip(edge)
    minimize:ClearAllPoints()
    local corner = edge == "LEFT" and "TOPLEFT" or "TOPRIGHT"
    minimize:SetPoint(corner, edge == "LEFT" and 4 or -4, -4)
    return true
end

-- The shelf holds protected buttons, so changes made in combat wait until it ends.
function UI.UpdateShelf()
    if not ns.db then return end
    if InCombatLockdown() then
        pending = true
        return
    end
    pending = false
    local settings = ns.db.settings
    if not shelf then
        if not settings.shelf then return end
        build()
    end
    UnregisterStateDriver(shelf, "visibility")
    if not (settings.shelf and layout()) then
        shelf:Hide()
        return
    end
    shelf:SetScale(settings.shelfScale)
    tab:SetAttribute("hover", settings.shelfHover)
    place(settings.shelfEdge, ns.db.shelfOffset)
    RegisterStateDriver(shelf, "visibility", settings.shelfShow == "group" and "[nogroup] hide; show" or "show")
    if ns.db.shelfOpen then body:Show() end
    updateMarkers()
    updateTools()
end

ns.RegisterEvent("PLAYER_LOGIN", UI.UpdateShelf)
ns.RegisterEvent("PLAYER_REGEN_ENABLED", function()
    if pending then UI.UpdateShelf() else updateTools() end
end)
ns.RegisterEvent("GROUP_ROSTER_UPDATE", updateTools)
ns.RegisterEvent("PARTY_LEADER_CHANGED", updateTools)
ns.RegisterEvent("RAID_TARGET_UPDATE", updateMarkers)
