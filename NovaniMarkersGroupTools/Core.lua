local addonName, ns = ...

ns.name = addonName
ns.title = "Novani Markers & Group Tools"
ns.UI = {}

local DEFAULTS = {
    enabled = true,
    target = true,
    focus = false,
    showAlive = true,
    showDead = true,
    showHostile = true,
    showFriendly = true,
    group = "any",
    combat = "any",
    modifier = "none",
    clearButton = true,
    background = true,
    locked = false,
    buttonSize = 22,
    spacing = 3,
    scale = 1,
    focusSize = 22,
    focusScale = 1,
    animationSpeed = "slow",
    showMinimap = true,
    shelf = true,
    shelfEdge = "RIGHT",
    shelfShow = "any",
    skin = "auto",
    hideGroupPanel = false,
    shelfHover = false,
    shelfLocked = false,
    shelfWorld = true,
    shelfTools = true,
    shelfScale = 1,
    countdown = 10,
}

local CHOICES = {
    group = { any = true, group = true, raid = true },
    combat = { any = true, ["in"] = true, out = true },
    modifier = { none = true, ctrl = true, alt = true, shift = true },
    animationSpeed = { instant = true, fast = true, normal = true, slow = true },
}
CHOICES.shelfEdge = { LEFT = true, RIGHT = true, TOP = true, BOTTOM = true }
CHOICES.shelfShow = { any = true, group = true }
CHOICES.skin = { auto = true, blizzard = true, elvui = true, ellesmere = true }
local RANGES = {
    buttonSize = { 12, 64 }, spacing = { 0, 20 }, scale = { 0.5, 2 }, shelfScale = { 0.5, 2 }, countdown = { 3, 60 },
    focusSize = { 12, 64 }, focusScale = { 0.5, 2 },
}
-- Saved variables can be edited or damaged, so anything that does not fit is replaced.
local function fill(target, defaults)
    target = type(target) == "table" and target or {}
    for key, value in pairs(defaults) do
        local saved, range = target[key], RANGES[key]
        if type(saved) ~= type(value)
            or (CHOICES[key] and not CHOICES[key][saved])
            or (range and not (saved >= range[1] and saved <= range[2])) then
            target[key] = value
        end
    end
    return target
end

local function numbers(list, first, last)
    if type(list) ~= "table" then return false end
    for index = first, last do
        if type(list[index]) ~= "number" then return false end
    end
    return true
end

local MARKS = { true, true, true, true, true, true, true, true }

local function initDatabase()
    -- A character without its own settings starts from the old account-wide ones.
    local db = NovaniMarkersGroupToolsCharDB
    if type(db) ~= "table" then
        db = type(NovaniMarkersGroupToolsDB) == "table" and CopyTable(NovaniMarkersGroupToolsDB) or {}
        NovaniMarkersGroupToolsCharDB = db
    end
    -- The focus bar used to share the target bar's size and scale.
    local saved = db.settings
    if type(saved) == "table" and saved.focusSize == nil then
        saved.focusSize, saved.focusScale = saved.buttonSize, saved.scale
    end
    db.settings = fill(saved, DEFAULTS)
    db.marks = fill(db.marks, MARKS)
    db.minimap = fill(db.minimap, { angle = 200 })
    db.offset = type(db.offset) == "table" and db.offset or {}
    for unit, offset in pairs(db.offset) do
        if not numbers(offset, 1, 2) then db.offset[unit] = nil end
    end
    db.windows = type(db.windows) == "table" and db.windows or {}
    for key, place in pairs(db.windows) do
        if type(place) ~= "table" or type(place.left) ~= "number" or type(place.top) ~= "number" then
            db.windows[key] = nil
        elseif type(place.width) ~= "number" or type(place.height) ~= "number" then
            place.width, place.height = nil, nil
        end
    end
    db.shelfOffset = type(db.shelfOffset) == "number" and db.shelfOffset or 0
    db.shelfOpen = db.shelfOpen == true
    ns.db = db
end

function ns.ResetSettings()
    wipe(ns.db.settings)
    fill(ns.db.settings, DEFAULTS)
    wipe(ns.db.marks)
    fill(ns.db.marks, MARKS)
    wipe(ns.db.offset)
    ns.db.shelfOffset = 0
end

function ns.Print(message)
    DEFAULT_CHAT_FRAME:AddMessage("|cff33cccc" .. ns.title .. "|r: " .. message)
end

local handlers = {}
local eventFrame = CreateFrame("Frame")

function ns.RegisterEvent(event, handler)
    if not handlers[event] then
        handlers[event] = {}
        pcall(eventFrame.RegisterEvent, eventFrame, event)
    end
    table.insert(handlers[event], handler)
end

eventFrame:SetScript("OnEvent", function(_, event, ...)
    for _, handler in ipairs(handlers[event]) do
        local ok, err = pcall(handler, ...)
        if not ok then geterrorhandler()(err) end
    end
end)

ns.RegisterEvent("ADDON_LOADED", function(name)
    if name == addonName then initDatabase() end
end)
