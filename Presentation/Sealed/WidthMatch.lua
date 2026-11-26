local _, ns = ...

-- Experiment (D-16): choose an interrupt icon by the WIDTH of a hidden combat log line.
--   Probe: two font strings of one font. One takes the sealed line and is asked how wide it is;
--          whatever the client answers (a sealed number, we expect) is handed on, never looked at.
--          The other measures our own candidate lines, which are plain text.
--   Match: a small square with a pool of comparison cells (Cell.lua). Each cell is given one
--          candidate's width as its range, its interrupt's icon and a cooldown. Fed the line's
--          width, the client shows the cell whose range holds it. Lua never learns which.
local WidthMatch = {}
WidthMatch.__index = WidthMatch
ns.SealedWidthMatch = WidthMatch

local FONT = "GameFontHighlightSmall"
local SPAN = 0.25
WidthMatch.POOL = 32

local Probe = {}
Probe.__index = Probe
WidthMatch.Probe = Probe

function Probe.New(api, parent, isSecret)
    local holder = api.CreateFrame("Frame", nil, parent)
    holder:SetSize(1, 1)
    holder:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)
    holder:SetAlpha(0) -- laid out, never seen
    local function fontString()
        local text = holder:CreateFontString(nil, "ARTWORK", FONT)
        text:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, 0)
        text:SetWordWrap(false)
        return text
    end
    return setmetatable({ sealed = fontString(), plain = fontString(), isSecret = isSecret }, Probe)
end

-- The width of one of our own lines.
function Probe:Measure(text)
    self.plain:SetText(text)
    return self.plain:GetStringWidth() or 0
end

-- The width of a line from the client. Returns the width as the client gave it and what kind of
-- answer it was: "sealed", "plain" or "refused" (then the width is nil).
function Probe:Sealed(text)
    self.sealed:SetText(text)
    local ok, width = pcall(self.sealed.GetStringWidth, self.sealed)
    if not ok then
        return nil, "refused"
    end
    if self.isSecret(width) then
        return width, "sealed"
    end
    if type(width) ~= "number" then
        return nil, "refused"
    end
    return width, "plain"
end

function WidthMatch.New(api, parent, size)
    local square = api.CreateFrame("Frame", nil, parent)
    square:SetSize(size, size)
    local back = square:CreateTexture(nil, "BACKGROUND")
    back:SetAllPoints(square)
    back:SetColorTexture(1, 1, 1, 0.08)
    local self = setmetatable({ square = square, cells = {} }, WidthMatch)
    for index = 1, WidthMatch.POOL do
        local cell = ns.SealedCell.New(api, square, -2, -1, SPAN)
        local icon = cell.content:CreateTexture(nil, "ARTWORK")
        icon:SetAllPoints(square)
        icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
        local cooldown = api.CreateFrame("Cooldown", nil, cell.content, "CooldownFrameTemplate")
        cooldown:SetAllPoints(square)
        cooldown:SetDrawEdge(false)
        self.cells[index] = { cell = cell, icon = icon, cooldown = cooldown }
    end
    return self
end

-- Gives each cell a candidate: its width as the range, its icon, its cooldown. Spare cells get a
-- range no width can fall in.
function WidthMatch:Assign(candidates, tolerance, texture)
    for index, item in ipairs(self.cells) do
        local candidate = candidates[index]
        if candidate then
            item.cell:SetRange(candidate.width - tolerance, candidate.width + tolerance)
            item.icon:SetTexture(texture(candidate.interrupt.ids[1]))
            item.duration = candidate.interrupt.cooldown
        else
            item.cell:SetRange(-2, -1)
            item.duration = nil
        end
    end
end

-- `width` may be secret: straight to the bars.
function WidthMatch:Feed(width, at)
    for _, item in ipairs(self.cells) do
        item.cell:Feed(width)
        if item.duration then
            item.cooldown:SetCooldown(at, item.duration)
        end
    end
end

function WidthMatch:Clear()
    for _, item in ipairs(self.cells) do
        item.cell:Feed(0)
        item.cooldown:Clear()
    end
end
