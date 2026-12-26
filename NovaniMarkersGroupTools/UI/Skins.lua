local addonName, ns = ...

local UI = ns.UI
local Style = UI.Style

local Skins = {}
UI.Skins = Skins

local ellesmere
if EllesmereUI and EllesmereUI.RegisterSkin then
    EllesmereUI.RegisterSkin(addonName, function(S) ellesmere = S end)
end

local function shade(source, factor, lift)
    return { source[1] * factor + lift, source[2] * factor + lift, source[3] * factor + lift }
end

-- The palette tables are updated in place because drawn elements hold on to them.
local function set(name, value)
    local color = Style.color[name]
    color[1], color[2], color[3] = value[1], value[2], value[3]
end

local function paint(back, raised, line, accent)
    set("ink", back)
    set("card", shade(back, 1, 0.03))
    set("raised", raised)
    set("line", line)
    set("teal", accent)
    set("gold", accent)
    set("on", shade(accent, 0.6, 0))
end

local function blizzard()
    Style.kind, Style.font = "blizzard", nil
    paint({ 0.04, 0.04, 0.04 }, { 0.16, 0.14, 0.11 }, { 0.62, 0.55, 0.42 }, { 1, 0.82, 0 })
end

local function elvui()
    local E = unpack(ElvUI)
    local media = E.media
    local back = media.backdropfadecolor or media.backdropcolor
    -- ElvUI draws headings, labels and checks in this yellow; its value color is for numbers only.
    paint(back, shade(media.backdropcolor, 1, 0.04), media.bordercolor, { 1, 0.82, 0 })
    Style.kind = "elvui"
    Style.font = media.normFont
end

local function ellesmereui()
    local r, g, b = ellesmere.GetPanelColor()
    local accent = { ellesmere.GetAccentColor() }
    local font = ellesmere.GetFont()
    paint({ r, g, b }, shade({ r, g, b }, 1, 0.08), { 0, 0, 0 }, accent)
    Style.kind = "flat"
    Style.font = font
end

local SKINS = {
    { value = "blizzard", text = "Blizzard", apply = blizzard },
    { value = "elvui", text = "ElvUI", apply = elvui, installed = function() return ElvUI ~= nil end },
    { value = "ellesmere", text = "EllesmereUI", apply = ellesmereui, installed = function() return ellesmere ~= nil end },
}

local function find(value)
    for _, skin in ipairs(SKINS) do
        if skin.value == value and (not skin.installed or skin.installed()) then return skin end
    end
end

local function detected()
    return find("elvui") or find("ellesmere") or SKINS[1]
end

-- "auto" follows the installed interface until a skin is picked.
local function resolve()
    return find(ns.db.settings.skin) or detected()
end

function Skins.Current()
    return resolve().value
end

function Skins.Options()
    local options = {}
    for _, skin in ipairs(SKINS) do
        if find(skin.value) then options[#options + 1] = skin end
    end
    return options
end

local drawn, pending

-- New textures cannot be added to the secure buttons in combat, so a change then waits.
function Skins.Apply()
    if InCombatLockdown() and drawn then
        pending = true
        return
    end
    pending = false
    local skin = resolve()
    if skin == drawn then return end
    drawn = skin
    local ok, err = pcall(skin.apply)
    if not ok then geterrorhandler()(err) end
    Style.Repaint()
end

-- Registered ahead of the bar and shelf, which are built from these colors at the same event.
ns.RegisterEvent("PLAYER_LOGIN", Skins.Apply)
ns.RegisterEvent("PLAYER_REGEN_ENABLED", function()
    if pending then Skins.Apply() end
end)
