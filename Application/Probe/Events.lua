local _, ns = ...

-- What the probe listens to, and which of it is worth keeping. Every entry is a candidate signal for
-- "an enemy used an interrupt": cast events, power drops, damage on me, the combat log's lines,
-- loss of control, auras. Names the client does not know are skipped and listed in the log.
local Events = {}
ns.ProbeEvents = Events

Events.LIST = {
    "UNIT_SPELLCAST_SENT",
    "UNIT_SPELLCAST_START",
    "UNIT_SPELLCAST_STOP",
    "UNIT_SPELLCAST_SUCCEEDED",
    "UNIT_SPELLCAST_FAILED",
    "UNIT_SPELLCAST_FAILED_QUIET",
    "UNIT_SPELLCAST_INTERRUPTED",
    "UNIT_SPELLCAST_DELAYED",
    "UNIT_SPELLCAST_CHANNEL_START",
    "UNIT_SPELLCAST_CHANNEL_STOP",
    "UNIT_SPELLCAST_INTERRUPTIBLE",
    "UNIT_SPELLCAST_NOT_INTERRUPTIBLE",
    "UNIT_POWER_UPDATE",
    "UNIT_POWER_FREQUENT",
    "UNIT_COMBAT",
    "UNIT_AURA",
    "COMBAT_LOG_MESSAGE", -- not COMBAT_LOG_EVENT_UNFILTERED: registering it raises "action blocked"
    "COMBAT_TEXT_UPDATE",
    "LOSS_OF_CONTROL_ADDED",
    "LOSS_OF_CONTROL_UPDATE",
    "PLAYER_CONTROL_LOST",
    "PLAYER_CONTROL_GAINED",
    "ARENA_COOLDOWNS_UPDATE",
    "ARENA_CROWD_CONTROL_SPELL_UPDATE",
    "ARENA_OPPONENT_UPDATE",
    "SPELL_UPDATE_COOLDOWN",
    "PLAYER_TARGET_CHANGED",
    "PLAYER_FOCUS_CHANGED",
    "NAME_PLATE_UNIT_ADDED",
    "PLAYER_REGEN_DISABLED",
    "PLAYER_REGEN_ENABLED",
    "PLAYER_ENTERING_WORLD",
    "ADDON_RESTRICTION_STATE_CHANGED",
    "CHAT_MSG_ADDON",
    "CHAT_MSG_SPELL_HOSTILEPLAYER_DAMAGE",
    "CHAT_MSG_SPELL_HOSTILEPLAYER_BUFF",
    "CHAT_MSG_COMBAT_HOSTILEPLAYER_HITS",
}

-- Events whose unit must be one we watch closely, or the log drowns (every unit's regen ticks).
local WATCHED_ONLY = { UNIT_POWER_UPDATE = true, UNIT_POWER_FREQUENT = true, UNIT_AURA = true }
local WATCHED = { player = true, target = true, focus = true, pet = true }

-- A cast that ended early names who ended it; kept for every unit, group members too.
local ENDED_EARLY = { UNIT_SPELLCAST_INTERRUPTED = true, UNIT_SPELLCAST_CHANNEL_STOP = true }

local function isGroupUnit(unit)
    return unit:find("^raid") ~= nil or unit:find("^party") ~= nil
end

function Events.IsSpellcast(event)
    return event:find("^UNIT_SPELLCAST_") ~= nil
end

function Events.EndedEarly(event)
    return ENDED_EARLY[event] == true
end

-- `unit` is the described first field (plain text, "<secret>" for a secret token); `prefix` likewise.
function Events.Keep(event, unit, ownPrefix)
    if WATCHED_ONLY[event] then
        return WATCHED[unit] == true
    end
    if event == "CHAT_MSG_ADDON" then
        return unit == ownPrefix
    end
    if event == "UNIT_COMBAT" or (Events.IsSpellcast(event) and not ENDED_EARLY[event]) then
        return not isGroupUnit(unit)
    end
    return true
end
