local _, ns = ...

-- Use case (D-18): keep the bar's lanes in step with who the player targets and focuses, and hand
-- each enemy cast line's width on to them. It is a display of the log feed (IsOpen, PushLine,
-- DropLine). The addon never compares a width itself: lanes are fixed, the client lights them.
-- Ports: client (PlayerName, ClassOf, Now), settings(), catalog, spellName(interrupt), measure(text),
-- bar (SetLanes, FeedLanes), log (a saved list, optional).
local LaneWatch = {}
LaneWatch.__index = LaneWatch
ns.LaneWatch = LaneWatch

local Lanes, Candidates, Settings = ns.Lanes, ns.Candidates, ns.Settings

function LaneWatch.New(deps)
    return setmetatable({
        client = deps.client,
        settings = deps.settings,
        catalog = deps.catalog,
        spellName = deps.spellName,
        measure = deps.measure,
        bar = deps.bar,
        log = deps.log,
        count = 0,
    }, LaneWatch)
end

function LaneWatch.Events()
    return { "PLAYER_TARGET_CHANGED", "PLAYER_FOCUS_CHANGED", "PLAYER_ENTERING_WORLD" }
end

function LaneWatch:OnEvent()
    self:Rebuild()
end

-- Also called when a setting changes.
function LaneWatch:Rebuild()
    local client, settings = self.client, self.settings()
    local units = {}
    if Settings.Tracks(settings, "player") then
        local me = client:PlayerName("player")
        for _, unit in ipairs({ "target", "focus" }) do
            local name = client:PlayerName(unit)
            if name and name ~= me then
                units[#units + 1] = { name = name, class = client:ClassOf(unit) }
            end
        end
    end
    local lanes = Lanes.Build(units, self.catalog, function(interrupt)
        return Settings.IsTracked(settings, interrupt.key)
    end)
    for _, lane in ipairs(lanes) do
        local spell = self.spellName(lane.interrupt)
        lane.widths, lane.texts = {}, {}
        for index, line in ipairs(Candidates.Lines(lane.source, spell)) do
            lane.widths[index] = self.measure(line.marked)
            lane.texts[index] = line.plain
        end
        lane.label = Lanes.Label(settings.names, lane, lanes)
    end
    self.count, self.lanes = #lanes, lanes
    self.bar:SetLanes(lanes, Candidates.TOLERANCE)
end

-- The lanes' own lines and how wide we measured them, for comparing with a real line's width.
function LaneWatch:Describe()
    local lines = {}
    for _, lane in ipairs(self.lanes or {}) do
        for index, text in ipairs(lane.texts) do
            lines[#lines + 1] = string.format("%.2f  %s", lane.widths[index], text)
        end
    end
    return lines
end

function LaneWatch:IsOpen()
    return self.count > 0
end

-- Only lines our own filter marks as a finished cast, and only when the client gave a width.
function LaneWatch:PushLine(entry)
    if entry.kind == "cast" and (entry.widthKind == "sealed" or entry.widthKind == "plain") then
        self.bar:FeedLanes(entry.width, entry.at)
        self:Note(entry)
    end
end

-- For finding out by how much our measures are off (D-18): the widths of the last cast lines the
-- client gave plainly, next to our lanes' own widths at that moment, kept in the saved variables.
-- Written down only; nothing in the addon reads it back or compares the numbers.
function LaneWatch:Note(entry)
    if not self.log or entry.widthKind ~= "plain" then
        return
    end
    table.insert(self.log, 1, { at = entry.at, width = entry.width, ours = self:Describe() })
    self.log[11] = nil
end

-- A line taken back (it was a hard cast) stays in the lanes: its width is not an interrupt's.
function LaneWatch.DropLine() end
