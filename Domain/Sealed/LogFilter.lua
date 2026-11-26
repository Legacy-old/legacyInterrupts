local _, ns = ...

-- A combat log filter of our own (D-13), so the game sends a line when an enemy casts a spell and
-- the line's colour says what kind of line it is. It is one more entry in Blizzard's saved filter
-- table, next to the player's own; nothing of theirs is changed, and Remove takes it out again.
-- How Blizzard reads such a table: docs/research-2026-11-26.md.
-- SHARED WITH LegacyECDC AND LegacyIncomingCC (docs/combat-log-alignment.md): the game uses one
-- picked filter, so all three install the same one: same NAME, VERSION, SETTINGS, KINDS and the same
-- `legacyInterruptsVersion` mark. A change here is a change in all three, or they rebuild each
-- other's filter at every logout.
local LogFilter = {}
ns.LogFilter = LogFilter

LogFilter.NAME = "Interrupts"

-- Raised when what the filter passes or how it colours changes; an installed older one is rebuilt
-- at the next logout. 2: no SPELL_CAST_START (hard casts are known from cast events; fewer lines).
LogFilter.VERSION = 4 -- 3: no timestamp. 4: every text setting fixed (SETTINGS), not copied

-- How the game writes a line under our filter. The width match (D-16) only works when every player's
-- line is built the same way, so these are set as a whole, never inherited from the player's own
-- filters: a tester whose filter had braces off got "Name cast Spell You." where the addon expected
-- "[Name] cast Spell [You]." (2026-11-26). These are the values the match was measured with.
LogFilter.SETTINGS = {
    fullText = false,
    timestamp = false,
    showHistory = true,
    unitIcons = true,
    hideBuffs = true,
    hideDebuffs = false,
    lineColoring = true,
    lineColorPriority = 3, -- colour by event; no Blizzard menu offers it
    lineHighlighting = false,
    unitColoring = true,
    sourceColoring = true,
    destColoring = true,
    abilityColoring = true,
    abilityActorColoring = false,
    abilitySchoolColoring = true,
    abilityHighlighting = true,
    actionColoring = false,
    actionActorColoring = false,
    actionHighlighting = false,
    amountColoring = true,
    amountActorColoring = false,
    amountSchoolColoring = false,
    amountHighlighting = true,
    schoolNameColoring = true,
    schoolNameActorColoring = false,
    schoolNameHighlighting = true,
    noMeleeSwingColoring = false,
    missColoring = true,
    braces = true,
    unitBraces = true,
    sourceBraces = true,
    destBraces = true,
    spellBraces = false,
    itemBraces = true,
}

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

-- Whether the filter the game uses now is ours: the picked one carries our name. Not "the picked
-- one is the first by our name": a copy made in the game's chat settings has the name too, and with
-- it picked the lines come all the same.
function LogFilter.IsCurrent(saved)
    if not usable(saved) then
        return false
    end
    local picked = saved.filters[saved.currentFilter]
    return type(picked) == "table" and picked.name == LogFilter.NAME
end

-- Whether a filter carries the mark of a newer version than ours.
local function newer(filter)
    local mark = type(filter) == "table" and filter.legacyInterruptsVersion
    return type(mark) == "number" and mark > LogFilter.VERSION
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
    filter.tooltip = "LegacyInterrupts, LegacyECDC, LegacyIncomingCC: spell casts of enemies, coloured by kind."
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
    filter.settings = copy(LogFilter.SETTINGS)
    filter.colors = type(filter.colors) == "table" and filter.colors or {}
    filter.colors.eventColoring, filter.colors.highlightedEvents = colouring, {}
    return filter
end

-- Adds our filter, or builds it anew where it is, and picks it. A filter marked by a newer version
-- of one of the addons that share it is not rebuilt, only picked: it is theirs to keep right.
-- Returns true and the name of the filter that was picked before (nil if ours already was), or
-- false and why not.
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
    if not index or not newer(saved.filters[index]) then
        local base = saved.filters[index == 1 and 2 or 1] or saved.filters[1]
        index = index or #saved.filters + 1
        saved.filters[index] = build(base, masks)
    end
    saved.currentFilter = index
    return true, previous
end

-- A saved colour ({ r, g, b } in 0..1) as the kind of line it would be read as, or nil.
local function kindOf(colour)
    if type(colour) ~= "table" then
        return nil
    end
    local r, g, b = colour.r, colour.g, colour.b
    if type(r) ~= "number" or type(g) ~= "number" or type(b) ~= "number" then
        return nil
    end
    return LogFilter.KindOf({ r * 255, g * 255, b * 255 })
end

-- Whether an installed filter is as we build it. ONE RULE in LegacyInterrupts, LegacyECDC and
-- LegacyIncomingCC (docs/combat-log-alignment.md, section 5), so that none of them rebuilds what
-- another finds right:
--   not installed: sound, there is nothing to repair;
--   marked with a newer version than ours: sound, whatever it holds. A newer addon built it, and
--     rebuilding it our way would have the two undo each other at every logout;
--   otherwise: marked with exactly our version, every text setting as in SETTINGS, and every event
--     of KINDS switched on and coloured as its kind.
-- False when the player or another addon changed it, or it is older.
function LogFilter.Sound(saved)
    local index = LogFilter.Find(saved)
    if not index then
        return true
    end
    local filter = saved.filters[index]
    if newer(filter) then
        return true
    end
    return filter.legacyInterruptsVersion == LogFilter.VERSION and LogFilter.AsBuilt(filter)
end

-- Whether a filter's text settings, events and colours are as we build them, the version mark apart.
function LogFilter.AsBuilt(filter)
    if type(filter) ~= "table" or type(filter.settings) ~= "table" then
        return false
    end
    for key, value in pairs(LogFilter.SETTINGS) do
        if filter.settings[key] ~= value then
            return false
        end
    end
    local first = type(filter.filters) == "table" and filter.filters[1]
    local events = type(first) == "table" and first.eventList
    local colouring = type(filter.colors) == "table" and filter.colors.eventColoring
    if type(events) ~= "table" or type(colouring) ~= "table" then
        return false
    end
    for _, kind in ipairs(LogFilter.KINDS) do
        if events[kind.event] ~= true or kindOf(colouring[kind.event]) ~= kind.label then
            return false
        end
    end
    return true
end

-- Whether the picked filter carries our name but is a changed copy of ours (made in the game's chat
-- settings, then edited): its lines are worded or coloured differently, so nothing is recognised.
-- Only said, never repaired: a copy is the player's own.
function LogFilter.ChangedCopy(saved)
    if not LogFilter.IsCurrent(saved) or saved.currentFilter == LogFilter.Find(saved) then
        return false
    end
    local picked = saved.filters[saved.currentFilter]
    return not newer(picked) and not LogFilter.AsBuilt(picked)
end

-- Rebuilds an installed filter that is not sound where it is, leaving the picked filter alone.
-- Returns true when it rebuilt.
function LogFilter.Refresh(saved, masks)
    local index = LogFilter.Find(saved)
    if not index or LogFilter.Sound(saved) then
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
