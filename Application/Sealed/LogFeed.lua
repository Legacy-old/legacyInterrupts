local _, ns = ...

-- Prototype use case (D-12): hand each combat log line to the display. The client sends the line as
-- sealed text with a colour; the text is only ever drawn, the colour is kept when it is plain.
-- Which lines come is decided by the filter picked in Blizzard's combat log window, not by us.
-- Ports: client (IsSecret, Now), displays (each: IsOpen, PushLine, DropLine): the prototype window
-- and the text feed under the bar.
local LogFeed = {}
LogFeed.__index = LogFeed
ns.SealedLogFeed = LogFeed

function LogFeed.New(deps)
    return setmetatable({
        client = deps.client,
        displays = deps.displays,
        measure = deps.measure,
        count = 0,
        recent = {},
    }, LogFeed)
end

function LogFeed.Events()
    return { "COMBAT_LOG_MESSAGE" }
end

-- A colour channel as 0..255, or nil when it is sealed or not a number.
local function channel(client, value)
    if client:IsSecret(value) or type(value) ~= "number" then
        return nil
    end
    return math.floor(value * 255 + 0.5)
end

-- A cast event and its log line come within this many seconds of each other.
local WINDOW = 0.5
local KEPT = 16

-- A watched unit finished a cast with a cast time, or began a channel (Watch tells us). The log
-- line of that cast is not an instant, so it leaves the feed, or never gets on it.
function LogFeed:CastSeen(now)
    self.lastCastAt = now
    for _, entry in ipairs(self.recent) do
        if entry.kind == "cast" and not entry.hard and now - entry.at <= WINDOW then
            entry.hard = true
            for _, display in ipairs(self.displays) do
                display:DropLine(entry)
            end
        end
    end
end

function LogFeed:OnEvent(_, message, r, g, b, order)
    local open = {}
    for _, display in ipairs(self.displays) do
        if display:IsOpen() then
            open[#open + 1] = display
        end
    end
    if #open == 0 then
        return
    end
    local client = self.client
    -- 1 = a line replayed from history when the game re-reads its log; only live lines (0) count.
    if not client:IsSecret(order) and order == 1 then
        return
    end
    local red, green, blue = channel(client, r), channel(client, g), channel(client, b)
    local colour = red and green and blue and { red, green, blue } or nil
    local now = client:Now()
    local entry = {
        text = message,
        colour = colour,
        kind = colour and ns.LogFilter.KindOf(colour) or nil, -- known only under our own filter (D-13)
        at = now,
    }
    if self.measure then
        -- The line's width as the client gives it (D-16): carried along, never looked at.
        entry.widths, entry.widthKind = self.measure(message)
        entry.width = entry.widths and entry.widths[1] -- for the readout in the prototype window
    end
    if entry.kind == "cast" and self.lastCastAt and now - self.lastCastAt <= WINDOW then
        -- Probably the line of the cast just seen, so not for a list of instants. But the cast may
        -- have been another unit's: a display that tells lines apart by itself (the bar's lanes,
        -- by width) still gets it. A Kick right after someone's hard cast was lost here (2026-11-26).
        for _, display in ipairs(open) do
            if display.takesEveryLine then
                display:PushLine(entry)
            end
        end
        return
    end
    self.count = self.count + 1
    entry.number = self.count
    table.insert(self.recent, 1, entry)
    self.recent[KEPT + 1] = nil
    for _, display in ipairs(open) do
        display:PushLine(entry)
    end
end
