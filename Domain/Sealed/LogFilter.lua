local _, ns = ...

-- A combat log filter of our own (D-13), so the game sends a line when an enemy casts a spell and
-- the line's colour says what kind of line it is. It is one more entry in Blizzard's saved filter
-- table, next to the player's own; nothing of theirs is changed, and Remove takes it out again.
-- How Blizzard reads such a table: docs/research-2026-11-26.md.
local LogFilter = {}
ns.LogFilter = LogFilter

LogFilter.NAME = "Interrupts"

-- Raised when what the filter passes or how it colours changes; an installed older one is rebuilt
-- at the next logout. 2: no SPELL_CAST_START (hard casts are known from cast events; fewer lines).
LogFilter.VERSION = 3 -- 3: no timestamp in the line, it is shown on the bar

-- Each kind of line gets a colour no default uses; channels are whole 255ths, as lines arrive rounded.
LogFilter.KINDS = {
    { event = "SPELL_CAST_SUCCESS", label = "cast", colour = { 255, 128, 0 } },

    { event = "SPELL_INTERRUPT", label = "interrupt landed", colour = { 255, 0, 255 } },
    { event = "SPELL_MISSED", label = "missed", colour = { 255, 255, 0 } },
}

-- A missed spell is coloured under its own event name, one per way of missing.
local MISS_TYPES = { "ABSORB", "BLOCK", "DEFLECT", "DODGE", "EVADE", "IMMUNE", "MISS", "PARRY", "REFLECT", "RESIST" }

local function copy(value)
    if type(value) ~= "table" then
        return value
    end
    local result = {}
    for key, item in pairs(value) do
        result[key] = copy(item)
    end
    return result
end

-- The kind of a line from its colour ({ r, g, b } in 0..255), or nil.
function LogFilter.KindOf(colour)
    for _, kind in ipairs(LogFilter.KINDS) do
        local ours = kind.colour
        if
            math.abs(ours[1] - colour[1]) <= 1
            and math.abs(ours[2] - colour[2]) <= 1
            and math.abs(ours[3] - colour[3]) <= 1
        then
            return kind.label
        end
    end
    return nil
end

local function usable(saved)
    return type(saved) == "table" and type(saved.filters) == "table" and type(saved.filters[1]) == "table"
end

function LogFilter.Find(saved)
    if usable(saved) then
        for index, filter in ipairs(saved.filters) do
            if type(filter) == "table" and filter.name == LogFilter.NAME then
                return index
            end
        end
    end
    return nil
end

function LogFilter.IsCurrent(saved)
    local index = LogFilter.Find(saved)
    return index ~= nil and saved.currentFilter == index
end

-- Our filter, built on a copy of one of the player's so every field Blizzard expects is there.
-- masks: { hostilePlayers, hostileUnits, mine } (the client's COMBATLOG_FILTER_* numbers).
-- Entry 1: anything our events, done BY an enemy, whoever it hits or nothing. Entry 2: the same events
-- done TO me, in case a duel opponent does not count as hostile. Only entry 1's event list counts.
local function build(base, masks)
    local filter = copy(base)
    filter.name, filter.quickButtonName = LogFilter.NAME, LogFilter.NAME
    filter.legacyInterruptsVersion = LogFilter.VERSION
    filter.hasQuickButton, filter.onQuickBar = true, true
    filter.tooltip = "LegacyInterrupts: spell casts of enemies, coloured by kind."
    local events, colouring = {}, {}
    local function colour(event, rgb)
        colouring[event] = { a = 1, r = rgb[1] / 255, g = rgb[2] / 255, b = rgb[3] / 255 }
    end
    for _, kind in ipairs(LogFilter.KINDS) do
        events[kind.event] = true
        colour(kind.event, kind.colour)
        if kind.event == "SPELL_MISSED" then
            for _, missType in ipairs(MISS_TYPES) do
                colour("SPELL_MISSED_" .. missType, kind.colour)
            end
        end
    end
    local sources = { [masks.hostilePlayers] = true }
    if masks.hostileUnits then
        sources[masks.hostileUnits] = true
    end
    filter.filters = {
        { eventList = events, sourceFlags = sources },
        { eventList = copy(events), destFlags = { [masks.mine] = true } },
    }
    filter.settings = type(filter.settings) == "table" and filter.settings or {}
    filter.settings.lineColoring = true
    filter.settings.lineColorPriority = 3 -- colour by event; no Blizzard menu offers it
    filter.settings.lineHighlighting = false
    filter.settings.timestamp = false
    filter.colors = type(filter.colors) == "table" and filter.colors or {}
    filter.colors.eventColoring, filter.colors.highlightedEvents = colouring, {}
    return filter
end

-- Adds our filter (or rebuilds it) and picks it. Returns true and the name of the filter that was
-- picked before (nil if ours already was), or false and why not.
function LogFilter.Install(saved, masks)
    if not usable(saved) then
        return false, "the game has no saved combat log filters yet"
    end
    if type(masks) ~= "table" or type(masks.hostilePlayers) ~= "number" or type(masks.mine) ~= "number" then
        return false, "the game's combat log constants are missing"
    end
    local index = LogFilter.Find(saved)
    local current = saved.filters[saved.currentFilter]
    local previous = type(current) == "table" and current.name ~= LogFilter.NAME and current.name or nil
    local base = saved.filters[index == 1 and 2 or 1] or saved.filters[1]
    index = index or #saved.filters + 1
    saved.filters[index] = build(base, masks)
    saved.currentFilter = index
    return true, previous
end

-- Rebuilds an installed filter of an older version where it is, leaving the picked filter alone.
-- Returns true when it rebuilt.
function LogFilter.Refresh(saved, masks)
    local index = LogFilter.Find(saved)
    if not index or saved.filters[index].legacyInterruptsVersion == LogFilter.VERSION then
        return false
    end
    if type(masks) ~= "table" or type(masks.hostilePlayers) ~= "number" or type(masks.mine) ~= "number" then
        return false
    end
    saved.filters[index] = build(saved.filters[index], masks)
    return true
end

-- Takes our filter out and picks the one named `previous` again (else the first).
function LogFilter.Remove(saved, previous)
    local index = LogFilter.Find(saved)
    if not index then
        return false
    end
    table.remove(saved.filters, index)
    saved.currentFilter = 1
    for position, filter in ipairs(saved.filters) do
        if type(filter) == "table" and filter.name == previous then
            saved.currentFilter = position
        end
    end
    return true
end
