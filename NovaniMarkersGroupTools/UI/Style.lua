local addonName, ns = ...

local UI = ns.UI

local Style = {}
UI.Style = Style

local WHITE = "Interface\\Buttons\\WHITE8X8"
local MEDIA = "Interface\\AddOns\\" .. addonName .. "\\Media\\"

Style.color = {
    ink = { 0.04, 0.04, 0.04 },
    card = { 0.07, 0.07, 0.07 },
    raised = { 0.16, 0.14, 0.11 },
    line = { 0.62, 0.55, 0.42 },
    gold = { 1.00, 0.82, 0.00 },
    teal = { 1.00, 0.82, 0.00 },
    on = { 0.60, 0.49, 0.00 },
    red = { 0.91, 0.38, 0.32 },
    text = { 0.95, 0.93, 0.87 },
    dim = { 0.62, 0.62, 0.66 },
}

local function nineSlice(frame, file, size, margin, corner, layer, sub)
    local slice = { parts = {} }
    local lo, hi = margin / size, 1 - margin / size
    local cuts = { 0, lo, hi, 1 }
    for row = 1, 3 do
        for col = 1, 3 do
            local part = frame:CreateTexture(nil, layer or "BACKGROUND", nil, sub or 0)
            part:SetTexture(file)
            part:SetTexCoord(cuts[col], cuts[col + 1], cuts[row], cuts[row + 1])
            slice.parts[(row - 1) * 3 + col] = part
        end
    end

    local p = slice.parts
    p[1]:SetPoint("TOPLEFT")
    p[3]:SetPoint("TOPRIGHT")
    p[7]:SetPoint("BOTTOMLEFT")
    p[9]:SetPoint("BOTTOMRIGHT")
    for _, index in ipairs({ 1, 3, 7, 9 }) do p[index]:SetSize(corner, corner) end
    p[2]:SetPoint("TOPLEFT", p[1], "TOPRIGHT")
    p[2]:SetPoint("BOTTOMRIGHT", p[3], "BOTTOMLEFT")
    p[8]:SetPoint("TOPLEFT", p[7], "TOPRIGHT")
    p[8]:SetPoint("BOTTOMRIGHT", p[9], "BOTTOMLEFT")
    p[4]:SetPoint("TOPLEFT", p[1], "BOTTOMLEFT")
    p[4]:SetPoint("BOTTOMRIGHT", p[7], "TOPRIGHT")
    p[6]:SetPoint("TOPLEFT", p[3], "BOTTOMLEFT")
    p[6]:SetPoint("BOTTOMRIGHT", p[9], "TOPRIGHT")
    p[5]:SetPoint("TOPLEFT", p[1], "BOTTOMRIGHT")
    p[5]:SetPoint("BOTTOMRIGHT", p[9], "TOPLEFT")

    function slice:SetShown(shown)
        for _, part in ipairs(self.parts) do part:SetShown(shown) end
    end
    function slice:Show() self:SetShown(true) end
    function slice:Hide() self:SetShown(false) end
    function slice:SetColor(color, alpha)
        for _, part in ipairs(self.parts) do part:SetVertexColor(color[1], color[2], color[3], alpha or 1) end
    end
    return slice
end

Style.kind = "blizzard"

-- Plain textures that answer to the same calls as a nine slice
local function group(parts, color, alpha, paint)
    local art = { parts = parts }
    function art:SetShown(shown)
        for _, part in ipairs(self.parts) do part:SetShown(shown) end
    end
    function art:Show() self:SetShown(true) end
    function art:Hide() self:SetShown(false) end
    function art:SetColor(value, opacity)
        for _, part in ipairs(self.parts) do paint(part, value, opacity or 1) end
    end
    art:SetColor(color, alpha)
    return art
end

local painted = {}

-- Runs now and again whenever the skin changes
function Style.Watch(apply)
    painted[#painted + 1] = apply
    apply()
end

function Style.Repaint()
    for _, apply in ipairs(painted) do apply() end
end

-- One surface that keeps its textures for each skin it has been drawn in
local function surface(color, alpha, build)
    local art = { color = color, alpha = alpha, shown = true }
    local built = {}
    function art:SetShown(shown)
        self.shown = shown and true or false
        self.current:SetShown(self.shown)
    end
    function art:Show() self:SetShown(true) end
    function art:Hide() self:SetShown(false) end
    function art:SetColor(value, opacity)
        self.color, self.alpha = value, opacity or 1
        self.current:SetColor(value, self.alpha)
    end
    Style.Watch(function()
        local wanted = built[Style.kind] or build(art.color, art.alpha)
        built[Style.kind] = wanted
        if art.current and art.current ~= wanted then art.current:Hide() end
        art.current = wanted
        wanted:SetColor(art.color, art.alpha)
        wanted:SetShown(art.shown)
    end)
    return art
end

function Style.Solid(texture, color, alpha)
    Style.Watch(function() texture:SetColorTexture(color[1], color[2], color[3], alpha) end)
end

local function tint(texture, color, alpha)
    texture:SetVertexColor(color[1], color[2], color[3], alpha)
end

local function flatFill(frame, color, alpha, sub, inset)
    local texture = frame:CreateTexture(nil, "BACKGROUND", nil, sub)
    texture:SetPoint("TOPLEFT", inset, -inset)
    texture:SetPoint("BOTTOMRIGHT", -inset, inset)
    texture:SetTexture(WHITE)
    return group({ texture }, color, alpha, tint)
end

local function flatBorder(frame, color, alpha, sub)
    local parts = {}
    for index, side in ipairs({ { "TOPLEFT", "TOPRIGHT" }, { "BOTTOMLEFT", "BOTTOMRIGHT" },
        { "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }) do
        local edge = frame:CreateTexture(nil, "BORDER", nil, sub)
        edge:SetPoint(side[1])
        edge:SetPoint(side[2])
        edge:SetTexture(WHITE)
        if index <= 2 then edge:SetHeight(1) else edge:SetWidth(1) end
        parts[index] = edge
    end
    return group(parts, color, alpha, tint)
end

local function tooltipBorder(frame, color, alpha)
    local edge = CreateFrame("Frame", nil, frame, "BackdropTemplate")
    edge:SetAllPoints()
    edge:SetFrameLevel(frame:GetFrameLevel())
    edge:SetBackdrop({ edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 12 })
    return group({ edge }, color, alpha, function(part, value, opacity)
        part:SetBackdropBorderColor(value[1], value[2], value[3], opacity)
    end)
end

-- ElvUI's own frame template, on a child behind the element so it can be hidden on a skin change
local function template(frame, color)
    local edge = CreateFrame("Frame", nil, frame)
    edge:SetAllPoints()
    edge:SetFrameLevel(math.max(0, frame:GetFrameLevel() - 1))
    if color == Style.color.ink then
        edge:SetTemplate("Transparent")
    else
        edge:SetTemplate("Default", true)
    end
    return group({ edge }, color, 1, function() end)
end

local PANEL_BUTTON = "Interface\\Buttons\\UI-Panel-Button-Up"

-- The red panel button, cut in three so its end caps keep their shape
local function panelButton(frame)
    local parts = {}
    for index, coords in ipairs({ { 0, 0.09375 }, { 0.09375, 0.53125 }, { 0.53125, 0.625 } }) do
        parts[index] = frame:CreateTexture(nil, "BACKGROUND", nil, -4)
        parts[index]:SetTexture(PANEL_BUTTON)
        parts[index]:SetTexCoord(coords[1], coords[2], 0, 0.6875)
    end
    local left, middle, right = parts[1], parts[2], parts[3]
    left:SetPoint("TOPLEFT")
    left:SetPoint("BOTTOMLEFT")
    left:SetWidth(10)
    right:SetPoint("TOPRIGHT")
    right:SetPoint("BOTTOMRIGHT")
    right:SetWidth(10)
    middle:SetPoint("TOPLEFT", left, "TOPRIGHT")
    middle:SetPoint("BOTTOMRIGHT", right, "BOTTOMLEFT")
    return group(parts, Style.color.text, 1, function() end)
end

-- The action bar slot behind an icon
local function actionSlot(frame)
    local back = frame:CreateTexture(nil, "BACKGROUND", nil, -5)
    back:SetPoint("TOPLEFT", 2, -2)
    back:SetPoint("BOTTOMRIGHT", -2, 2)
    back:SetColorTexture(0, 0, 0, 0.6)
    local ring = frame:CreateTexture(nil, "BACKGROUND", nil, -4)
    ring:SetPoint("CENTER")
    ring:SetSize(frame:GetWidth() * 1.7, frame:GetWidth() * 1.7)
    ring:SetTexture("Interface\\Buttons\\UI-Quickslot2")
    return group({ back, ring }, Style.color.text, 1, function() end)
end

local function backdrop(frame, small)
    local edge = CreateFrame("Frame", nil, frame, "BackdropTemplate")
    edge:SetAllPoints()
    edge:SetFrameLevel(math.max(0, frame:GetFrameLevel() - 1))
    local inset = small and 3 or 6
    edge:SetBackdrop({
        bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
        edgeFile = small and "Interface\\Tooltips\\UI-Tooltip-Border" or "Interface\\DialogFrame\\UI-DialogBox-Border",
        tile = true, tileSize = 32, edgeSize = small and 14 or 24,
        insets = { left = inset, right = inset, top = inset, bottom = inset },
    })
    return group({ edge }, Style.color.text, 1, function() end)
end

-- Blizzard's own art. "framed" tells Border that the art already has its edge.
local function blizzardFill(frame, color, alpha, sub)
    frame.framed = true
    if color == Style.color.ink then return backdrop(frame, frame.small) end
    if frame.iconSlot then return actionSlot(frame) end
    if frame:GetObjectType() == "Button" and color == Style.color.raised then
        return panelButton(frame)
    end
    frame.framed = false
    return flatFill(frame, color, alpha, sub, 2)
end

function Style.Fill(frame, color, alpha, sub)
    return surface(color, alpha or 1, function(value, opacity)
        if Style.kind == "elvui" then return template(frame, value) end
        if Style.kind == "blizzard" then return blizzardFill(frame, value, opacity, sub or -4) end
        return flatFill(frame, value, opacity, sub or -4, 0)
    end)
end

function Style.Border(frame, color, alpha, sub)
    return surface(color, alpha or 1, function(value, opacity)
        if Style.kind == "elvui" then return group({}, value, opacity, tint) end
        if Style.kind == "flat" then return flatBorder(frame, value, opacity, sub or -2) end
        if frame.framed then return group({}, value, opacity, tint) end
        return tooltipBorder(frame, value, opacity)
    end)
end

function Style.Pill(frame, color, alpha, height, sub)
    return surface(color, alpha or 1, function(value, opacity)
        if Style.kind ~= "blizzard" then return flatFill(frame, value, opacity, sub or -3, 0) end
        local art = nineSlice(frame, MEDIA .. "pill", 64, 32, height / 2, "BACKGROUND", sub or -3)
        art:SetColor(value, opacity)
        return art
    end)
end

-- The highlight behind the marker in use
function Style.Glow(texture, shape, alpha)
    Style.Watch(function()
        texture:SetTexture(Style.kind == "blizzard" and MEDIA .. shape or WHITE)
        local color = Style.color.teal
        texture:SetVertexColor(color[1], color[2], color[3], alpha)
    end)
end

function Style.Tint(texture, color, alpha)
    if texture.arrow and Style.kind == "elvui" then color = Style.color.gold end
    texture.tint, texture.opacity = color, alpha or 1
    texture:SetVertexColor(color[1], color[2], color[3], texture.opacity)
end

function Style.Icon(parent, name, size, color, layer, sub)
    local texture = parent:CreateTexture(nil, layer or "ARTWORK", nil, sub or 0)
    texture:SetSize(size, size)
    texture:SetTexture(MEDIA .. name)
    Style.Tint(texture, color or Style.color.text)
    Style.Watch(function() Style.Tint(texture, texture.tint, texture.opacity) end)
    return texture
end

-- ElvUI has one arrow texture that it turns to point each way
function Style.Arrow(texture, shape, turn, elvTurn)
    texture.arrow = true
    Style.Watch(function()
        local elvui = Style.kind == "elvui"
        if elvui then
            texture:SetTexture(unpack(ElvUI).Media.Textures.ArrowUp)
            texture:SetRotation(elvTurn)
        elseif Style.kind == "blizzard" then
            texture:SetTexture("Interface\\ChatFrame\\ChatFrameExpandArrow")
            -- Blizzard's arrow points right, a quarter turn back from ElvUI's upward one.
            texture:SetRotation(elvTurn + math.pi / 2)
        else
            texture:SetTexture(MEDIA .. shape)
            texture:SetRotation(turn)
        end
        Style.Tint(texture, texture.tint or Style.color.dim, texture.opacity)
    end)
end

function Style.Font(parent, size, color)
    local text = parent:CreateFontString(nil, "OVERLAY")
    local tint = color or Style.color.text
    Style.Watch(function()
        local font = Style.font or STANDARD_TEXT_FONT
        if not text:SetFont(font, size, "") then text:SetFont(STANDARD_TEXT_FONT, size, "") end
        text:SetTextColor(tint[1], tint[2], tint[3])
    end)
    text:SetShadowOffset(1, -1)
    text:SetShadowColor(0, 0, 0, 0.8)
    text:SetJustifyH("LEFT")
    return text
end

function Style.Tip(widget, title, text, anchor)
    widget:EnableMouse(true)
    widget:HookScript("OnEnter", function(self)
        -- A function places the tooltip itself.
        if type(anchor) == "function" then anchor(self) else GameTooltip:SetOwner(self, anchor or "ANCHOR_LEFT") end
        GameTooltip:SetText(title, 1, 0.82, 0)
        if text then GameTooltip:AddLine(text, 1, 1, 1, true) end
        GameTooltip:Show()
    end)
    widget:HookScript("OnLeave", function() GameTooltip:Hide() end)
end

function Style.IconButton(parent, icon, size, title, text, onClick)
    local button = CreateFrame("Button", nil, parent)
    button:SetSize(size, size)
    local hover = button:CreateTexture(nil, "BACKGROUND")
    hover:SetTexture(MEDIA .. "disc")
    hover:SetAllPoints()
    Style.Tint(hover, Style.color.teal, 0.22)
    Style.Watch(function() Style.Tint(hover, Style.color.teal, 0.22) end)
    hover:Hide()
    button.icon = Style.Icon(button, icon, size * 0.62, Style.color.dim)
    button.icon:SetPoint("CENTER")
    button:SetScript("OnClick", onClick)
    button:SetScript("OnEnter", function()
        hover:Show()
        Style.Tint(button.icon, Style.color.text)
    end)
    button:SetScript("OnLeave", function()
        hover:Hide()
        Style.Tint(button.icon, Style.color.dim)
    end)
    if title then Style.Tip(button, title, text, "ANCHOR_TOP") end
    return button
end

-- Keeps a resize grip out of sight until the mouse is over its window
function Style.HoverGrip(frame, grip)
    local shown = false
    grip:SetAlpha(0)
    frame:HookScript("OnUpdate", function()
        local wanted = frame:IsMouseOver() or grip:GetScript("OnUpdate") ~= nil
        if wanted == shown then return end
        shown = wanted
        UI.Anim.Fade(grip, "grip" .. tostring(grip), grip:GetAlpha(), wanted and 1 or 0, 0.2)
    end)
end
