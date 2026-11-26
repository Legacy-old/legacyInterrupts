local _, ns = ...

-- Choosing an interrupt icon by the WIDTH of a hidden combat log line (D-16, D-23).
--   Probe: for each of several fonts, two font strings. One takes the hidden line and is asked how
--          wide it is; whatever the client answers is handed on, never looked at. The other
--          measures our own candidate lines, which are plain text. The widths in all fonts together
--          are the line's "signature".
--   Match: a small square with a pool of comparison cells (Cell.lua), for the prototype window.
--          Each cell is given one candidate's signature as its ranges, its interrupt's icon and a
--          cooldown. Fed a line's signature, the client shows the cell whose ranges hold it.
local WidthMatch = {}
WidthMatch.__index = WidthMatch
ns.SealedWidthMatch = WidthMatch

-- Narrow enough that a width just outside a range shows next to nothing of the content.
WidthMatch.SPAN = 0.02
WidthMatch.POOL = 32

-- The fonts of a signature. Different typefaces, so that two lines equally wide in one are not in
-- the other; larger sizes spread widths further apart. A font the client cannot load is left out.
-- Audit of 2026-11-26 (17,285 spell names, real client): one font left 1,770 names as wide as an
-- interrupt's, two fonts 110, among them spells of the same class (Execute as wide as Pummel,
-- Shield Slam as wide as Shield Bash). Each further typeface removes most of what is left.
local FONTS = {
    { object = "GameFontHighlightSmall" },
    { file = "Fonts\\ARIALN.TTF", size = 20 },
    { file = "Fonts\\MORPHEUS.TTF", size = 20 },
    { file = "Fonts\\SKURRI.TTF", size = 20 },
}

local Probe = {}
Probe.__index = Probe
WidthMatch.Probe = Probe

function Probe.New(api, parent, isSecret)
    local holder = api.CreateFrame("Frame", nil, parent)
    holder:SetSize(1, 1)
    holder:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)
    holder:SetAlpha(0) -- laid out, never seen
    local function fontString(font)
        local text = holder:CreateFontString(nil, "ARTWORK", font.object or FONTS[1].object)
        if font.file then
            text:SetFont(font.file, font.size, "")
        end
        text:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, 0)
        text:SetWordWrap(false)
        return text
    end
    local fonts = {}
    for index, font in ipairs(FONTS) do
        local plain = fontString(font)
        plain:SetText("Test")
        local width = plain:GetStringWidth()
        -- The first font always counts; a further one only if it measures something.
        if index == 1 or (type(width) == "number" and width > 0) then
            fonts[#fonts + 1] = { plain = plain, sealed = fontString(font) }
        end
    end
    return setmetatable({ fonts = fonts, sealed = fonts[1].sealed, plain = fonts[1].plain, isSecret = isSecret }, Probe)
end

function Probe:Fonts()
    return #self.fonts
end

-- The signature of one of our own lines: its width in each font.
function Probe:Measure(text)
    local widths = {}
    for index, font in ipairs(self.fonts) do
        font.plain:SetText(text)
        widths[index] = font.plain:GetStringWidth() or 0
    end
    return widths
end

-- The signature of a line from the client: the widths as the client gave them, and what kind of
-- answer they were: "sealed", "plain" or "refused" (then there is no signature).
function Probe:Sealed(text)
    local widths, kind = {}, "plain"
    for index, font in ipairs(self.fonts) do
        font.sealed:SetText(text)
        local ok, width = pcall(font.sealed.GetStringWidth, font.sealed)
        if not ok then
            return nil, "refused"
        end
        if self.isSecret(width) then
            kind = "sealed"
        elseif type(width) ~= "number" then
            return nil, "refused"
        end
        widths[index] = width
    end
    return widths, kind
end

function WidthMatch.New(api, parent, size, fonts)
    local square = api.CreateFrame("Frame", nil, parent)
    square:SetSize(size, size)
    local back = square:CreateTexture(nil, "BACKGROUND")
    back:SetAllPoints(square)
    back:SetColorTexture(1, 1, 1, 0.08)
    local self = setmetatable({ square = square, cells = {} }, WidthMatch)
    for index = 1, WidthMatch.POOL do
        local cell = ns.SealedCell.Chain(api, square, fonts, WidthMatch.SPAN)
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

-- Gives each cell a candidate: its signature as the ranges, its icon, its cooldown. Spare cells
-- answer to nothing.
function WidthMatch:Assign(candidates, tolerance, texture)
    for index, item in ipairs(self.cells) do
        local candidate = candidates[index]
        if candidate then
            item.cell:SetRanges(ns.Candidates.Ranges(candidate.widths, tolerance))
            item.icon:SetTexture(texture(candidate.interrupt.ids[1]))
            item.duration = candidate.interrupt.cooldown
        else
            item.cell:SetRanges({})
            item.duration = nil
        end
    end
end

-- `widths` may hold secrets: straight to the bars.
function WidthMatch:Feed(widths, at)
    for _, item in ipairs(self.cells) do
        item.cell:FeedAll(widths)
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
