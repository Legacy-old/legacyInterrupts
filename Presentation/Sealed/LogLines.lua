local _, ns = ...

-- The combat log part of the prototype window: the last lines the client sent, newest on top. Each
-- line's text is drawn by the client from the sealed message; under it the plain facts Lua has: its
-- number, its colour as 0..255 per channel, and how long ago it came.
local LogLines = {}
LogLines.__index = LogLines
ns.SealedLogLines = LogLines

LogLines.COUNT = 8
LogLines.LINE_HEIGHT = 28

local SQUARE = 24

-- `api` and `texture(id)` are for the width match squares (D-16), one at the right end of each line.
function LogLines.New(parent, y, width, api, texture, fonts)
    local self = setmetatable({ lines = {}, entries = {}, texture = texture, candidates = {} }, LogLines)
    width = width - SQUARE - 6
    for index = 1, LogLines.COUNT do
        local top = y - (index - 1) * LogLines.LINE_HEIGHT
        local text = parent:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        text:SetPoint("TOPLEFT", parent, "TOPLEFT", 12, top)
        text:SetWidth(width)
        text:SetJustifyH("LEFT")
        text:SetWordWrap(false)
        local facts = parent:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
        facts:SetPoint("TOPLEFT", parent, "TOPLEFT", 12, top - 12)
        facts:SetJustifyH("LEFT")
        local match = ns.SealedWidthMatch.New(api, parent, SQUARE, fonts)
        match.square:SetPoint("TOPLEFT", parent, "TOPLEFT", 12 + width + 6, top)
        self.lines[index] = { text = text, facts = facts, match = match }
    end
    return self
end

local function facts(entry, now)
    local colour = entry.colour and ("rgb " .. table.concat(entry.colour, " ")) or "colour sealed"
    local kind = entry.kind and (entry.kind:upper() .. "  ") or ""
    -- A plain width is shown as the number, to compare with our candidates' widths by eye.
    local width = ""
    if entry.widthKind == "plain" then
        width = string.format("width %.2f  ", entry.width)
    elseif entry.widthKind then
        width = "width " .. entry.widthKind .. "  "
    end
    return "#" .. entry.number .. "  " .. kind .. colour .. "  " .. width .. math.floor(now - entry.at) .. "s ago"
end

function LogLines:Draw(now)
    for index, line in ipairs(self.lines) do
        local entry = self.entries[index]
        if entry then
            line.text:SetText(entry.text) -- possibly secret: straight to the widget
            if entry.colour then
                line.text:SetTextColor(entry.colour[1] / 255, entry.colour[2] / 255, entry.colour[3] / 255)
            else
                line.text:SetTextColor(1, 1, 1)
            end
            line.facts:SetText(facts(entry, now))
            if entry.widthKind == "sealed" or entry.widthKind == "plain" then
                line.match:Feed(entry.widths, entry.at)
            else
                line.match:Clear()
            end
        else
            line.text:SetText("")
            line.facts:SetText("")
            line.match:Clear()
        end
    end
end

-- Only the ages change between lines arriving.
function LogLines:Tick(now)
    for index, line in ipairs(self.lines) do
        if self.entries[index] then
            line.facts:SetText(facts(self.entries[index], now))
        end
    end
end

function LogLines:Push(entry)
    table.insert(self.entries, 1, entry)
    self.entries[LogLines.COUNT + 1] = nil
    self:Draw(entry.at)
end

-- New candidates: every square gets them, and the lines on show are fed again.
function LogLines:SetCandidates(candidates, tolerance, now)
    for _, line in ipairs(self.lines) do
        line.match:Assign(candidates, tolerance, self.texture)
    end
    self:Draw(now)
end

function LogLines:Remove(entry, now)
    for index, kept in ipairs(self.entries) do
        if kept == entry then
            table.remove(self.entries, index)
            self:Draw(now)
            return
        end
    end
end

function LogLines:Clear(now)
    self.entries = {}
    self:Draw(now)
end
