local _, ns = ...

-- Use case (D-18): keep the bar's lanes in step with who the player targets and focuses, and hand
-- each enemy cast line's width on to them. It is a display of the log feed (IsOpen, PushLine,
-- DropLine). The addon never compares a width itself: lanes are fixed, the client lights them.
-- Ports: client (PlayerName, Hostile, ClassOf, PetName, Now, LogStrings), settings(), catalog, spellNames(interrupt) (every
-- name the client has for it), measure(text) (its signature: the width in each font),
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
        spellNames = deps.spellNames,
        measure = deps.measure,
        bar = deps.bar,
        log = deps.log,
        noting = deps.noting,
        count = 0,
        takesEveryLine = true, -- also a line the feed takes for a hard cast's: the width decides
    }, LaneWatch)
end

function LaneWatch.Events()
    -- UNIT_FACTION: who can be attacked has changed (a duel starts or ends, D-31). Nothing depends
    -- on it arriving: entering combat and every cast line look again (Stance).
    return {
        "PLAYER_TARGET_CHANGED",
        "PLAYER_FOCUS_CHANGED",
        "PLAYER_ENTERING_WORLD",
        "UNIT_PET",
        "UNIT_FACTION",
        "PLAYER_REGEN_DISABLED",
    }
end

-- What the client says now about attacking the target and the focus, as one text to compare.
function LaneWatch:Stance()
    return self.client:Hostile("target") .. "/" .. self.client:Hostile("focus")
end

function LaneWatch:OnEvent()
    self:Rebuild()
end

-- Also called when a setting changes.
function LaneWatch:Rebuild()
    local client, settings = self.client, self.settings()
    local units = {}
    self.stance, self.passed = self:Stance(), false
    if Settings.Tracks(settings, "player") then
        local me = client:PlayerName("player")
        for _, unit in ipairs({ "target", "focus" }) do
            local name = client:PlayerName(unit)
            -- Not a player the client plainly says cannot be attacked (D-31); a sealed answer counts
            -- as an enemy.
            if name and name ~= me and client:Hostile(unit) ~= "no" then
                units[#units + 1] = { name = name, class = client:ClassOf(unit), pet = client:PetName(unit) }
            elseif name and name ~= me then
                self.passed = true -- passed over as a friend: may be an enemy a moment later (a duel)
            end
        end
    end
    local lanes = Lanes.Build(units, self.catalog, function(interrupt)
        return Settings.IsTracked(settings, interrupt.key)
    end)
    -- The client's own words for a cast line: with them a copy is built as the game builds it (D-27).
    local strings = client:LogStrings()
    self.strings = strings
    for _, lane in ipairs(lanes) do
        -- Every name the spell goes by, with and without a destination (D-23).
        lane.signatures, lane.texts, lane.marked = {}, {}, {}
        local names = self.spellNames(lane.interrupt)
        for index, line in ipairs(Candidates.For(lane.caster, names, self.measure, strings)) do
            lane.signatures[index] = line.widths
            lane.texts[index] = line.text
            lane.marked[index] = line.marked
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
            local widths = {}
            for font, width in ipairs(lane.signatures[index]) do
                widths[font] = string.format("%.2f", width)
            end
            lines[#lines + 1] = table.concat(widths, " / ") .. "  " .. text
        end
    end
    return lines
end

-- Lines are wanted while there are lanes, and while a player was passed over as a friend: a line is
-- then the moment to look again.
function LaneWatch:IsOpen()
    return self.count > 0 or self.passed == true
end

-- Only lines our own filter marks as a finished cast, and only when the client gave a width.
function LaneWatch:PushLine(entry)
    if self:Stance() ~= self.stance then
        self:Rebuild() -- friend became enemy or the reverse with no event: before the line is fed
    end
    if entry.kind == "cast" and (entry.widthKind == "sealed" or entry.widthKind == "plain") then
        self.bar:FeedLanes(entry.widths, entry.at)
        self:Note(entry)
    end
end

-- For finding out by how much our measures are off (D-18): the widths of the last cast lines the
-- client gave plainly, next to our lanes' own widths at that moment, kept in the saved variables.
-- Written down only; nothing in the addon reads it back or compares the numbers.
-- A line whose widths the client sealed is noted too, without them: that it happened is the finding.
-- Only while the player has asked for it (`/li notes on`): the notes hold the target's name.
function LaneWatch:Note(entry)
    if not self.log or not (self.noting and self.noting()) then
        return
    end
    local note = { at = entry.at, ours = self:Describe() }
    if entry.widthKind == "plain" then
        note.widths = entry.widths
    else
        note.sealed = true
    end
    table.insert(self.log, 1, note)
    self.log[31] = nil
    -- What the copies were built from, and the first lane's as measured (markup and all).
    self.log.strings = self.strings or "none"
    self.log.sample = self.lanes and self.lanes[1] and self.lanes[1].marked or nil
end

-- `/li check`: lights the first lane with its own numbers, as if its line had just come. Shows that
-- the icons, their cells and their countdown work, without needing an enemy to use anything.
-- Returns the lane, or nil when there is none.
function LaneWatch:Check()
    local lane = self.lanes and self.lanes[1]
    if not lane or not lane.signatures[1] then
        return nil
    end
    self.bar:FeedLanes(lane.signatures[1], self.client:Now())
    return lane
end

-- A line taken back (it was a hard cast) stays in the lanes: its width is not an interrupt's.
function LaneWatch.DropLine() end
