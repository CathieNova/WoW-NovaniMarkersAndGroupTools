local _, ns = ...

local UI = ns.UI

local hooked, hidden

local function wanted()
    return ns.db and ns.db.settings.hideGroupPanel
end

-- The panel is protected, so in combat it can only be made see-through until it can be hidden.
local function conceal(panel)
    hidden = true
    panel:SetAlpha(0)
    if not InCombatLockdown() then panel:Hide() end
end

function UI.UpdateGroupPanel()
    local panel = CompactRaidFrameManager
    if not panel then return end
    if wanted() then
        if not hooked then
            hooked = true
            local function keepHidden(self)
                if wanted() and self:IsShown() then conceal(self) end
            end
            hooksecurefunc(panel, "Show", keepHidden)
            hooksecurefunc(panel, "SetShown", keepHidden)
        end
        conceal(panel)
    elseif hidden and not InCombatLockdown() then
        hidden = false
        panel:SetAlpha(1)
        if IsInGroup() then panel:Show() end
    end
end

ns.RegisterEvent("PLAYER_LOGIN", UI.UpdateGroupPanel)
ns.RegisterEvent("PLAYER_ENTERING_WORLD", UI.UpdateGroupPanel)
ns.RegisterEvent("GROUP_ROSTER_UPDATE", UI.UpdateGroupPanel)
ns.RegisterEvent("PLAYER_REGEN_ENABLED", UI.UpdateGroupPanel)
