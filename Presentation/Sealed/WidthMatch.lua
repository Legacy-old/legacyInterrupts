local addonName, ns = ...

-- Choosing an interrupt icon by the WIDTH of a hidden combat log line (D-16, D-23).
--   Probe: for each of several fonts, two font strings. One takes the hidden line and is asked how
--          wide it is; whatever the client answers is handed on, never looked at. The other
--          measures our own candidate lines, which are plain text. The widths in all fonts together
--          are the line's "signature".
--   Match: a small square with a pool of comparison cells (Cell.lua), for the prototype window.
--          Each cell is given one candidate's signature as its ranges, its interrupt's icon and a
--          cooldown. Fed a line's signature, the client shows the cell whose ranges hold it.
-- The fonts are the addon's own (Fonts/, built by Tools/make_fonts.py), as in LegacyECDC (its
-- D-22; D-34 here); the game's while ours have not loaded.
local WidthMatch = {}
WidthMatch.__index = WidthMatch
ns.SealedWidthMatch = WidthMatch

-- Narrow enough that a width just outside a range shows next to nothing of the content.
WidthMatch.SPAN = 0.02
WidthMatch.POOL = 32

-- The addon's own fonts. Nobody sees the font strings, so only how wide each character is matters:
-- every character has a width drawn at random, separately in each font, so two different lines are
-- as good as never equally wide in all four, and a player who replaced the game's font files
-- changes nothing. A font counts as loaded only when ten of its `wide` letter measure `ratio`
-- times ten of its `narrow` one: a font string whose file did not load keeps another font and
-- would measure something else. This block is printed by Tools/make_fonts.py.
local OWN = {
    { file = "LegacyWidth1.ttf", size = 20, wide = "yyyyyyyyyy", narrow = "hhhhhhhhhh", ratio = 4.684 },
    { file = "LegacyWidth2.ttf", size = 20, wide = "zzzzzzzzzz", narrow = "uuuuuuuuuu", ratio = 8.806 },
    { file = "LegacyWidth3.ttf", size = 20, wide = "iiiiiiiiii", narrow = "llllllllll", ratio = 8.417 },
    { file = "LegacyWidth4.ttf", size = 20, wide = "dddddddddd", narrow = "yyyyyyyyyy", ratio = 7.743 },
}
WidthMatch.OWN = OWN
WidthMatch.FOLDER = "Interface\\AddOns\\" .. (addonName or "LegacyInterrupts") .. "\\Fonts\\"
WidthMatch.RATIO_REACH = 0.3 -- each letter is rounded up to whole pixels (seen: 7.67 for 8.417); the game's fonts give about 1

-- The game's fonts, used when one of ours does not load. Different typefaces, so that two lines
-- equally wide in one are not in the other, unless the player replaced the files. A font the
-- client cannot load is left out.
-- Audit of 2026-11-26 (17,285 spell names, real client): one font left 1,770 names as wide as an
-- interrupt's, two fonts 110, among them spells of the same class (Execute as wide as Pummel,
-- Shield Slam as wide as Shield Bash). Each further typeface removes most of what is left.
local STOCK = {
    { object = "GameFontHighlightSmall" },
    { path = "Fonts\\ARIALN.TTF", size = 20 },
    { path = "Fonts\\MORPHEUS.TTF", size = 20 },
    { path = "Fonts\\SKURRI.TTF", size = 20 },
}

local Probe = {}
Probe.__index = Probe
WidthMatch.Probe = Probe

local function plainWidth(text, value)
    text:SetText(value)
    local width = text:GetStringWidth()
    return type(width) == "number" and width or 0
end

-- Sets a font string to one of our fonts and says whether it then measures as that font must, with
-- what was seen, for diagnosis: what SetFont answered, the two widths, the font the client names.
local function setOurs(text, font)
    local answered = text:SetFont(WidthMatch.FOLDER .. font.file, font.size, "")
    local wide, narrow = plainWidth(text, font.wide), plainWidth(text, font.narrow)
    local ours = narrow > 0 and math.abs(wide / narrow - font.ratio) <= font.ratio * WidthMatch.RATIO_REACH
    local named = text:GetFont()
    return ours,
        string.format(
            "%s: %s; SetFont answered %s; wide %.3f, narrow %.3f, expected ratio %.3f; the client names it %s",
            font.file,
            ours and "ours" or "not ours",
            tostring(answered),
            wide,
            narrow,
            font.ratio,
            type(named) == "string" and named or "nothing"
        )
end

-- Starts measuring in the game's fonts and tries ours at once; `Try` tries them again later.
function Probe.New(api, parent, isSecret)
    local holder = api.CreateFrame("Frame", nil, parent)
    holder:SetSize(1, 1)
    holder:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)
    holder:SetAlpha(0) -- laid out, never seen
    local function fontString(font)
        local text = holder:CreateFontString(nil, "ARTWORK", font.object or STOCK[1].object)
        if font.path then
            text:SetFont(font.path, font.size, "")
        end
        text:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, 0)
        text:SetWordWrap(false)
        return text
    end
    local stock, ours = {}, {}
    for index, font in ipairs(STOCK) do
        local plain = fontString(font)
        -- The first font always counts; a further one only if it measures something.
        if index == 1 or plainWidth(plain, "Test") > 0 then
            stock[#stock + 1] = { plain = plain, sealed = fontString(font) }
        end
    end
    for index, font in ipairs(OWN) do
        ours[index] = { plain = fontString(font), sealed = fontString(font) }
    end
    local probe = { fonts = stock, ours = ours, isSecret = isSecret, own = false, missing = {}, checks = {}, tries = 0 }
    setmetatable(probe, Probe)
    probe.sealed, probe.plain = stock[1].sealed, stock[1].plain -- the first font's
    probe:Try()
    return probe
end

-- Sets our fonts (again) and takes them into use when every font string measures as its font must.
-- The client does not always take a font file the first time it is asked (2026-11-28: taken at
-- login after a restart of the game, not at the load after a /reload). Returns whether the fonts
-- changed: every width measured before is then in other fonts and worth nothing.
function Probe:Try()
    if self.own then
        return false
    end
    self.tries = self.tries + 1
    local missing, checks = {}, {}
    for index, font in ipairs(OWN) do
        local plainOurs, note = setOurs(self.ours[index].plain, font)
        local sealedOurs = setOurs(self.ours[index].sealed, font)
        checks[index] = "try " .. self.tries .. ": " .. note
        if not (plainOurs and sealedOurs) then
            missing[#missing + 1] = font.file
        end
    end
    self.missing, self.checks = missing, checks
    if #missing > 0 then
        return false
    end
    self.fonts, self.own = self.ours, true
    self.sealed, self.plain = self.fonts[1].sealed, self.fonts[1].plain
    return true
end

-- Whether lines are measured in the addon's own fonts; if not, the files that did not load.
function Probe:Own()
    return self.own, self.missing
end

-- What each of our fonts measured when it was last tried, as text, and how often they were tried.
function Probe:Checks()
    return self.checks, self.tries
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
