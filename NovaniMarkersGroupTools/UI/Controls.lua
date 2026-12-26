local _, ns = ...

local UI = ns.UI
local Style, Anim = UI.Style, UI.Anim
local color = Style.color

local Controls = {}
UI.Controls = Controls

function Controls.Button(parent, width, text, onClick)
    local button = CreateFrame("Button", nil, parent)
    button:SetSize(width, 30)
    Style.Fill(button, color.raised, 1)
    Style.Border(button, color.line, 0.9)
    local hover = button:CreateTexture(nil, "HIGHLIGHT")
    hover:SetPoint("TOPLEFT", 3, -3)
    hover:SetPoint("BOTTOMRIGHT", -3, 3)
    hover:SetColorTexture(1, 1, 1, 0.08)
    local label = Style.Font(button, 12)
    label:SetPoint("CENTER")
    label:SetText(text)
    function button:SetText(value) label:SetText(value) end
    button:SetScript("OnClick", onClick)
    return button
end

-- The name of a setting with its explanation under it
local function caption(row, label, tip, room)
    local title = Style.Font(row, 12)
    title:SetPoint("TOPLEFT", 6, -4)
    title:SetPoint("TOPRIGHT", -room, -4)
    title:SetWordWrap(false)
    title:SetText(label)
    local detail = Style.Font(row, 10, color.dim)
    detail:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -3)
    detail:SetPoint("TOPRIGHT", title, "BOTTOMRIGHT", 0, -3)
    detail:SetWordWrap(false)
    detail:SetText(tip)
end

local function arrows(box, move)
    local left = Style.IconButton(box, "left", 22, nil, nil, function() move(-1) end)
    left:SetPoint("LEFT", 1, 0)
    Style.Arrow(left.icon, "left", 0, math.pi / 2)
    local right = Style.IconButton(box, "right", 22, nil, nil, function() move(1) end)
    right:SetPoint("RIGHT", -1, 0)
    Style.Arrow(right.icon, "right", 0, -math.pi / 2)
end

-- ElvUI and Blizzard show on/off settings as a checkbox
local function checkbox(row, elvui)
    local check = CreateFrame("Frame", nil, row)
    check:SetPoint("RIGHT", -6, 0)
    check.mark = check:CreateTexture(nil, "OVERLAY")
    if elvui then
        check:SetSize(18, 18)
        check:SetTemplate("Default")
        check.mark:SetPoint("TOPLEFT", 1, -1)
        check.mark:SetPoint("BOTTOMRIGHT", -1, 1)
        check.mark:SetTexture(unpack(ElvUI).Media.Textures.Melli)
        check.mark:SetVertexColor(1, 0.82, 0, 0.8)
    else
        check:SetSize(26, 26)
        local box = check:CreateTexture(nil, "ARTWORK")
        box:SetAllPoints()
        box:SetTexture("Interface\\Buttons\\UI-CheckBox-Up")
        check.mark:SetAllPoints()
        check.mark:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
    end
    return check
end

-- A labelled on/off switch across the full width of its row
function Controls.Switch(parent, width, label, tip, get, set)
    local row = CreateFrame("Button", nil, parent)
    row:SetSize(width, 38)
    local hover = row:CreateTexture(nil, "HIGHLIGHT")
    hover:SetAllPoints()
    hover:SetColorTexture(1, 1, 1, 0.04)
    caption(row, label, tip, 48)

    local track = CreateFrame("Frame", nil, row)
    track:SetSize(34, 18)
    track:SetPoint("RIGHT", -6, 0)
    local fill = Style.Pill(track, color.raised, 1, 18)
    local knob = Style.Icon(track, "disc", 14, color.text, "OVERLAY")

    local at
    local checks = {}
    local function draw(glide)
        local on = get() and true or false
        local kind = Style.kind
        if kind ~= "flat" and not checks[kind] then checks[kind] = checkbox(row, kind == "elvui") end
        for name, check in pairs(checks) do
            check:SetShown(name == kind)
            check.mark:SetShown(on)
        end
        track:SetShown(kind == "flat")
        fill:SetColor(on and color.on or color.raised, 1)
        Style.Tint(knob, on and color.text or color.dim)
        local from, to = at or 0, on and 18 or 2
        at = to
        Anim.Tween("switch" .. tostring(row), glide and 0.15 or 0, function(progress)
            knob:ClearAllPoints()
            knob:SetPoint("LEFT", Anim.Lerp(from, to, progress), 0)
        end)
    end

    row.Sync = function() draw(false) end
    Style.Watch(function() draw(false) end)
    row:SetScript("OnClick", function()
        set(not get())
        draw(true)
    end)
    return row
end

local function numeric(options)
    for _, option in ipairs(options) do
        if not tostring(option.text):match("^[%d%.]+%s*%%?%s*%a*$") then return false end
    end
    return true
end

-- A labelled value in a box at the end of the row
function Controls.Choice(parent, width, label, tip, options, get, set)
    local row = CreateFrame("Frame", nil, parent)
    row:SetSize(width, 38)
    caption(row, label, tip, 164)

    local box = CreateFrame("Frame", nil, row)
    box:SetSize(150, 24)
    box:SetPoint("RIGHT", -6, 0)
    Style.Fill(box, color.card, 1)
    Style.Border(box, color.line, 0.7)
    local value = Style.Font(box, 12)
    value:SetPoint("CENTER")

    local function index()
        local current = get()
        for position, option in ipairs(options) do
            if option.value == current then return position end
        end
        if type(current) ~= "number" then return 1 end
        local best = 1
        for position, option in ipairs(options) do
            if math.abs(option.value - current) < math.abs(options[best].value - current) then best = position end
        end
        return best
    end

    function row.Sync()
        value:SetText(options[index()].text)
    end
    local function move(direction)
        local position = math.max(1, math.min(#options, index() + direction))
        set(options[position].value)
        row.Sync()
    end

    if numeric(options) then
        arrows(box, move)
    else
        local open = CreateFrame("Button", nil, box)
        open:SetAllPoints()
        open:SetScript("OnClick", function()
            Controls.Menu(options, function(chosen)
                set(chosen)
                row.Sync()
            end, box, options[index()].value)
        end)
        local hover = open:CreateTexture(nil, "HIGHLIGHT")
        hover:SetAllPoints()
        Style.Solid(hover, color.teal, 0.12)
        local chevron = open:CreateTexture(nil, "OVERLAY")
        chevron:SetSize(14, 14)
        chevron:SetPoint("RIGHT", -6, 0)
        Style.Tint(chevron, color.dim)
        Style.Arrow(chevron, "right", -math.pi / 2, math.pi)
        value:ClearAllPoints()
        value:SetPoint("LEFT", 10, 0)
        value:SetPoint("RIGHT", -24, 0)
        value:SetJustifyH("LEFT")
        value:SetWordWrap(false)
    end
    row.Sync()
    return row
end

-- A scrolling area with a slim bar outside its right edge. Add children to .content, then call Update.
function Controls.Scroller(parent)
    local scroller = {}
    local frame = CreateFrame("ScrollFrame", nil, parent)
    local content = CreateFrame("Frame", nil, frame)
    content:SetSize(1, 1)
    frame:SetScrollChild(content)
    scroller.frame, scroller.content = frame, content

    local track = CreateFrame("Button", nil, frame:GetParent())
    track:SetWidth(5)
    track:SetPoint("TOPLEFT", frame, "TOPRIGHT", 6, 0)
    track:SetPoint("BOTTOMLEFT", frame, "BOTTOMRIGHT", 6, 0)
    Style.Pill(track, color.ink, 1, 5)
    local thumb = CreateFrame("Frame", nil, track)
    thumb:SetWidth(5)
    Style.Pill(thumb, color.line, 1, 5, -1)

    local offset = 0
    local function range()
        return math.max(0, (content:GetHeight() or 0) - (frame:GetHeight() or 0))
    end

    function scroller:Set(value)
        local most = range()
        offset = math.max(0, math.min(most, value))
        frame:SetVerticalScroll(offset)
        track:SetShown(most > 0)
        if most > 0 then
            local height = frame:GetHeight()
            local size = math.max(24, height * height / content:GetHeight())
            thumb:SetHeight(size)
            thumb:ClearAllPoints()
            thumb:SetPoint("TOP", 0, -(height - size) * offset / most)
        end
    end

    function scroller:Update() self:Set(offset) end

    frame:EnableMouseWheel(true)
    frame:SetScript("OnMouseWheel", function(_, delta) scroller:Set(offset - delta * 44) end)
    frame:HookScript("OnSizeChanged", function(_, width)
        content:SetWidth(width)
        scroller:Update()
    end)

    local function follow(self)
        if not IsMouseButtonDown("LeftButton") then
            self:SetScript("OnUpdate", nil)
            return
        end
        local _, y = GetCursorPosition()
        local share = ((frame:GetTop() or 0) - y / frame:GetEffectiveScale()) / math.max(1, frame:GetHeight())
        scroller:Set(share * (content:GetHeight() or 0) - frame:GetHeight() / 2)
    end
    track:SetScript("OnMouseDown", function(self) self:SetScript("OnUpdate", follow) end)
    return scroller
end

local catcher, menu
local entries = {}

local function createMenu()
    catcher = CreateFrame("Button", "NovaniMarkersGroupToolsMenu", UIParent)
    catcher:SetAllPoints(UIParent)
    catcher:SetFrameStrata("FULLSCREEN_DIALOG")
    catcher:RegisterForClicks("AnyUp")
    catcher:SetScript("OnClick", catcher.Hide)
    catcher:Hide()
    table.insert(UISpecialFrames, "NovaniMarkersGroupToolsMenu")
    menu = CreateFrame("Frame", nil, catcher)
    menu:SetClampedToScreen(true)
    menu:EnableMouse(true)
    Style.Fill(menu, color.ink, 0.98, -6)
    Style.Border(menu, color.line, 1, -1)
end

-- A small menu at the cursor
function Controls.Menu(options, onPick, anchor, selected)
    if not catcher then createMenu() end
    local room = anchor and math.max(anchor:GetWidth(), 120) or 180
    for index, option in ipairs(options) do
        local entry = entries[index]
        if not entry then
            entry = CreateFrame("Button", nil, menu)
            entry:SetHeight(24)
            entry:SetPoint("TOPLEFT", 6, -6 - (index - 1) * 24)
            local hover = entry:CreateTexture(nil, "HIGHLIGHT")
            hover:SetAllPoints()
            Style.Solid(hover, color.teal, 0.2)
            entry.icon = entry:CreateTexture(nil, "ARTWORK")
            entry.icon:SetSize(17, 17)
            entry.icon:SetPoint("LEFT", 6, 0)
            entry.label = Style.Font(entry, 12)
            entries[index] = entry
        end
        entry.icon:SetShown(option.icon ~= nil)
        if option.icon then
            entry.icon:SetTexture(option.icon)
            entry.icon:SetTexCoord(unpack(option.coords or { 0, 1, 0, 1 }))
        end
        entry:SetWidth(room - 12)
        entry.label:ClearAllPoints()
        entry.label:SetPoint("LEFT", option.icon and 30 or 8, 0)
        entry.label:SetText(option.text)
        local chosen = selected ~= nil and option.value == selected
        entry.label:SetTextColor(chosen and color.teal[1] or color.text[1], chosen and color.teal[2] or color.text[2], chosen and color.teal[3] or color.text[3])
        entry:SetScript("OnClick", function()
            catcher:Hide()
            onPick(option.value)
        end)
        entry:Show()
    end
    for index = #options + 1, #entries do entries[index]:Hide() end
    menu:SetSize(room, #options * 24 + 12)
    menu:ClearAllPoints()
    if anchor then
        menu:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -2)
    else
        local x, y = GetCursorPosition()
        local scale = UIParent:GetEffectiveScale()
        menu:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / scale, y / scale)
    end
    catcher:Show()
    Anim.Fade(menu, "menu", 0, 1, 0.12)
end

function UI.CloseMenu()
    if catcher then catcher:Hide() end
end

-- A number moved one step at a time; Shift moves ten
function Controls.Stepper(parent, width, label, tip, get, set)
    local row = CreateFrame("Frame", nil, parent)
    row:SetSize(width, 38)
    caption(row, label, tip, 164)

    local box = CreateFrame("Frame", nil, row)
    box:SetSize(150, 24)
    box:SetPoint("RIGHT", -6, 0)
    Style.Fill(box, color.card, 1)
    Style.Border(box, color.line, 0.7)
    local value = Style.Font(box, 12)
    value:SetPoint("CENTER")

    function row.Sync()
        value:SetText(get() .. " px")
    end
    local function move(direction)
        set(get() + direction * (IsShiftKeyDown() and 10 or 1))
        row.Sync()
    end
    arrows(box, move)
    row.Sync()
    return row
end
