local _, ns = ...

-- A cell shows its content only while the number fed to it lies in lo..hi, without any code reading
-- that number: two invisible status bars take the value, and two clipping frames hang on the bars'
-- fill. The mechanism of the maintainer's Enemy Cast Warn aura (../weak_aura/prototype/aura/init.lua:80-129),
-- confirmed there on a sealed Polymorph id.
--   bar A spans lo-span..lo: its fill is the whole square when value >= lo, else nothing.
--   bar B spans hi..hi+span: its unfilled rest is the whole square when value <= hi, else nothing.
--   content lives in clip B (the rest of B) inside clip A (the fill of A): visible only when both hold.
-- A cell can hold several such links, each clipped inside the one before, each with its own range
-- and its own number: the content then shows only when EVERY number lies in its range (D-23).
local Cell = {}
Cell.__index = Cell
ns.SealedCell = Cell

local WHITE = "Interface\\Buttons\\WHITE8x8"

local function newBar(api, square, low, high)
    local bar = api.CreateFrame("StatusBar", nil, square)
    bar:SetAllPoints(square)
    bar:SetStatusBarTexture(WHITE)
    bar:SetMinMaxValues(low, high)
    bar:SetValue(low)
    bar:SetAlpha(0) -- geometry only; never drawn
    return bar
end

-- One link inside `parent`: its two bars cover `square`, so its clip is the whole square or nothing.
local function newLink(api, square, parent, lo, hi, span)
    local barA = newBar(api, square, lo - span, lo)
    local barB = newBar(api, square, hi, hi + span)

    local clipA = api.CreateFrame("Frame", nil, parent)
    clipA:SetClipsChildren(true)
    clipA:SetAllPoints(barA:GetStatusBarTexture())

    local clipB = api.CreateFrame("Frame", nil, clipA)
    clipB:SetClipsChildren(true)
    clipB:SetPoint("TOPLEFT", barB:GetStatusBarTexture(), "TOPRIGHT")
    clipB:SetPoint("BOTTOMRIGHT", barB, "BOTTOMRIGHT")
    return { a = barA, b = barB, content = clipB }
end

-- A cell of `count` links that answers to nothing yet (SetRanges gives it its ranges).
-- `square` is the frame whose area the content fills; `cell.content` is the frame to parent the
-- picture and the cooldown to (anchor them to `square`, not to the content frame). `span` is how far
-- below lo (above hi) a bar's range reaches: 1 for whole numbers such as spell ids, far less for
-- measures that are not whole, or values just outside a range show a sliver of the content.
function Cell.Chain(api, square, count, span)
    local links, parent = {}, square
    for index = 1, count do
        links[index] = newLink(api, square, parent, -2, -1, span)
        parent = links[index].content
    end
    return setmetatable({ links = links, a = links[1].a, b = links[1].b, content = parent, span = span }, Cell)
end

-- A cell of one link for the range lo..hi.
function Cell.New(api, square, lo, hi, span)
    local cell = Cell.Chain(api, square, 1, span or 1)
    cell:SetRange(lo, hi)
    return cell
end

-- Changes the ranges the cell answers to, one { lo, hi } per link; a link without one answers to
-- nothing. The bars are emptied first, so a value of an old range does not show under the new one.
function Cell:SetRanges(ranges)
    for index, link in ipairs(self.links) do
        local range = ranges[index] or { -2, -1 }
        link.a:SetMinMaxValues(range[1] - self.span, range[1])
        link.b:SetMinMaxValues(range[2], range[2] + self.span)
        link.a:SetValue(range[1] - self.span)
        link.b:SetValue(range[2] + self.span)
    end
end

function Cell:SetRange(lo, hi)
    self:SetRanges({ { lo, hi } })
end

-- One number per link; each may be secret and goes straight to its bars.
function Cell:FeedAll(values)
    for index, link in ipairs(self.links) do
        link.a:SetValue(values[index])
        link.b:SetValue(values[index])
    end
end

-- The same number to every link (0 empties the cell).
function Cell:Feed(value)
    for _, link in ipairs(self.links) do
        link.a:SetValue(value)
        link.b:SetValue(value)
    end
end
