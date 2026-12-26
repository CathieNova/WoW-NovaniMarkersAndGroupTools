local _, ns = ...

local UI = ns.UI

local SPEED = { instant = 0, fast = 1, normal = 1.6, slow = 2.4 }
local Anim = {}
UI.Anim = Anim

local function easeOut(t) return 1 - (1 - t) ^ 3 end

local tweens = {}
local driver = CreateFrame("Frame")
driver:Hide()

function Anim.Factor()
    return ns.db and SPEED[ns.db.settings.animationSpeed] or SPEED.slow
end

function Anim.Lerp(from, to, progress)
    return from + (to - from) * progress
end

-- Duration scales with the speed setting. A tween replaces any other with its key.
function Anim.Tween(key, duration, update, done)
    for i = #tweens, 1, -1 do
        if tweens[i].key == key then table.remove(tweens, i) end
    end

    local factor = Anim.Factor()
    if factor == 0 or duration == 0 then
        update(1)
        if done then done() end
        return
    end

    tweens[#tweens + 1] = { key = key, elapsed = 0, duration = duration * factor, update = update, done = done }
    driver:Show()
end

function Anim.Fade(frame, key, from, to, duration, done)
    frame:SetAlpha(from)
    Anim.Tween(key, duration or 0.15, function(progress)
        frame:SetAlpha(Anim.Lerp(from, to, progress))
    end, done)
end

driver:SetScript("OnUpdate", function(_, elapsed)
    for i = #tweens, 1, -1 do
        local tween = tweens[i]
        tween.elapsed = tween.elapsed + elapsed
        local progress = math.min(1, tween.elapsed / tween.duration)
        tween.update(easeOut(progress))
        if progress >= 1 then
            table.remove(tweens, i)
            if tween.done then tween.done() end
        end
    end
    if #tweens == 0 then driver:Hide() end
end)
