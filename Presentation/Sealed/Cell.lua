local _, ns = ...

-- A cell shows its content only while the number fed to it lies in lo..hi, without any code reading
-- that number: two invisible status bars take the value, and two clipping frames hang on the bars'
-- fill. The mechanism of the maintainer's Enemy Cast Warn aura (../weak_aura/prototype/aura/init.lua:80-129),
-- confirmed there on a sealed Polymorph id.
--   bar A spans lo-1..lo: its fill is the whole square when value >= lo, else nothing.
--   bar B spans hi..hi+1: its unfilled rest is the whole square when value <= hi, else nothing.
--   content lives in clip B (the rest of B) inside clip A (the fill of A): visible only when both hold.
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

-- `square` is the frame whose area the content fills. Returns the cell; `cell.content` is the frame
-- to parent the picture and the cooldown to (anchor them to `square`, not to the content frame).
-- `span` is how far below lo (above hi) a bar's range reaches: 1 for whole numbers such as spell
-- ids, less for measures that are not whole.
function Cell.New(api, square, lo, hi, span)
    span = span or 1
    local barA = newBar(api, square, lo - span, lo)
    local barB = newBar(api, square, hi, hi + span)

    local clipA = api.CreateFrame("Frame", nil, square)
    clipA:SetClipsChildren(true)
    clipA:SetAllPoints(barA:GetStatusBarTexture())

    local clipB = api.CreateFrame("Frame", nil, clipA)
    clipB:SetClipsChildren(true)
    clipB:SetPoint("TOPLEFT", barB:GetStatusBarTexture(), "TOPRIGHT")
    clipB:SetPoint("BOTTOMRIGHT", barB, "BOTTOMRIGHT")

    return setmetatable({ a = barA, b = barB, content = clipB, span = span }, Cell)
end

-- Changes the range the cell answers to. The bars are emptied first, so a value of the old range
-- does not show under the new one.
function Cell:SetRange(lo, hi)
    self.a:SetMinMaxValues(lo - self.span, lo)
    self.b:SetMinMaxValues(hi, hi + self.span)
    self.a:SetValue(lo - self.span)
    self.b:SetValue(hi + self.span)
end

-- `value` may be secret: it goes straight to the bars.
function Cell:Feed(value)
    self.a:SetValue(value)
    self.b:SetValue(value)
end
