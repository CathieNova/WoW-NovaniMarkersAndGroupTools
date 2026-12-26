local _, ns = ...

local UI = ns.UI
local Style, Controls = UI.Style, UI.Controls

local MAX_OFFSET = 2000
local ROW_WIDTH = 400

local noticed

local function apply()
    if not InCombatLockdown() then
        noticed = false
    elseif not noticed then
        noticed = true
        ns.Print("Changes apply after combat.")
    end
    UI.Skins.Apply()
    UI.UpdateBars()
    UI.UpdateShelf()
    UI.UpdateGroupPanel()
    UI.UpdateMinimapButton()
end

local function section(text, note)
    return { section = text, note = note }
end

local function switch(label, key, tip)
    return { label = label, tip = tip,
        get = function() return ns.db.settings[key] end,
        set = function(value)
            ns.db.settings[key] = value
            apply()
        end }
end

local function choice(label, key, tip, options)
    local row = switch(label, key, tip)
    row.options = options
    return row
end

local function offset(label, tip, unit, axis)
    local function read()
        local saved = ns.db.offset[unit]
        return math.floor((saved and saved[axis] or 0) + 0.5)
    end
    return { label = label, tip = tip, stepper = true, get = read,
        set = function(value)
            local saved = ns.db.offset[unit] or { 0, 0 }
            saved[axis] = math.max(-MAX_OFFSET, math.min(MAX_OFFSET, value))
            ns.db.offset[unit] = saved
            apply()
        end }
end

local function values(list, format)
    local options = {}
    for _, value in ipairs(list) do options[#options + 1] = { value = value, text = format(value) } end
    return options
end

local function pixels(value) return value .. " px" end
local function percent(value) return math.floor(value * 100 + 0.5) .. "%" end

local GROUPS = {
    { value = "any", text = "Any" },
    { value = "group", text = "Party or raid" },
    { value = "raid", text = "Raid only" },
}
local COMBAT = {
    { value = "any", text = "Any" },
    { value = "in", text = "In combat" },
    { value = "out", text = "Out of combat" },
}
local MODIFIERS = {
    { value = "none", text = "None" },
    { value = "ctrl", text = "Ctrl" },
    { value = "alt", text = "Alt" },
    { value = "shift", text = "Shift" },
}
local SPEEDS = {
    { value = "instant", text = "Instant" },
    { value = "fast", text = "Fast" },
    { value = "normal", text = "Normal" },
    { value = "slow", text = "Slow" },
}

local function bar()
    local rows = {
        section("Marker bar", "Raid marker buttons shown above a unit frame."),
        switch("Show marker bar", "enabled", "Main switch for every marker bar."),
        switch("Target frame", "target", "Adds a bar above your target frame."),
    }
    if UI.HasFocus() then
        rows[#rows + 1] = switch("Focus frame", "focus", "Adds a bar above your focus frame.")
    end
    for _, row in ipairs({
        section("Size and style"),
        choice("Button size", "buttonSize", "Size of each marker button.",
            values({ 18, 20, 22, 24, 28, 32, 40, 48, 56, 64 }, pixels)),
        choice("Button spacing", "spacing", "Gap between the buttons.", values({ 0, 1, 3, 5, 8 }, pixels)),
        choice("Bar scale", "scale", "Size of the entire bar.", values({ 0.7, 0.8, 0.9, 1, 1.1, 1.25, 1.5 }, percent)),
        switch("Background", "background", "Shows a panel behind the buttons."),
        switch("Remove button", "clearButton", "Adds a button that clears the target's marker."),
    }) do rows[#rows + 1] = row end
    if UI.HasFocus() then
        rows[#rows + 1] = section("Focus bar size", "The focus bar has its own size and scale.")
        rows[#rows + 1] = choice("Button size", "focusSize", "Size of each button on the focus bar.",
            values({ 18, 20, 22, 24, 28, 32, 40, 48, 56, 64 }, pixels))
        rows[#rows + 1] = choice("Bar scale", "focusScale", "Size of the entire focus bar.",
            values({ 0.7, 0.8, 0.9, 1, 1.1, 1.25, 1.5 }, percent))
    end
    return rows
end

local function position()
    local rows = {
        section("Target bar", "Each arrow click moves 1 px. Hold Shift for 10 px."),
        offset("Horizontal", "Lower is left, higher is right.", "target", 1),
        offset("Vertical", "Lower is down, higher is up.", "target", 2),
    }
    if UI.HasFocus() then
        rows[#rows + 1] = section("Focus bar")
        rows[#rows + 1] = offset("Horizontal", "Lower is left, higher is right.", "focus", 1)
        rows[#rows + 1] = offset("Vertical", "Lower is down, higher is up.", "focus", 2)
    end
    rows[#rows + 1] = section("Mouse")
    rows[#rows + 1] = switch("Lock position", "locked", "Prevents moving the bar with Shift-drag.")
    return rows
end

local function visibility()
    return {
        section("Conditions", "All three must match for the bar to show."),
        choice("Group", "group", "Group you need to be in.", GROUPS),
        choice("Combat", "combat", "Combat state you need to be in.", COMBAT),
        choice("Required key", "modifier", "Key to hold for the bar to appear.", MODIFIERS),
        section("Target filters", "The bar is hidden for any target type turned off."),
        switch("Alive targets", "showAlive", "Show the bar for targets that are alive."),
        switch("Dead targets", "showDead", "Show the bar for targets that are dead."),
        switch("Attackable targets", "showHostile", "Show the bar for enemies and neutral targets."),
        switch("Friendly targets", "showFriendly", "Show the bar for friendly players and NPCs."),
    }
end

local EDGES = {
    { value = "LEFT", text = "Left" },
    { value = "RIGHT", text = "Right" },
    { value = "TOP", text = "Top" },
    { value = "BOTTOM", text = "Bottom" },
}
local SHELF_SHOW = {
    { value = "any", text = "Always" },
    { value = "group", text = "In a group" },
}

local function shelf()
    local rows = {
        section("Edge shelf", "A small tab at the screen edge that opens a panel."),
        switch("Show edge shelf", "shelf", "Ground markers and group tools in one panel."),
        section("Panel contents"),
    }
    if UI.HasWorldMarkers() then
        rows[#rows + 1] = switch("Ground markers", "shelfWorld", "Place markers on the ground while grouped.")
    end
    for _, row in ipairs({
        switch("Group tools", "shelfTools", "Ready check, role check, countdown and roll."),
        choice("Countdown length", "countdown", "Seconds counted on a left-click.",
            values({ 5, 7, 10, 12, 15, 20, 30 }, function(value) return value .. " s" end)),
        section("Opening"),
        choice("Show the tab", "shelfShow", "When the tab appears on screen.", SHELF_SHOW),
        switch("Open on mouse over", "shelfHover", "Opens the panel without a click."),
        section("Position", "Drag the tab, or set its place here."),
        choice("Screen edge", "shelfEdge", "Edge the shelf is attached to.", EDGES),
        { label = "Position on edge", tip = "0 is the middle of the edge.", stepper = true,
            get = function() return ns.db.shelfOffset end,
            set = function(value)
                ns.db.shelfOffset = math.max(-MAX_OFFSET, math.min(MAX_OFFSET, value))
                apply()
            end },
        choice("Shelf scale", "shelfScale", "Size of the tab and panel.", values({ 0.8, 0.9, 1, 1.1, 1.25, 1.5 }, percent)),
        switch("Lock position", "shelfLocked", "Prevents dragging the tab."),
    }) do rows[#rows + 1] = row end
    return rows
end

local function marks()
    local rows = { section("Markers on the bar", "Turn off any marker you want to leave out.") }
    for index = 8, 1, -1 do
        rows[#rows + 1] = { label = UI.MarkName(index), tip = "Shows the " .. UI.MarkName(index) .. " button on the bar.", icon = UI.MarkTexture(index),
            get = function() return ns.db.marks[index] end,
            set = function(value)
                ns.db.marks[index] = value
                apply()
            end }
    end
    return rows
end

local function skin()
    local row = choice("Skin", "skin", "Style of the addon's panels and buttons.", UI.Skins.Options())
    row.get = UI.Skins.Current
    return row
end

local function general()
    return {
        section("Appearance"),
        skin(),
        choice("Animation speed", "animationSpeed", "How fast fades and slides play.", SPEEDS),
        section("Blizzard interface"),
        switch("Hide group panel", "hideGroupPanel", "Hides Blizzard's party and raid side panel."),
        section("Minimap"),
        switch("Minimap button", "showMinimap", "Left-click toggles the bar, right-click opens settings."),
    }
end

local function resetShelf()
    ns.db.shelfOffset = 0
    apply()
end

local function resetAll()
    ns.ResetSettings()
    apply()
end

UI.Pages = {
    { key = "general", label = "General", icon = "gear", tip = "Skin, animation and minimap button.", rows = general,
      button = { "Reset all settings", resetAll } },
    { key = "bar", label = "Marker Bar", icon = "target", tip = "The bar above your unit frames.", rows = bar },
    { key = "position", label = "Position", icon = "list", tip = "Where the bar sits.", rows = position,
      button = { "Reset bar position", function() UI.ResetPosition() end } },
    { key = "visibility", label = "Visibility", icon = "right", tip = "When the bar is shown.", rows = visibility },
    { key = "marks", label = "Markers", icon = "star", tip = "Which markers are on the bar.", rows = marks },
    { key = "shelf", label = "Edge Shelf", icon = "left", tip = "The panel on the screen edge.", rows = shelf,
      button = { "Reset shelf position", resetShelf } },
}

local built = {}

function UI.RefreshSettings()
    for _, page in pairs(built) do
        for _, control in ipairs(page.controls) do control.Sync() end
    end
end

function UI.BuildPage(parent, definition)
    local page = CreateFrame("Frame", nil, parent)
    local scroller = Controls.Scroller(page)
    scroller.frame:SetPoint("TOPLEFT")
    scroller.frame:SetPoint("BOTTOMRIGHT", -14, 0)
    local color = Style.color
    local content = scroller.content

    page.controls = {}
    local y = 0
    for _, row in ipairs(definition.rows()) do
        if row.section then
            y = y + (y > 0 and 12 or 0)
            local heading = Style.Font(content, 15, color.gold)
            heading:SetPoint("TOPLEFT", 6, -y)
            heading:SetText(row.section)
            local line = content:CreateTexture(nil, "ARTWORK")
            line:SetPoint("TOPLEFT", 6, -y - 20)
            line:SetPoint("TOPRIGHT", -6, -y - 20)
            line:SetHeight(1)
            Style.Solid(line, color.line, 0.8)
            y = y + 28
            if row.note then
                local note = Style.Font(content, 11, color.dim)
                note:SetPoint("TOPLEFT", 6, -y)
                note:SetText(row.note)
                y = y + 20
            end
        else
            local control
            if row.stepper then
                control = Controls.Stepper(content, ROW_WIDTH, row.label, row.tip, row.get, row.set)
            elseif row.options then
                control = Controls.Choice(content, ROW_WIDTH, row.label, row.tip, row.options, row.get, row.set)
            else
                control = Controls.Switch(content, ROW_WIDTH, row.label, row.tip, row.get, row.set)
            end
            local indent = 0
            if row.icon then
                indent = 28
                local icon = content:CreateTexture(nil, "ARTWORK")
                icon:SetSize(20, 20)
                icon:SetPoint("TOPLEFT", 4, -y - 9)
                icon:SetTexture(row.icon)
            end
            control:SetPoint("TOPLEFT", indent, -y)
            control:SetPoint("TOPRIGHT", 0, -y)
            page.controls[#page.controls + 1] = control
            y = y + 42
        end
    end

    if definition.button then
        local action = Controls.Button(content, 160, definition.button[1], function()
            definition.button[2]()
            UI.RefreshSettings()
        end)
        action:SetPoint("TOPLEFT", 6, -y - 8)
        y = y + 46
    end
    content:SetHeight(y)
    page.scroller = scroller
    built[definition.key] = page
    return page
end
