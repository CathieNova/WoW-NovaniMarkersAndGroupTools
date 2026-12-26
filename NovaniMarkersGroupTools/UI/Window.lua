local _, ns = ...

local UI = ns.UI
local Style, Anim = UI.Style, UI.Anim
local color = Style.color

local Window = {}
UI.Window = Window

local HEADER = 56
local RAIL_ROW = 36
Window.HEADER = HEADER

local function savePlace(frame)
    local saved = ns.db.windows[frame.key] or {}
    saved.left, saved.top = frame:GetLeft(), frame:GetTop()
    if frame.min then saved.width, saved.height = frame:GetWidth(), frame:GetHeight() end
    ns.db.windows[frame.key] = saved
end

local function pinTopLeft(frame)
    local left, top = frame:GetLeft(), frame:GetTop()
    if not (left and top) then return end
    frame:ClearAllPoints()
    frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
end

local function addGrip(frame)
    local grip = CreateFrame("Button", nil, frame)
    grip:SetSize(18, 18)
    grip:SetPoint("BOTTOMRIGHT", -3, 3)
    grip:SetFrameLevel(frame:GetFrameLevel() + 20)
    Style.Icon(grip, "grip", 13, color.dim):SetPoint("CENTER")
    local function follow(self)
        if not IsMouseButtonDown("LeftButton") then
            self:SetScript("OnUpdate", nil)
            savePlace(frame)
            return
        end
        local x, y = GetCursorPosition()
        local scale = frame:GetEffectiveScale()
        local width = x / scale - (frame:GetLeft() or 0) + self.dx
        local height = (frame:GetTop() or 0) - y / scale + self.dy
        frame:SetSize(math.max(frame.min[1], math.min(1200, width)), math.max(frame.min[2], math.min(850, height)))
    end
    Style.HoverGrip(frame, grip)
    grip:SetScript("OnMouseDown", function(self, button)
        if button ~= "LeftButton" then return end
        pinTopLeft(frame)
        local x, y = GetCursorPosition()
        local scale = frame:GetEffectiveScale()
        self.dx = (frame:GetRight() or 0) - x / scale
        self.dy = y / scale - (frame:GetBottom() or 0)
        self:SetScript("OnUpdate", follow)
    end)
end

-- The rounded surface every panel of the addon is drawn with
function Window.Surface(frame)
    Style.Fill(frame, color.ink, 0.98, -6)
    Style.Border(frame, color.line, 1, -1)
    local rule = frame:CreateTexture(nil, "ARTWORK")
    rule:SetPoint("TOPLEFT", 10, -HEADER)
    rule:SetPoint("TOPRIGHT", -10, -HEADER)
    rule:SetHeight(1)
    Style.Solid(rule, color.line, 0.8)
end

-- opts: name, key, title, subtitle, width, height, min = { w, h }
function Window.New(opts)
    local frame = CreateFrame("Frame", opts.name, UIParent)
    frame.key = opts.key
    frame.min = opts.min
    frame:SetFrameStrata("DIALOG")
    frame:SetToplevel(true)
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        pinTopLeft(self)
        savePlace(self)
    end)

    local saved = ns.db.windows[opts.key]
    local width, height = opts.width, opts.height
    if opts.min and saved and saved.width then
        -- The resolution or UI scale may have changed since the size was saved.
        width = math.max(opts.min[1], math.min(saved.width, UIParent:GetWidth()))
        height = math.max(opts.min[2], math.min(saved.height, UIParent:GetHeight()))
    end
    frame:SetSize(width, height)
    if saved and saved.left then
        frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", saved.left, saved.top)
    else
        frame:SetPoint("CENTER")
    end

    Window.Surface(frame)
    local emblem = frame:CreateTexture(nil, "ARTWORK")
    emblem:SetTexture("Interface\\AddOns\\NovaniMarkersGroupTools\\Media\\logo")
    emblem:SetSize(36, 36)
    emblem:SetPoint("TOPLEFT", 14, -10)

    frame.title = Style.Font(frame, 18, color.gold)
    frame.title:SetPoint("TOPLEFT", emblem, "TOPRIGHT", 10, -2)
    frame.title:SetText(opts.title)
    local subtitle = Style.Font(frame, 11, color.dim)
    subtitle:SetPoint("TOPLEFT", frame.title, "BOTTOMLEFT", 0, -3)
    subtitle:SetText(opts.subtitle)

    local close = Style.IconButton(frame, "close", 24, "Close", nil, function() frame:Close() end)
    close:SetPoint("TOPRIGHT", -12, -16)

    local open = false
    function frame:IsOpen() return open end

    function frame:Open()
        local from = open and self:IsShown() and self:GetAlpha() or 0
        open = true
        self:Show()
        Anim.Fade(self, "window" .. self.key, from, 1, 0.2)
    end

    function frame:Close()
        if not open then return end
        open = false
        Anim.Fade(self, "window" .. self.key, self:GetAlpha(), 0, 0.15, function() self:Hide() end)
    end

    function frame:Toggle()
        if open then self:Close() else self:Open() end
    end

    -- Escape hides the frame directly; hiding the whole interface leaves it shown
    frame:HookScript("OnHide", function(self)
        UI.CloseMenu()
        self:StopMovingOrSizing()
        if not self:IsShown() then open = false end
    end)
    table.insert(UISpecialFrames, opts.name)

    if opts.min then addGrip(frame) end
    frame:Hide()
    return frame
end

-- The tabs down the left side, with a marker that glides to the chosen one
function Window.Rail(parent, width, tabs, onSelect)
    local rail = CreateFrame("Frame", nil, parent)
    rail:SetPoint("TOPLEFT", 8, -HEADER - 10)
    rail:SetPoint("BOTTOMLEFT", 8, 10)
    rail:SetWidth(width)

    local divider = rail:CreateTexture(nil, "ARTWORK")
    divider:SetPoint("TOPRIGHT", 6, 4)
    divider:SetPoint("BOTTOMRIGHT", 6, 0)
    divider:SetWidth(1)
    Style.Solid(divider, color.line, 0.6)

    local marker = CreateFrame("Frame", nil, rail)
    marker:SetSize(width, RAIL_ROW - 4)
    Style.Fill(marker, color.raised, 1)
    local stripe = marker:CreateTexture(nil, "ARTWORK")
    stripe:SetPoint("TOPLEFT", 2, -7)
    stripe:SetPoint("BOTTOMLEFT", 2, 7)
    stripe:SetWidth(3)
    Style.Solid(stripe, color.teal, 1)
    marker:SetFrameLevel(rail:GetFrameLevel())

    local buttons, at = {}, nil

    function rail:Select(key)
        for index, tab in ipairs(tabs) do
            local button = buttons[tab.key]
            local chosen = tab.key == key
            Style.Tint(button.icon, chosen and color.teal or color.dim)
            button.label:SetTextColor(unpack(chosen and color.text or color.dim))
            if chosen then
                local from, to = at, (index - 1) * RAIL_ROW
                at = to
                Anim.Tween("rail" .. tostring(rail), from and 0.2 or 0, function(progress)
                    marker:ClearAllPoints()
                    marker:SetPoint("TOPLEFT", 0, -Anim.Lerp(from or to, to, progress))
                end)
            end
        end
        self.key = key
        onSelect(key)
    end

    for index, tab in ipairs(tabs) do
        local button = CreateFrame("Button", nil, rail)
        button:SetSize(width, RAIL_ROW - 4)
        button:SetPoint("TOPLEFT", 0, -(index - 1) * RAIL_ROW)
        button:SetFrameLevel(rail:GetFrameLevel() + 2)
        button.icon = Style.Icon(button, tab.icon, 16, color.dim)
        button.icon:SetPoint("LEFT", 12, 0)
        button.label = Style.Font(button, 12, color.dim)
        button.label:SetPoint("LEFT", 36, 0)
        button.label:SetText(tab.label)
        local hover = button:CreateTexture(nil, "HIGHLIGHT")
        hover:SetPoint("TOPLEFT", 3, -3)
        hover:SetPoint("BOTTOMRIGHT", -3, 3)
        hover:SetColorTexture(1, 1, 1, 0.05)
        button:SetScript("OnClick", function() rail:Select(tab.key) end)
        Style.Tip(button, tab.label, tab.tip)
        buttons[tab.key] = button
    end
    Style.Watch(function()
        for key, button in pairs(buttons) do
            local chosen = key == rail.key
            Style.Tint(button.icon, chosen and color.teal or color.dim)
            button.label:SetTextColor(unpack(chosen and color.text or color.dim))
        end
    end)
    return rail
end
