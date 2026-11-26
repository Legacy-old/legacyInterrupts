local _, ns = ...

-- A lane's icon on the bar (D-18): a picture of the interrupt (invisible unless "show unused"), and over it a ring of
-- comparison cells (Sealed/Cell.lua). Each enemy cast line's width goes to the next ring place; the
-- client shows that place's bright icon and countdown when the width is one of this lane's lines.
-- Lua does not learn whether it did. A place is emptied when the interrupt's cooldown has passed.
local Lane = {}
Lane.__index = Lane
ns.BarLane = Lane

local RING = 6 -- enemy casts remembered at once; a seventh overwrites the oldest

-- `fonts` is how many widths a line's signature has (D-23): each cell has that many links.
function Lane.New(api, parent, unusedAlpha, fonts)
    local square = api.CreateFrame("Frame", nil, parent)
    local dimmed = square:CreateTexture(nil, "BACKGROUND")
    dimmed:SetAllPoints(square)
    dimmed:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    dimmed:SetAlpha(unusedAlpha)
    square:Hide()
    return setmetatable({
        api = api,
        parent = parent,
        square = square,
        dimmed = dimmed,
        fonts = fonts,
        places = {},
        times = {},
        next = 1,
    }, Lane)
end

local function newItem(api, square, fonts)
    local cell = ns.SealedCell.Chain(api, square, fonts, ns.SealedWidthMatch.SPAN)
    local icon = cell.content:CreateTexture(nil, "ARTWORK")
    icon:SetAllPoints(square)
    icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    local cooldown = api.CreateFrame("Cooldown", nil, cell.content, "CooldownFrameTemplate")
    cooldown:SetAllPoints(square)
    cooldown:SetDrawEdge(false)
    -- The caster's name, under the countdown: on a frame above the cooldown so the swipe does not
    -- darken it, and inside the cell so it shows only while the icon does. One line, cut to the
    -- icon's width.
    local top = api.CreateFrame("Frame", nil, cell.content)
    top:SetAllPoints(square)
    top:SetFrameLevel((cooldown:GetFrameLevel() or 0) + 1)
    local label = top:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmallOutline")
    label:SetPoint("BOTTOM", square, "BOTTOM", 0, 1)
    label:SetWordWrap(false)
    return { cell = cell, icon = icon, cooldown = cooldown, label = label }
end

-- view: texture, duration, signatures (one per way the line can read, each the widths in every
-- font), tolerance, name. Every ring place gets one cell per signature. What the lane showed before
-- is gone.
function Lane:Assign(view)
    self.duration = view.duration
    self.dimmed:SetTexture(view.texture)
    for place = 1, RING do
        self.places[place] = self.places[place] or {}
        for index, widths in ipairs(view.signatures) do
            local item = self.places[place][index]
            if not item then
                item = newItem(self.api, self.square, self.fonts)
                self.places[place][index] = item
                if self.size then
                    item.label:SetWidth(self.size) -- made after the lane was placed: cut like the others
                end
            end
            item.cell:SetRanges(ns.Candidates.Ranges(widths, view.tolerance))
            item.icon:SetTexture(view.texture)
            item.label:SetText(view.name or "")
            item.cooldown:Clear()
        end
        for index = #view.signatures + 1, #self.places[place] do
            self.places[place][index].cell:SetRanges({})
            self.places[place][index].cooldown:Clear()
        end
    end
    self.times, self.next = {}, 1
end

function Lane:EachItem(visit)
    for _, place in ipairs(self.places) do
        for _, item in ipairs(place) do
            visit(item)
        end
    end
end

function Lane:SetName(name)
    self:EachItem(function(item)
        item.label:SetText(name or "")
    end)
end

-- `dim` is how visible the lane is while not lit: 0 leaves only the lit icon and its countdown.
function Lane:Place(x, y, size, dim)
    local square = self.square
    self.dimmed:SetAlpha(dim)
    square:ClearAllPoints()
    square:SetPoint("CENTER", self.parent, "CENTER", x, y)
    square:SetSize(size, size)
    if self.size ~= size then
        self.size = size
        self:EachItem(function(item)
            item.label:SetWidth(size)
        end)
    end
    square:Show()
end

function Lane:Hide()
    self.square:Hide()
end

-- An enemy cast line came at `at`; `widths` is its signature as the client gave it (possibly secret).
function Lane:Feed(widths, at)
    local place = self.next
    self.next = place % RING + 1
    self.times[place] = at
    for _, item in ipairs(self.places[place]) do
        item.cell:FeedAll(widths)
        item.cooldown:SetCooldown(at, self.duration)
    end
end

-- Empties the places whose cooldown has passed. Returns whether any is still running.
function Lane:Expire(now)
    local running = false
    for place = 1, RING do
        local at = self.times[place]
        if at then
            if now >= at + self.duration then
                self.times[place] = nil
                for _, item in ipairs(self.places[place]) do
                    item.cell:Feed(0)
                    item.cooldown:Clear()
                end
            else
                running = true
            end
        end
    end
    return running
end
