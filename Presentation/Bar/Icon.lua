local _, ns = ...

-- One icon of the bar: the spell picture, a cooldown swipe with the client's countdown, and an
-- optional name. Not a secure frame: it can be shown, hidden and moved in combat.
local Icon = {}
Icon.__index = Icon
ns.BarIcon = Icon

function Icon.New(api, parent)
    local frame = api.CreateFrame("Frame", nil, parent)
    local texture = frame:CreateTexture(nil, "ARTWORK")
    texture:SetAllPoints(frame)
    texture:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    local cooldown = api.CreateFrame("Cooldown", nil, frame, "CooldownFrameTemplate")
    cooldown:SetAllPoints(frame)
    cooldown:SetDrawEdge(false)
    -- The name sits on its own frame above the cooldown, or the swipe darkens it (seen in game 2026-11-26).
    local overlay = api.CreateFrame("Frame", nil, frame)
    overlay:SetAllPoints(frame)
    overlay:SetFrameLevel((frame:GetFrameLevel() or 0) + 5)
    local name = overlay:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmallOutline")
    name:SetPoint("BOTTOM", frame, "BOTTOM", 0, 1)
    name:SetWordWrap(false)
    frame:Hide()
    return setmetatable({ parent = parent, frame = frame, texture = texture, cooldown = cooldown, name = name }, Icon)
end

-- view: x, y (centre offset from the parent's centre), size, texture, alpha, name, startedAt, duration.
function Icon:Draw(view)
    local frame = self.frame
    frame:ClearAllPoints()
    frame:SetPoint("CENTER", self.parent, "CENTER", view.x, view.y)
    frame:SetSize(view.size, view.size)
    frame:SetAlpha(view.alpha)
    self.texture:SetTexture(view.texture)
    self.name:SetWidth(view.size)
    self.name:SetText(view.name or "")
    if view.startedAt then
        self.cooldown:SetCooldown(view.startedAt, view.duration)
    else
        self.cooldown:Clear()
    end
    frame:Show()
end

function Icon:Hide()
    self.frame:Hide()
end
