local _, ns = ...

local UI = ns.UI

local ICON = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_"
local CLEAR_ICON = "Interface\\Buttons\\UI-GroupLoot-Pass-Up"
local ORDER = { 8, 7, 6, 5, 4, 3, 2, 1 }
local PADDING = 4
local HOVER_GROW = 4

-- Unit frame addons hide the default frames, so theirs are looked for first.
local ANCHORS = {
    target = { "ElvUF_Target", "EllesmereUIUnitFrames_Target", "XPerl_Target", "SUFUnittarget", "TargetFrame" },
    focus = { "ElvUF_Focus", "EllesmereUIUnitFrames_Focus", "XPerl_Focus", "SUFUnitfocus", "FocusFrame" },
}
local GAP = 8
-- The default frames have empty space above the artwork.
local ANCHOR_INSET = { TargetFrame = -9, FocusFrame = -9 }

local UNITS = { "target", "focus" }
local bars = {}
local pending

function UI.MarkName(index)
    return _G["RAID_TARGET_" .. index] or ("Marker " .. index)
end

function UI.MarkTexture(index)
    return ICON .. index
end

-- A unit frame addon leaves its frame behind when that frame is turned off; it is then no longer watched.
local function inUse(name)
    local frame = _G[name]
    if not frame then return false end
    if name == "TargetFrame" or name == "FocusFrame" or not UnitWatchRegistered then return true end
    return UnitWatchRegistered(frame)
end

local function findAnchor(unit)
    for _, name in ipairs(ANCHORS[unit]) do
        if inUse(name) then return _G[name], name end
    end
end

-- X-Perl's frame only spans the name plate; the portrait and level box hang off its right side.
local function centreShift(anchor)
    local portrait, level = anchor.portraitFrame, anchor.levelFrame
    local left, right = anchor:GetLeft(), portrait and portrait:GetRight()
    if not (left and right) then return 0 end
    if level and level:IsShown() then right = right + level:GetWidth() - 2 end
    return (right - left - anchor:GetWidth()) / 2
end

local function place(bar)
    local anchor, name = findAnchor(bar.unit)
    if not anchor then return end
    local offset = ns.db.offset[bar.unit]
    local ratio = anchor:GetEffectiveScale() / bar:GetEffectiveScale()
    bar:ClearAllPoints()
    bar:SetPoint("BOTTOM", anchor, "TOP", centreShift(anchor) * ratio + (offset and offset[1] or 0),
        (ANCHOR_INSET[name] or GAP) * ratio + (offset and offset[2] or 0))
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
    local scale = self.bar:GetEffectiveScale()
    ns.db.offset[self.bar.unit] = {
        self.originX + (x - self.startX) / scale,
        self.originY + (y - self.startY) / scale,
    }
    place(self.bar)
end)

local function startDrag(bar)
    if ns.db.settings.locked or InCombatLockdown() or not IsShiftKeyDown() then return end
    local offset = ns.db.offset[bar.unit]
    drag.bar = bar
    drag.originX, drag.originY = offset and offset[1] or 0, offset and offset[2] or 0
    drag.startX, drag.startY = GetCursorPosition()
    GameTooltip:Hide()
    drag:Show()
end

local function resizeIcon(button, grow)
    local from = button.icon:GetWidth()
    local to = button:GetWidth() - 2 + (grow and HOVER_GROW or 0)
    UI.Anim.Tween(button, 0.1, function(progress)
        local size = from + (to - from) * progress
        button.icon:SetSize(size, size)
    end)
end

local function showTooltip(button)
    GameTooltip:SetOwner(button, "ANCHOR_TOP")
    if button.marker then
        GameTooltip:SetText(UI.MarkName(button.marker), 1, 0.82, 0)
        GameTooltip:AddLine("Left-click: Set or remove", 0.7, 0.7, 0.7)
        GameTooltip:AddLine("Right-click: Remove", 0.7, 0.7, 0.7)
    else
        GameTooltip:SetText("Remove marker", 1, 0.82, 0)
    end
    if not ns.db.settings.locked then GameTooltip:AddLine("Shift-drag: Move bar", 0.7, 0.7, 0.7) end
    GameTooltip:Show()
end

local function createButton(bar, marker)
    local button = CreateFrame("Button", nil, bar, "SecureActionButtonTemplate")
    button.marker = marker
    button:RegisterForClicks("AnyUp")
    button:RegisterForDrag("LeftButton")
    button:SetAttribute("useOnKeyDown", false)
    button:SetAttribute("type", "raidtarget")
    button:SetAttribute("unit", bar.unit)
    button:SetAttribute("marker", marker)
    button:SetAttribute("action1", marker and "toggle" or "clear")
    button:SetAttribute("action2", "clear")

    button.glow = button:CreateTexture(nil, "BACKGROUND")
    button.glow:SetPoint("TOPLEFT", -3, 3)
    button.glow:SetPoint("BOTTOMRIGHT", 3, -3)
    UI.Style.Glow(button.glow, "disc", 0.75)
    button.glow:Hide()
    button.pulse = button.glow:CreateAnimationGroup()
    button.pulse:SetLooping("BOUNCE")
    button.fade = button.pulse:CreateAnimation("Alpha")
    button.fade:SetFromAlpha(1)
    button.fade:SetToAlpha(0.35)

    button.icon = button:CreateTexture(nil, "ARTWORK")
    button.icon:SetPoint("CENTER")
    button.icon:SetTexture(marker and UI.MarkTexture(marker) or CLEAR_ICON)

    button:SetScript("OnEnter", function(self)
        resizeIcon(self, true)
        showTooltip(self)
    end)
    button:SetScript("OnLeave", function(self)
        resizeIcon(self, false)
        GameTooltip:Hide()
    end)
    button:SetScript("OnDragStart", function() startDrag(bar) end)
    return button
end

local function updateSelection(bar)
    local current
    if UnitExists(bar.unit) then current = GetRaidTargetIndex(bar.unit) end
    -- A secret value cannot be tested or compared.
    if issecretvalue and issecretvalue(current) then current = nil end
    for _, button in ipairs(bar.buttons) do
        local active = button.marker ~= nil and button.marker == current
        button.glow:SetShown(active)
        if active and UI.Anim.Factor() > 0 then button.pulse:Play() else button.pulse:Stop() end
    end
end

local function createBar(unit)
    local bar = CreateFrame("Frame", "NovaniMarkersGroupToolsBar_" .. unit, UIParent, "SecureHandlerStateTemplate")
    bar.unit = unit
    bar:SetFrameStrata("MEDIUM")
    bar:SetClampedToScreen(true)
    -- Clicks between the buttons would otherwise reach the world and clear the target.
    bar:EnableMouse(true)
    bar:Hide()

    local Style, color = UI.Style, UI.Style.color
    bar.back = { Style.Fill(bar, color.ink, 0.95, -6), Style.Border(bar, color.line, 1, -1) }

    bar.appear = bar:CreateAnimationGroup()
    bar.appearFade = bar.appear:CreateAnimation("Alpha")
    bar.appearFade:SetFromAlpha(0)
    bar.appearFade:SetToAlpha(1)
    bar.appearFade:SetSmoothing("OUT")

    bar.buttons = {}
    for _, marker in ipairs(ORDER) do bar.buttons[#bar.buttons + 1] = createButton(bar, marker) end
    bar.clear = createButton(bar)
    bar.buttons[#bar.buttons + 1] = bar.clear

    bar:HookScript("OnShow", function(self)
        local factor = UI.Anim.Factor()
        if factor > 0 then
            self.appearFade:SetDuration(0.15 * factor)
            self.appear:Play()
        end
        updateSelection(self)
    end)
    bars[unit] = bar
    return bar
end

local function layout(bar)
    local settings = ns.db.settings
    local focus = bar.unit == "focus"
    local size, spacing = focus and settings.focusSize or settings.buttonSize, settings.spacing
    local count = 0
    for _, button in ipairs(bar.buttons) do
        local shown
        if button.marker then shown = ns.db.marks[button.marker] else shown = settings.clearButton end
        button:SetShown(shown)
        button:SetSize(size, size)
        button.icon:SetSize(size - 2, size - 2)
        button.fade:SetDuration(0.8)
        if shown then
            button:ClearAllPoints()
            button:SetPoint("LEFT", bar, "LEFT", PADDING + count * (size + spacing), 0)
            count = count + 1
        end
    end
    bar:SetSize(PADDING * 2 + math.max(1, count) * (size + spacing) - spacing, size + PADDING * 2)
    bar:SetScale(focus and settings.focusScale or settings.scale)
    for _, part in ipairs(bar.back) do part:SetShown(settings.background) end
    return count
end

local function condition(unit)
    local settings = ns.db.settings
    local rules = { "[@" .. unit .. ",noexists] hide" }
    local function hideWhen(test, wanted)
        if wanted then rules[#rules + 1] = "[" .. test .. "] hide" end
    end
    hideWhen("@" .. unit .. ",nodead", not settings.showAlive)
    hideWhen("@" .. unit .. ",dead", not settings.showDead)
    hideWhen("@" .. unit .. ",harm", not settings.showHostile)
    hideWhen("@" .. unit .. ",noharm", not settings.showFriendly)
    hideWhen("nogroup", settings.group == "group")
    hideWhen("nogroup:raid", settings.group == "raid")
    hideWhen("nocombat", settings.combat == "in")
    hideWhen("combat", settings.combat == "out")
    hideWhen("nomod:" .. settings.modifier, settings.modifier ~= "none")
    rules[#rules + 1] = "show"
    return table.concat(rules, "; ")
end

-- The buttons are protected, so changes made in combat wait until it ends.
function UI.UpdateBars()
    if not ns.db then return end
    if InCombatLockdown() then
        pending = true
        return
    end
    pending = false
    for _, unit in ipairs(UNITS) do
        local wanted = ns.db.settings.enabled and ns.db.settings[unit] and findAnchor(unit) ~= nil
        local bar = bars[unit] or (wanted and createBar(unit))
        if bar then
            UnregisterStateDriver(bar, "visibility")
            if wanted and layout(bar) > 0 then
                place(bar)
                RegisterStateDriver(bar, "visibility", condition(unit))
                updateSelection(bar)
            else
                bar:Hide()
            end
        end
    end
end

function UI.HasFocus()
    return findAnchor("focus") ~= nil
end

function UI.ResetPosition()
    wipe(ns.db.offset)
    UI.UpdateBars()
end

local function updateAll()
    for _, bar in pairs(bars) do
        if not InCombatLockdown() then place(bar) end
        updateSelection(bar)
    end
end

ns.RegisterEvent("RAID_TARGET_UPDATE", updateAll)
ns.RegisterEvent("PLAYER_TARGET_CHANGED", updateAll)
ns.RegisterEvent("PLAYER_FOCUS_CHANGED", updateAll)
-- The first update runs during loading, while protected frames can still be set up after a reload in combat.
-- Unit frame addons may build their frames later, so it runs again.
ns.RegisterEvent("PLAYER_LOGIN", UI.UpdateBars)
ns.RegisterEvent("PLAYER_ENTERING_WORLD", function()
    UI.UpdateBars()
    C_Timer.After(1, UI.UpdateBars)
end)
ns.RegisterEvent("PLAYER_REGEN_ENABLED", function()
    if pending then UI.UpdateBars() end
end)
