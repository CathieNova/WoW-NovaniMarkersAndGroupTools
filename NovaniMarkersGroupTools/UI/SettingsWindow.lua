local _, ns = ...

local UI = ns.UI
local Window, Anim = UI.Window, UI.Anim

local WIDTH, HEIGHT, RAIL = 640, 500, 150

local frame, rail
local pages = {}

local function select(key)
    UI.CloseMenu()
    for _, definition in ipairs(UI.Pages) do
        local page = pages[definition.key]
        if definition.key == key then
            if not page then
                page = UI.BuildPage(frame, definition)
                page:SetPoint("TOPLEFT", RAIL + 24, -Window.HEADER - 10)
                page:SetPoint("BOTTOMRIGHT", -12, 14)
                pages[key] = page
            end
            UI.RefreshSettings()
            page:Show()
            page.scroller:Set(0)
            Anim.Fade(page, "settingsPage", 0, 1, 0.2)
        elseif page then
            page:Hide()
        end
    end
end

local function create()
    frame = Window.New({
        name = "NovaniMarkersGroupToolsFrame", key = "settings",
        title = ns.title, subtitle = "Version " .. (C_AddOns.GetAddOnMetadata(ns.name, "Version") or ""),
        width = WIDTH, height = HEIGHT, min = { WIDTH, 440 },
    })
    rail = Window.Rail(frame, RAIL, UI.Pages, select)
end

function UI.ToggleSettings()
    if not ns.db then return end
    if not frame then create() end
    frame:Toggle()
    if frame:IsOpen() then rail:Select(rail.key or UI.Pages[1].key) end
end

function UI.ToggleBar()
    if not ns.db then return end
    ns.db.settings.enabled = not ns.db.settings.enabled
    UI.UpdateBars()
    UI.RefreshSettings()
    local state = ns.db.settings.enabled and "enabled" or "disabled"
    ns.Print("Marker bar " .. state .. (InCombatLockdown() and ", applied after combat." or "."))
end

SLASH_NOVANIMARKERSGROUPTOOLS1 = "/nmgt"
SlashCmdList.NOVANIMARKERSGROUPTOOLS = function(message)
    local command = strlower(strtrim(message or ""))
    if command == "toggle" then
        UI.ToggleBar()
    elseif command == "shelf" then
        ns.db.settings.shelf = not ns.db.settings.shelf
        UI.UpdateShelf()
        UI.RefreshSettings()
        ns.Print("Shelf " .. (ns.db.settings.shelf and "enabled" or "disabled")
            .. (InCombatLockdown() and ", applied after combat." or "."))
    elseif command == "reset" then
        UI.ResetPosition()
        UI.RefreshSettings()
        ns.Print("Bar position reset" .. (InCombatLockdown() and ", applied after combat." or "."))
    else
        UI.ToggleSettings()
    end
end
